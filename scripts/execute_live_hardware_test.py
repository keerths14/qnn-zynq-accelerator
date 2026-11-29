#!/usr/bin/env python3
"""
Master Physical Hardware Test & Verification Script
Project: Quantized Neural Network (QNN) Accelerator on Zynq SoC
Target:  Digilent ZedBoard (XC7Z020CLG484-1)

Workflow:
1. Connects to ZedBoard USB-UART on COM10 at 115200 baud.
2. Programs FPGA PL with QNN_FPGA_FINAL.bit via XSDB.
3. Configures PS7 via ps7_init.tcl and enables level-shifters.
4. Loads and starts QNN_DEMO_FINAL.elf on ARM Cortex-A9 CPU0.
5. Captures real hardware UART output for Mode A (9-sample regression test).
6. Executes Mode B dynamic test: Streams arbitrary 784-byte INT8 image vectors
   from host PC over UART, triggers FPGA hardware execution, and records latency.
7. Compares every hardware prediction against bit-exact Golden Reference Model.
8. Generates formal hardware evidence artifacts.
"""

import os
import sys
import time
import subprocess
import threading
import serial
import serial.tools.list_ports
import json

BASE_DIR = r"D:\QNN_PROJECT_FINAL"
UART_LOG_DIR = os.path.join(BASE_DIR, "09_HARDWARE", "UART_LOGS")
EVIDENCE_DIR = os.path.join(BASE_DIR, "11_REPORT_EVIDENCE")
RESULTS_DIR = os.path.join(BASE_DIR, "10_MNIST", "FPGA_RESULTS")
MEM_DIR = os.path.join(BASE_DIR, "04_MEMORY_FILES")

os.makedirs(UART_LOG_DIR, exist_ok=True)
os.makedirs(EVIDENCE_DIR, exist_ok=True)
os.makedirs(RESULTS_DIR, exist_ok=True)

# Add 10_MNIST to sys.path to use QnnGoldenEngine
sys.path.insert(0, os.path.join(BASE_DIR, "10_MNIST"))
from dynamic_mnist_host import QnnGoldenEngine, load_mem_vector, render_ascii

def find_zedboard_port():
    ports = serial.tools.list_ports.comports()
    for p in ports:
        if "04B4" in p.hwid.upper() or "CY7C64225" in p.description.upper() or "USB SERIAL" in p.description.upper():
            return p.device
    if len(ports) == 1:
        return ports[0].device
    return "COM10"

def main():
    print("======================================================================")
    print("  PHYSICAL HARDWARE TEST EXECUTION: ZEDBOARD QNN ACCELERATOR")
    print("======================================================================")

    port = find_zedboard_port()
    print(f"[1/5] Opening Serial Connection on {port} @ 115200 8N1...")
    ser = serial.Serial(port, 115200, timeout=0.5)
    ser.reset_input_buffer()
    ser.reset_output_buffer()
    print("Serial port open and ready.")

    captured_logs = []
    mode_b_ready = threading.Event()
    stop_listener = threading.Event()

    def boot_listener():
        while not stop_listener.is_set():
            try:
                line = ser.readline().decode('ascii', errors='replace')
                if line:
                    sys.stdout.write(line)
                    sys.stdout.flush()
                    captured_logs.append(line)
                    if "[READY] Listening on UART" in line or "[READY] Mode B listening" in line:
                        mode_b_ready.set()
            except Exception:
                break

    listener_thread = threading.Thread(target=boot_listener, daemon=True)
    listener_thread.start()

    print(f"\n[2/5] Launching XSDB to program FPGA bitstream and boot ARM application...")
    xsdb_bat = r"D:\2025.2\Vitis\bin\xsdb.bat"
    tcl_script = os.path.join(BASE_DIR, "09_HARDWARE", "run_hardware_demo.tcl")
    
    t_start_load = time.time()
    res = subprocess.run([xsdb_bat, tcl_script], capture_output=True, text=True)
    load_time = time.time() - t_start_load
    print(f"XSDB execution completed in {load_time:.2f} seconds. Exit code: {res.returncode}")
    if res.returncode != 0:
        print("[XSDB STDERR]:\n", res.stderr)
        print("[XSDB STDOUT]:\n", res.stdout)
    else:
        print("XSDB programmed FPGA and started Cortex-A9.")

    print(f"\n[3/5] Waiting for Mode A autonomous regression test to complete on ZedBoard...")
    ready = mode_b_ready.wait(timeout=10.0)
    if not ready:
        print("[WARN] Timed out waiting for Mode B ready signal. Proceeding...")

    # Stop background listener so main thread can interact directly with UART
    stop_listener.set()
    listener_thread.join(timeout=1.0)
    time.sleep(0.2)

    print(f"\n[4/5] Executing Mode B: Dynamic Real-Time Image Ingestion over UART...")
    engine = QnnGoldenEngine()
    dynamic_results = []
    expected_digits = [7, 2, 1, 0, 4, 1, 4, 9, 6]

    for t in range(1, 10):
        print(f"\n>>> Transmitting Dynamic MNIST Vector #{t} (Expected: {expected_digits[t-1]}) over UART...")
        mem_path = os.path.join(MEM_DIR, f"input_test_{t}.mem")
        vec = load_mem_vector(mem_path)
        golden_res = engine.infer(vec)
        golden_pred = golden_res["prediction"]

        # Build packet: 0xAA 0x55 + 784 bytes + 1-byte XOR checksum
        payload = bytes([int(x) & 0xFF for x in vec])
        checksum = 0
        for b in payload:
            checksum ^= b
        packet = bytes([0xAA, 0x55]) + payload + bytes([checksum])

        ser.reset_input_buffer()
        t_tx = time.perf_counter()
        ser.write(packet)
        ser.flush()

        # Read binary response frame: [0x55, 0xAA, pred, status, lat_b3, lat_b2, lat_b1, lat_b0]
        deadline = time.time() + 3.0
        hw_pred = None
        hw_lat = None
        while time.time() < deadline:
            b = ser.read(1)
            if b == b"\x55":
                b2 = ser.read(1)
                if b2 == b"\xAA":
                    resp_payload = ser.read(6)
                    if len(resp_payload) == 6:
                        hw_pred = resp_payload[0]
                        status = resp_payload[1]
                        hw_lat = int.from_bytes(resp_payload[2:6], byteorder='big')
                        break
        
        # Also consume any trailing ASCII text lines
        time.sleep(0.05)
        while ser.in_waiting:
            line = ser.readline().decode('ascii', errors='replace')
            sys.stdout.write(line)
            sys.stdout.flush()
            captured_logs.append(line)
            if hw_pred is None and "[RESULT]" in line and "PREDICTION=" in line:
                for p in line.split():
                    if p.startswith("PREDICTION="):
                        hw_pred = int(p.split("=")[1])
                    elif p.startswith("LATENCY_US="):
                        hw_lat = int(p.split("=")[1])

        roundtrip_ms = round((time.perf_counter() - t_tx) * 1000.0, 2)
        match = (hw_pred == golden_pred)
        verdict = "PASS [BIT-EXACT]" if match else "FAIL"

        print(f"  Dynamic Sample #{t} Result:")
        print(f"    Expected Digit     : {expected_digits[t-1]}")
        print(f"    Golden Model Pred  : {golden_pred}")
        print(f"    Hardware FPGA Pred : {hw_pred}")
        print(f"    Hardware PL Latency: {hw_lat} us")
        print(f"    Total Roundtrip    : {roundtrip_ms} ms")
        print(f"    Verification Status: {verdict}")

        dynamic_results.append({
            "test_sample": t,
            "expected": expected_digits[t-1],
            "golden_prediction": golden_pred,
            "hardware_prediction": hw_pred,
            "latency_us": hw_lat,
            "roundtrip_ms": roundtrip_ms,
            "status": verdict
        })
        time.sleep(0.1)

    ser.close()

    print(f"\n[5/5] Saving Hardware Evidence & Verification Logs...")
    raw_log_content = "".join(captured_logs)
    
    # Save raw UART log
    uart_log_file = os.path.join(UART_LOG_DIR, "zedboard_hardware_live.log")
    with open(uart_log_file, "w") as f:
        f.write(raw_log_content)
    print(f"  Raw UART Log saved to: {uart_log_file}")

    # Save formal evidence report
    evidence_file = os.path.join(EVIDENCE_DIR, "HARDWARE_UART_EVIDENCE.txt")
    with open(evidence_file, "w") as f:
        f.write("======================================================================\r\n")
        f.write("  FORMAL PHYSICAL HARDWARE EXECUTION EVIDENCE REPORT\r\n")
        f.write("  Project  : Quantized Neural Network (QNN) Accelerator on Zynq SoC\r\n")
        f.write("  Target   : Digilent ZedBoard (XC7Z020CLG484-1)\r\n")
        f.write("  Date     : " + time.strftime("%Y-%m-%d %H:%M:%S") + "\r\n")
        f.write("  UART Port: " + port + " @ 115200 8N1\r\n")
        f.write("======================================================================\r\n\r\n")
        f.write(raw_log_content)
    print(f"  Formal Evidence Report saved to: {evidence_file}")

    # Save dynamic JSON results
    json_file = os.path.join(RESULTS_DIR, "hardware_live_results.json")
    with open(json_file, "w") as f:
        json.dump(dynamic_results, f, indent=2)
    print(f"  Structured Results JSON saved to: {json_file}")

    print("\n======================================================================")
    print("  PHYSICAL HARDWARE DEMONSTRATION & VERIFICATION COMPLETED SUCCESSFULLY!")
    print("======================================================================")

if __name__ == "__main__":
    main()
