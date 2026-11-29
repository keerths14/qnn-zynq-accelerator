# Processing System Software

This directory contains the bare-metal software developed for the ARM Processing System of the Zynq-7000 SoC. The software interfaces with the QNN accelerator implemented in Programmable Logic through AXI4-Lite.

## Files

| File | Description |
|---|---|
| `main.c` | Main application for interacting with and executing the QNN accelerator |
| `platform.c` | Platform initialization and supporting software functions |
| `platform.h` | Platform definitions and declarations |
| `qnn_axi.h` | AXI4-Lite register definitions and accelerator interface declarations |
| `qnn_test_vectors.h` | Test data used by the software-side hardware validation |

## PS–PL Integration

The ARM Processing System communicates with the QNN accelerator through the AXI4-Lite memory-mapped interface.

The software manages accelerator interaction, data transfer, execution and prediction retrieval.

## Development Environment

- **Platform:** Xilinx Zynq-7000
- **Board:** Digilent ZedBoard
- **Processor:** ARM Cortex-A9
- **Hardware interface:** AXI4-Lite
- **Development tools:** Xilinx Vitis

---

