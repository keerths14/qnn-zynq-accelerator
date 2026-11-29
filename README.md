# Design and Implementation of a Quantized Neural Network Accelerator on Zynq SoC for Edge Intelligence Applications

A hardware-accelerated Quantized Neural Network (QNN) implemented in Verilog and deployed on the Xilinx Zynq-7000 SoC for handwritten digit classification. The design integrates a 16-Processing-Element (PE) parallel architecture, INT8 quantization, AXI4-Lite communication and ARM Processing System interfacing for edge inference.

## Overview

This project implements a two-layer quantized neural network accelerator for MNIST digit classification on the Digilent ZedBoard (Zynq-7000 XC7Z020). The accelerator executes inference in Programmable Logic (PL), while the ARM Processing System (PS) manages control and communication through an AXI4-Lite interface.

- **Architecture:** 784 → 16 → 10
- **Arithmetic:** INT8 weights and inputs with INT32 accumulation
- **Processing:** 16 parallel processing elements
- **Activation:** ReLU with fixed-point requantization
- **Interface:** AXI4-Lite
- **Platform:** Xilinx Zynq-7000 / Digilent ZedBoard

## System Architecture

The accelerator consists of two fully connected neural network layers integrated with an AXI4-Lite interface for PS–PL communication.

- **Layer 1:** 784 inputs to 16 hidden neurons using parallel MAC processing and ReLU activation.
- **Layer 2:** 16 hidden activations to 10 output classes.
- **Classification:** Argmax-based digit prediction.
- **PS–PL Integration:** Memory-mapped control and communication through AXI4-Lite.

## Hardware Platform

| Component | Specification |
|---|---|
| Development Board | Digilent ZedBoard |
| FPGA | Xilinx Zynq-7000 XC7Z020-CLG484-1 |
| Processing System | ARM Cortex-A9 |
| Programmable Logic Clock | 10 MHz |
| Neural Network | 784 → 16 → 10 |
| Data Precision | INT8 |
| Accumulator | INT32 |
| Interface | AXI4-Lite |

## Results

| Metric | Result |
|---|---|
| PL Inference Latency | 80 µs |
| Benchmark Predictions | 9/9 Passed |
| DSP Utilization | 0 |
| BRAM Utilization | 4 |
| Routed WNS | +41.360 ns |
| DRC Violations | 0 |

## Repository Structure

```text
qnn-zynq-accelerator/
├── rtl/              # Verilog RTL design
├── model/            # Quantized model and memory initialization files
├── testbench/        # RTL verification and test vectors
├── software/          # ARM PS software
├── scripts/           # Build and hardware execution scripts
├── vivado/            # FPGA design and implementation scripts
├── results/           # Timing, utilization and hardware results
├── docs/              # Project documentation
└── images/             # Architecture and hardware images
```

## Technologies

Verilog HDL · FPGA · Zynq-7000 SoC · AXI4-Lite · Quantized Neural Networks · INT8 Quantization · Parallel MAC Architecture · Vivado · Vitis · Embedded C · Python

## Verification and Hardware Validation

The design was verified through RTL simulation and validated on physical ZedBoard hardware. The included verification artifacts and hardware execution logs document benchmark testing and accelerator performance.

## Future Scope

- Optimized parallel MAC architecture
- Improved memory and data-flow organization
- Scaling to larger neural network architectures
- Further optimization for low-power edge inference

---

**Developed as a VLSI Design Lab capstone project.**
