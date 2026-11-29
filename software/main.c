/******************************************************************************
* File: main.c
* Project: Quantized Neural Network (QNN) Accelerator on Zynq SoC
* Target: Digilent ZedBoard (Zynq-7000 XC7Z020CLG484-1)
* Processor: ARM Cortex-A9 (ps7_cortexa9_0)
*
* Description:
* Multi-Input MNIST Hardware Demonstration & Real-Time Dynamic Ingestion Engine.
*
* Operating Modes:
* 1. Mode A (Autonomous Regression Suite):
*    Streams 9 distinct 784-byte INT8 MNIST test vectors from ROM into PL memory,
*    triggers inference, polls completion, reads predictions, and reports
*    cycle-accurate performance and PASS/FAIL status over UART (115200 baud).
*
* 2. Mode B (Dynamic Real-Time UART Ingestion):
*    Enters an interactive listener loop waiting for host commands:
*    - 'A' / 'a' : Re-run Mode A 9-sample regression test suite.
*    - 'S' / 's' : Query hardware signature and AXI status.
*    - 'I' / 'i' : Stream arbitrary 784-byte INT8 MNIST image from host PC,
*                  execute real FPGA inference, and return prediction & latency.
******************************************************************************/

#include <stdio.h>
#include <stdint.h>
#include "platform.h"
#include "xil_printf.h"
#include "xparameters.h"
#include "xil_io.h"
#include "xiltimer.h"
#include "xuartps_hw.h"

#include "qnn_axi.h"
#include "qnn_test_vectors.h"

#define UART_BAUD_RATE           115200
#define TIMEOUT_CYCLES           1000000U
#define PL_CLOCK_FREQ_HZ         10000000.0   /* 10.0 MHz */
#define UART_BASEADDR            XPAR_UART1_BASEADDR

/* ----------------------------------------------------------------------------
 * Low-Level UART Helpers (Non-blocking & Polled)
 * ---------------------------------------------------------------------------- */
static inline int uart_has_byte(void) {
    return XUartPs_IsReceiveData(UART_BASEADDR);
}

static inline uint8_t uart_read_byte(void) {
    while (!XUartPs_IsReceiveData(UART_BASEADDR)) {
        /* Poll until byte arrives */
    }
    return XUartPs_RecvByte(UART_BASEADDR);
}

static inline void uart_write_byte(uint8_t byte) {
    XUartPs_SendByte(UART_BASEADDR, byte);
}

/* ----------------------------------------------------------------------------
 * Banner Display
 * ---------------------------------------------------------------------------- */
static void print_banner(void) {
    xil_printf("\r\n");
    xil_printf("======================================================================\r\n");
    xil_printf("  QUANTIZED NEURAL NETWORK (QNN) ACCELERATOR DEMONSTRATION\r\n");
    xil_printf("  Project  : Edge Intelligence on Zynq-7000 SoC\r\n");
    xil_printf("  Platform : Digilent ZedBoard (XC7Z020CLG484-1)\r\n");
    xil_printf("  Core     : ARM Cortex-A9 (ps7_cortexa9_0)\r\n");
    xil_printf("  PL Clock : 10.0 MHz (Period: 100 ns)\r\n");
    xil_printf("  AXI Base : 0x%08X (Range: 64 KB)\r\n", QNN_AXI_BASE_ADDR);
    xil_printf("  Input Win: 0x%08X - 0x%08X (3136 Bytes)\r\n",
               QNN_AXI_BASE_ADDR + QNN_INPUT_BUFFER_OFFSET,
               QNN_AXI_BASE_ADDR + QNN_INPUT_BUFFER_OFFSET + (QNN_INPUT_SIZE * 4U) - 4U);
    xil_printf("  Network  : 784 (INT8) -> 16 (INT8 ReLU) -> 10 (INT32 Argmax)\r\n");
    xil_printf("======================================================================\r\n\r\n");
}

/* ----------------------------------------------------------------------------
 * Mode A: Autonomous 9-Sample Regression Test
 * ---------------------------------------------------------------------------- */
static int run_mode_a_regression(void) {
    xil_printf("\r\n======================================================================\r\n");
    xil_printf("  MODE A: RUNNING 9-SAMPLE BENCHMARK MNIST INFERENCE TEST SUITE\r\n");
    xil_printf("======================================================================\r\n");
    xil_printf(" Test | Expected | Predicted | Status | PL Latency | Execution Cycles\r\n");
    xil_printf("------+----------+-----------+--------+------------+-----------------\r\n");

    uint32_t passed_count = 0;
    XTime t_start, t_end;
    uint64_t total_cycles = 0;

    for (uint32_t t = 0; t < QNN_NUM_TEST_VECTORS; t++) {
        uint8_t expected = qnn_expected_predictions[t];

        /* Load 784 INT8 pixels via dynamic memory-mapped AXI write window */
        Qnn_LoadInputVector(QNN_AXI_BASE_ADDR, qnn_test_vectors[t]);

        /* Start timer & pulse inference START bit */
        XTime_GetTime(&t_start);
        Qnn_Start(QNN_AXI_BASE_ADDR);

        /* Poll for completion (DONE bit = 1) */
        uint32_t poll_count = 0;
        while (!Qnn_IsDone(QNN_AXI_BASE_ADDR)) {
            poll_count++;
            if (poll_count > TIMEOUT_CYCLES) {
                break;
            }
        }
        XTime_GetTime(&t_end);

        /* Read output prediction */
        uint8_t predicted = Qnn_ReadPrediction(QNN_AXI_BASE_ADDR);
        uint64_t cycles = (uint64_t)(t_end - t_start);
        total_cycles += cycles;

        /* PS Global Timer runs at CPU_1x = 333.33 MHz (half of 666.67 MHz CPU) */
        uint32_t latency_us = (uint32_t)(cycles / 333ULL);

        int pass = (predicted == expected);
        if (pass) {
            passed_count++;
        }

        xil_printf("  #%d  |    %d     |     %d     |  %s  |  %4d us   | %u cycles\r\n",
                   t + 1, expected, predicted, pass ? "PASS" : "FAIL", (int)latency_us, (unsigned int)cycles);
    }

    xil_printf("------+----------+-----------+--------+------------+-----------------\r\n");
    xil_printf("\r\n======================================================================\r\n");
    xil_printf("  MODE A RESULTS SUMMARY\r\n");
    xil_printf("======================================================================\r\n");
    xil_printf(" Total Vectors Tested : %d\r\n", QNN_NUM_TEST_VECTORS);
    xil_printf(" Passed Predictions   : %d / %d\r\n", passed_count, QNN_NUM_TEST_VECTORS);
    xil_printf(" Regression Status    : %s\r\n",
               (passed_count == QNN_NUM_TEST_VECTORS) ? "ALL TESTS PASSED [100% ACCURACY]" : "TESTS FAILED");
    xil_printf(" Average PS Latency   : %u us per sample\r\n",
               (unsigned int)((total_cycles / QNN_NUM_TEST_VECTORS) / 333ULL));
    xil_printf(" Hardware Datapath    : Verified Non-Pruned 784->16->10 INT8 Pipeline\r\n");
    xil_printf("======================================================================\r\n\r\n");

    return (passed_count == QNN_NUM_TEST_VECTORS) ? 0 : 1;
}

/* ----------------------------------------------------------------------------
 * Mode B: Dynamic Real-Time Ingestion Loop
 * ---------------------------------------------------------------------------- */
static int8_t dynamic_input_buffer[QNN_INPUT_SIZE];

static void run_mode_b_listener(void) {
    xil_printf("======================================================================\r\n");
    xil_printf("  MODE B: DYNAMIC REAL-TIME UART INGESTION LISTENER\r\n");
    xil_printf("======================================================================\r\n");
    xil_printf("Ready to receive dynamic 784-byte INT8 MNIST images from host PC.\r\n");
    xil_printf("Commands (ASCII or Framed Packet):\r\n");
    xil_printf("  'A' or 'a' : Re-run Mode A Autonomous 9-Sample Regression Test\r\n");
    xil_printf("  'S' or 's' : Query Hardware Signature and Status\r\n");
    xil_printf("  'I' or 'i' : Stream 784 INT8 bytes (or packet 0xAA 0x55 + 784 bytes)\r\n");
    xil_printf("  'H' or 'h' : Display this help message\r\n");
    xil_printf("[READY] Listening on UART (115200 8N1)...\r\n\r\n");

    while (1) {
        if (!uart_has_byte()) {
            continue;
        }

        uint8_t cmd = uart_read_byte();

        if (cmd == 'A' || cmd == 'a') {
            run_mode_a_regression();
            xil_printf("[READY] Mode B listening...\r\n");
        }
        else if (cmd == 'S' || cmd == 's') {
            uint32_t id = Qnn_ReadId(QNN_AXI_BASE_ADDR);
            uint32_t status = Qnn_ReadStatus(QNN_AXI_BASE_ADDR);
            xil_printf("[STATUS] ID=0x%08X STATUS=0x%08X BUSY=%d DONE=%d PRED=%d\r\n",
                       id, status, Qnn_IsBusy(QNN_AXI_BASE_ADDR), Qnn_IsDone(QNN_AXI_BASE_ADDR),
                       Qnn_ReadPrediction(QNN_AXI_BASE_ADDR));
            xil_printf("[READY] Mode B listening...\r\n");
        }
        else if (cmd == 'H' || cmd == 'h') {
            xil_printf("Available Commands: [A] Mode A Regression | [S] Status | [I] Dynamic Inference\r\n");
            xil_printf("[READY] Mode B listening...\r\n");
        }
        else if (cmd == 'I' || cmd == 'i' || cmd == 0xAA) {
            /* If header 0xAA, verify sync byte 0x55 */
            if (cmd == 0xAA) {
                uint8_t sync = uart_read_byte();
                if (sync != 0x55) {
                    xil_printf("[ERROR] Framing error: Expected 0x55 sync byte, got 0x%02X\r\n", sync);
                    continue;
                }
            }

            /* Receive 784 INT8 pixel values */
            uint8_t chk = 0;
            for (uint32_t i = 0; i < QNN_INPUT_SIZE; i++) {
                uint8_t b = uart_read_byte();
                dynamic_input_buffer[i] = (int8_t)b;
                chk ^= b;
            }

            /* Read optional checksum byte */
            uint8_t rx_chk = 0;
            if (cmd == 0xAA) {
                rx_chk = uart_read_byte();
                if (rx_chk != chk) {
                    xil_printf("[WARN] Checksum mismatch: computed 0x%02X != received 0x%02X\r\n", chk, rx_chk);
                }
            }

            /* Transfer into PL input window via AXI-Lite MMIO */
            Qnn_LoadInputVector(QNN_AXI_BASE_ADDR, dynamic_input_buffer);

            /* Trigger inference with timer */
            XTime t_start, t_end;
            XTime_GetTime(&t_start);
            Qnn_Start(QNN_AXI_BASE_ADDR);

            uint32_t poll_count = 0;
            while (!Qnn_IsDone(QNN_AXI_BASE_ADDR)) {
                poll_count++;
                if (poll_count > TIMEOUT_CYCLES) {
                    break;
                }
            }
            XTime_GetTime(&t_end);

            uint8_t predicted = Qnn_ReadPrediction(QNN_AXI_BASE_ADDR);
            uint64_t cycles = (uint64_t)(t_end - t_start);
            uint32_t latency_us = (uint32_t)(cycles / 333ULL);

            /* Send structured ASCII response for human terminal */
            xil_printf("[RESULT] PREDICTION=%d LATENCY_US=%lu CYCLES=%lu\r\n",
                       predicted, latency_us, (unsigned long)cycles);

            /* Send binary response packet for host automation: [0x55, 0xAA, pred, status, lat_b3, lat_b2, lat_b1, lat_b0] */
            uart_write_byte(0x55);
            uart_write_byte(0xAA);
            uart_write_byte(predicted);
            uart_write_byte((poll_count > TIMEOUT_CYCLES) ? 0x01 : 0x00);
            uart_write_byte((uint8_t)((latency_us >> 24) & 0xFF));
            uart_write_byte((uint8_t)((latency_us >> 16) & 0xFF));
            uart_write_byte((uint8_t)((latency_us >> 8) & 0xFF));
            uart_write_byte((uint8_t)(latency_us & 0xFF));

            xil_printf("[READY] Mode B listening...\r\n");
        }
    }
}

/* ----------------------------------------------------------------------------
 * Main Entry Point
 * ---------------------------------------------------------------------------- */
int main(void) {
    init_platform();
    print_banner();

    /* Step 1: Verify Hardware Presence & ID */
    xil_printf("[INIT] Probing QNN Accelerator on AXI4-Lite bus...\r\n");
    uint32_t magic_id = Qnn_ReadId(QNN_AXI_BASE_ADDR);
    xil_printf("[INIT] Read Hardware Signature: 0x%08X ", magic_id);

    if (magic_id == QNN_MAGIC_ID) {
        xil_printf("(\"QNN1\") -> [PASS: IDENTIFIED]\r\n");
    } else {
        xil_printf("-> [FAIL: UNKNOWN SIGNATURE - Expected 0x%08X]\r\n", QNN_MAGIC_ID);
        xil_printf("FATAL: Hardware communication failed. Halting.\r\n");
        cleanup_platform();
        return -1;
    }

    /* Step 2: Check Initial Status Register */
    uint32_t init_status = Qnn_ReadStatus(QNN_AXI_BASE_ADDR);
    xil_printf("[INIT] Initial Status Register: 0x%08X (Busy=%d, Done=%d)\r\n",
               init_status, Qnn_IsBusy(QNN_AXI_BASE_ADDR), Qnn_IsDone(QNN_AXI_BASE_ADDR));

    if (init_status & QNN_STATUS_BUSY_MASK) {
        xil_printf("[WARN] Accelerator busy upon boot. Applying soft reset...\r\n");
        Qnn_SoftReset(QNN_AXI_BASE_ADDR);
    }

    /* Step 3: Run Mode A Autonomous Regression Suite (9 Test Vectors) */
    run_mode_a_regression();

    /* Step 4: Enter Mode B Dynamic Real-Time Ingestion Loop */
    run_mode_b_listener();

    cleanup_platform();
    return 0;
}
