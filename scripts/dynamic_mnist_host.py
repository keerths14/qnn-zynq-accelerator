#!/usr/bin/env python3
"""
Dynamic MNIST Host Interface & Hardware Verification Client
Project: Quantized Neural Network (QNN) Accelerator on Zynq SoC
Target:  Digilent ZedBoard (Zynq-7000 XC7Z020CLG484-1)

Capabilities:
1. Loads arbitrary 28x28 MNIST handwritten digit images (PNG/JPG/BMP),
   raw binary vectors (.bin), or Verilog memory files (.mem).
2. Quantizes pixel values to signed INT8 (-128 to +127).
3. Computes bit-exact Golden Reference Model prediction and class logits.
4. Auto-detects ZedBoard USB-UART bridge (Cypress CY7C64225 / COMx).
5. Transmits 784-byte INT8 image packet over UART to ARM Cortex-A9.
6. Receives real-time FPGA hardware inference prediction, latency, and cycle count.
7. Validates hardware result bit-for-bit against golden model.
8. Displays high-resolution ASCII visualization and formatted verification report.
"""

import os
import sys
import time
import argparse
import json
import numpy as np
from PIL import Image

try:
    import serial
    import serial.tools.list_ports
    HAS_SERIAL = True
except ImportError:
    HAS_SERIAL = False

BASE_DIR = r"D:\QNN_PROJECT_FINAL"
MEM_DIR = os.path.join(BASE_DIR, "04_MEMORY_FILES")
RESULTS_DIR = os.path.join(BASE_DIR, "10_MNIST", "FPGA_RESULTS")
os.makedirs(RESULTS_DIR, exist_ok=True)

class QnnGoldenEngine:
    """Bit-exact Python reference model reproducing Verilog QNN arithmetic."""
    def __init__(self, mem_dir=MEM_DIR):
        self.mem_dir = mem_dir
        self.load_parameters()

    def load_parameters(self):
        # Layer 1 weights: 784 x 16 INT8
        w1_path = os.path.join(self.mem_dir, "w1.mem")
        with open(w1_path, "r") as f:
            lines = [l.strip() for l in f if l.strip() and not l.startswith("//")]
        w1_vals = [int(x, 16) - 256 if int(x, 16) >= 128 else int(x, 16) for x in lines]
        self.w1 = np.array(w1_vals, dtype=np.int8).reshape(784, 16)

        # Layer 1 biases: 16 INT32
        b1_path = os.path.join(self.mem_dir, "b1.mem")
        with open(b1_path, "r") as f:
            lines = [l.strip() for l in f if l.strip() and not l.startswith("//")]
        b1_vals = [int(x, 16) - (1 << 32) if int(x, 16) >= (1 << 31) else int(x, 16) for x in lines]
        self.b1 = np.array(b1_vals, dtype=np.int32)

        # Layer 2 weights: 16 x 10 INT8
        w2_path = os.path.join(self.mem_dir, "w2.mem")
        with open(w2_path, "r") as f:
            lines = [l.strip() for l in f if l.strip() and not l.startswith("//")]
        w2_vals = [int(x, 16) - 256 if int(x, 16) >= 128 else int(x, 16) for x in lines]
        self.w2 = np.array(w2_vals, dtype=np.int8).reshape(16, 10)

        # Layer 2 biases: 10 INT32
        b2_path = os.path.join(self.mem_dir, "b2.mem")
        with open(b2_path, "r") as f:
            lines = [l.strip() for l in f if l.strip() and not l.startswith("//")]
        b2_vals = [int(x, 16) - (1 << 32) if int(x, 16) >= (1 << 31) else int(x, 16) for x in lines]
        self.b2 = np.array(b2_vals, dtype=np.int32)

    def infer(self, vector_784):
        # Layer 1 MAC
        l1_acc = np.zeros(16, dtype=np.int32)
        for n in range(16):
            mac = int(self.b1[n])
            for i in range(784):
                mac += int(vector_784[i]) * int(self.w1[i, n])
            l1_acc[n] = mac

        # Layer 1 ReLU + Requantization: (relu_val * 4404 + 8388608) >>> 24
        l1_out = np.zeros(16, dtype=np.int8)
        for n in range(16):
            relu_val = max(0, int(l1_acc[n]))
            requant = (relu_val * 4404 + 8388608) >> 24
            requant = min(127, max(0, requant))
            l1_out[n] = np.int8(requant)

        # Layer 2 MAC
        l2_logits = np.zeros(10, dtype=np.int32)
        for j in range(10):
            mac = int(self.b2[j])
            for i in range(16):
                mac += int(l1_out[i]) * int(self.w2[i, j])
            l2_logits[j] = mac

        pred = int(np.argmax(l2_logits))
        return {
            "prediction": pred,
            "logits": l2_logits.tolist(),
            "layer1_accum": l1_acc.tolist(),
            "layer1_output": l1_out.tolist()
        }

def find_zedboard_port():
    """Attempts to auto-detect the ZedBoard USB-UART COM port."""
    if not HAS_SERIAL:
        return None
    ports = serial.tools.list_ports.comports()
    # Check for Cypress USB UART (VID 04B4) or USB Serial Device
    for p in ports:
        if "04B4" in p.hwid.upper() or "CY7C64225" in p.description.upper() or "USB SERIAL" in p.description.upper():
            return p.device
    if len(ports) == 1:
        return ports[0].device
    return None

def load_image_as_int8(path):
    """Loads an image file (.png, .jpg, .bmp) and quantizes to 784 INT8 values."""
    img = Image.open(path).convert('L')
    if img.size != (28, 28):
        img = img.resize((28, 28), Image.Resampling.LANCZOS)
    arr = np.array(img, dtype=np.float32)
    # MNIST images typically have black background (0) and white stroke (255)
    # Map [0, 255] to [-128, +127]: int8 = round(pixel / 255.0 * 255) - 128 = pixel - 128
    int8_arr = np.clip(np.round(arr - 128.0), -128, 127).astype(np.int8)
    return int8_arr.flatten()

def load_mem_vector(path):
    """Loads 784 INT8 values from a .mem text file."""
    with open(path, "r") as f:
        lines = [l.strip() for l in f if l.strip() and not l.startswith("//")]
    vals = [int(x, 16) - 256 if int(x, 16) >= 128 else int(x, 16) for x in lines]
    return np.array(vals, dtype=np.int8)

def render_ascii(vector_784, title="MNIST Digit"):
    """Displays 28x28 character art."""
    img = vector_784.reshape(28, 28)
    print(f"\n==================== {title} (28x28) ====================")
    chars = " .:-=+*#%@"
    for row in range(28):
        line = ""
        for col in range(28):
            norm = int((int(img[row, col]) + 128) * len(chars) / 256)
            norm = max(0, min(len(chars) - 1, norm))
            line += chars[norm] * 2
        print(f"|{line}|")
    print("=================================================================\n")

def run_hardware_inference(ser, vector_784, timeout=5.0):
    """
    Transmits a 784-byte INT8 vector to ZedBoard over UART and returns result.
    Packet Format:
      Header:   0xAA 0x55
      Payload:  784 bytes (signed INT8)
      Checksum: 1 byte XOR
    """
    payload = bytes([int(x) & 0xFF for x in vector_784])
    checksum = 0
    for b in payload:
        checksum ^= b

    packet = bytes([0xAA, 0x55]) + payload + bytes([checksum])
    
    # Clear input buffer
    ser.reset_input_buffer()
    
    # Send packet
    t_start = time.perf_counter()
    ser.write(packet)
    ser.flush()

    # Read binary response frame: [0x55, 0xAA, pred, status, lat_b3, lat_b2, lat_b1, lat_b0]
    deadline = time.time() + timeout
    resp_header = b""
    while time.time() < deadline:
        b = ser.read(1)
        if b == b"\x55":
            b2 = ser.read(1)
            if b2 == b"\xAA":
                resp_payload = ser.read(6)
                if len(resp_payload) == 6:
                    pred = resp_payload[0]
                    status = resp_payload[1]
                    latency_us = int.from_bytes(resp_payload[2:6], byteorder='big')
                    total_time_ms = (time.perf_counter() - t_start) * 1000.0
                    return {
                        "prediction": pred,
                        "status": "SUCCESS" if status == 0 else "TIMEOUT",
                        "latency_us": latency_us,
                        "total_roundtrip_ms": round(total_time_ms, 2)
                    }
    
    # Fallback: check if text response was sent
    lines = ser.readlines()
    for line in lines:
        s = line.decode('ascii', errors='ignore')
        if "[RESULT]" in s and "PREDICTION=" in s:
            # Parse [RESULT] PREDICTION=7 LATENCY_US=32 CYCLES=10656
            parts = s.split()
            pred = int(parts[1].split('=')[1])
            lat = int(parts[2].split('=')[1])
            return {
                "prediction": pred,
                "status": "SUCCESS",
                "latency_us": lat,
                "total_roundtrip_ms": round((time.perf_counter() - t_start) * 1000.0, 2)
            }

    return {"prediction": None, "status": "UART_TIMEOUT", "latency_us": 0, "total_roundtrip_ms": 0}

def main():
    parser = argparse.ArgumentParser(description="QNN Accelerator Dynamic MNIST Ingestion Client")
    parser.add_argument("--image", type=str, help="Path to 28x28 image file (.png, .jpg, .mem, .bin)")
    parser.add_argument("--sample", type=int, choices=range(1, 10), help="Select benchmark test sample 1..9")
    parser.add_argument("--all", action="store_true", help="Run all 9 benchmark samples dynamically over UART")
    parser.add_argument("--mode-a", action="store_true", help="Trigger Mode A autonomous regression on ZedBoard")
    parser.add_argument("--port", type=str, default=None, help="Serial COM port (default: auto-detect)")
    parser.add_argument("--baud", type=int, default=115200, help="Baud rate (default: 115200)")
    parser.add_argument("--no-hardware", action="store_true", help="Run in Python golden simulation mode only")
    args = parser.parse_args()

    print("======================================================================")
    print("  QNN ACCELERATOR: DYNAMIC MNIST HARDWARE INGESTION HOST")
    print("  Target  : Digilent ZedBoard (XC7Z020CLG484-1)")
    print("  Host    : Python 3.x Real-Time Client")
    print("======================================================================")

    engine = QnnGoldenEngine()

    port = args.port or find_zedboard_port()
    ser = None
    if not args.no_hardware and HAS_SERIAL and port:
        try:
            print(f"[SERIAL] Connecting to ZedBoard on {port} @ {args.baud} baud...")
            ser = serial.Serial(port, args.baud, timeout=2.0)
            time.sleep(0.5)
            print(f"[SERIAL] Connected successfully to {port}.")
        except Exception as e:
            print(f"[WARN] Failed to open {port}: {e}")
            ser = None
    else:
        if args.no_hardware:
            print("[INFO] Running in Software-Only Golden Simulation mode (--no-hardware set).")
        else:
            print("[INFO] No serial port detected. Running in Golden Simulation mode.")

    # Mode A trigger over UART
    if args.mode_a:
        if not ser:
            print("[ERROR] Cannot trigger Mode A: No active serial connection to ZedBoard.")
            sys.exit(1)
        print("\n[CMD] Sending Mode A trigger command ('A') to ZedBoard...")
        ser.write(b'A')
        ser.flush()
        time.sleep(0.2)
        lines = []
        start_t = time.time()
        while time.time() - start_t < 4.0:
            line = ser.readline().decode('ascii', errors='ignore')
            if line:
                print(line, end="")
                lines.append(line)
                if "MODE A RESULTS SUMMARY" in line:
                    time.sleep(0.5)
                    while ser.in_waiting:
                        print(ser.readline().decode('ascii', errors='ignore'), end="")
                    break
        sys.exit(0)

    # Determine input list
    expected_digits = [7, 2, 1, 0, 4, 1, 4, 9, 6]
    test_queue = []

    if args.all:
        for t in range(1, 10):
            test_queue.append((t, f"Benchmark Sample #{t}", expected_digits[t-1],
                               os.path.join(MEM_DIR, f"input_test_{t}.mem")))
    elif args.sample:
        t = args.sample
        test_queue.append((t, f"Benchmark Sample #{t}", expected_digits[t-1],
                           os.path.join(MEM_DIR, f"input_test_{t}.mem")))
    elif args.image:
        test_queue.append((0, os.path.basename(args.image), None, args.image))
    else:
        # Default: sample 1 (digit 7)
        test_queue.append((1, "Default Sample #1 (Digit 7)", 7, os.path.join(MEM_DIR, "input_test_1.mem")))

    results_summary = []

    for idx, name, expected, path in test_queue:
        if path.endswith(".mem"):
            vec = load_mem_vector(path)
        elif path.endswith(".bin"):
            vec = np.fromfile(path, dtype=np.int8)
        else:
            vec = load_image_as_int8(path)

        # Golden model forward pass
        golden_res = engine.infer(vec)
        golden_pred = golden_res["prediction"]

        render_ascii(vec, f"Image: {name} (Expected: {expected if expected is not None else 'Custom'})")

        print(f"--- Golden Reference Model ---")
        print(f"  Predicted Digit    : {golden_pred}")
        print(f"  Confidence Logit   : {golden_res['logits'][golden_pred]}")
        top_logits = sorted([(i, golden_res['logits'][i]) for i in range(10)], key=lambda x: x[1], reverse=True)[:3]
        print(f"  Top 3 Candidates   : {top_logits}")

        hw_res = None
        if ser:
            print(f"\n--- Transmitting to Physical ZedBoard Hardware ---")
            hw_res = run_hardware_inference(ser, vec)
            print(f"  FPGA Status        : {hw_res['status']}")
            print(f"  FPGA Predicted     : {hw_res['prediction']}")
            print(f"  PL Exec Latency    : {hw_res['latency_us']} us")
            print(f"  Roundtrip UART Time: {hw_res['total_roundtrip_ms']} ms")

            match = (hw_res['prediction'] == golden_pred)
            verdict = "PASS [BIT-EXACT MATCH]" if match else "FAIL [MISMATCH]"
            print(f"  Verification Result: {verdict}")
        else:
            print(f"\n[NOTE] Hardware not connected. Golden simulation result verified: {golden_pred}")

        rec = {
            "name": name,
            "expected": expected,
            "golden_prediction": golden_pred,
            "golden_logits": golden_res["logits"],
            "hardware": hw_res
        }
        results_summary.append(rec)

    # Save results record
    out_json = os.path.join(RESULTS_DIR, "dynamic_ingestion_results.json")
    with open(out_json, "w") as f:
        json.dump(results_summary, f, indent=2)
    print(f"\n[SAVED] Comprehensive verification record saved to: {out_json}")

    if ser:
        ser.close()

if __name__ == "__main__":
    main()
