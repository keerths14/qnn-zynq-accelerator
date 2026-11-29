
# Design and Implementation of a Quantized Neural Network Accelerator on Zynq SoC

A hardware-accelerated Quantized Neural Network (QNN) for MNIST handwritten digit classification, implemented in Verilog HDL and deployed on the Xilinx Zynq-7000 SoC using the Digilent ZedBoard.

---

## Overview

This project presents the design, RTL implementation, verification and hardware deployment of an INT8 Quantized Neural Network accelerator for edge intelligence applications.

The accelerator implements a handwritten digit classification network using dedicated parallel Multiply-Accumulate (MAC) processing elements in Programmable Logic (PL), integrated with the ARM Processing System (PS) through an AXI4-Lite interface.

The design targets efficient neural network inference using integer arithmetic, enabling hardware-based computation with reduced numerical precision.

## Architecture

The implemented neural network consists of:

- **Input Layer:** 784 input pixels
- **Hidden Layer:** 16 neurons with ReLU activation
- **Output Layer:** 10 classes for digit classification (0–9)

### Hardware Architecture

- INT8 input and weight representation
- INT32 accumulation
- 16-processing-element parallel MAC architecture
- ReLU activation
- Fixed-point requantization
- Hardware argmax classification
- AXI4-Lite memory-mapped interface
- ARM Processing System–Programmable Logic integration

## Hardware Platform

| Component | Specification |
|---|---|
| SoC | Xilinx Zynq-7000 |
| FPGA | XC7Z020 |
| Development Board | Digilent ZedBoard |
| Processing System | Dual-Core ARM Cortex-A9 |
| Programmable Logic | FPGA fabric |
| Hardware Description Language | Verilog HDL |
| Interface | AXI4-Lite |
| Development Tools | AMD Vivado 2025.2, Vitis 2025.2 |

## System Architecture

The accelerator is implemented in Programmable Logic and controlled through the ARM Processing System.

The PS-PL architecture enables software to configure the accelerator, transfer input data and initiate inference through a memory-mapped interface.

### Processing Flow

1. Input image acquisition
2. Pixel preprocessing and quantization
3. Input vector transfer to accelerator memory
4. Parallel MAC-based computation
5. INT32 accumulation
6. Requantization and ReLU processing
7. Output score generation
8. Argmax-based digit classification

## Quantization

The network uses integer arithmetic to reduce the computational requirements of inference.

| Parameter | Representation |
|---|---|
| Input | INT8 |
| Weights | INT8 |
| Accumulator | INT32 |
| Requantization | Fixed-point multiplier and shift |
| Activation | ReLU |
| Classification | Argmax |

Requantization is implemented using fixed-point arithmetic:

`(acc * 4404 + 8388608) >>> 24`

This enables the conversion of accumulated integer values into the required quantized representation without floating-point computation in the accelerator datapath.

## RTL Design

The accelerator was implemented using modular Verilog RTL.

The hardware design includes:

- Parallel MAC processing architecture
- Neural network computation datapath
- Requantization logic
- ReLU activation logic
- Classification logic
- On-chip memory organization
- FSM-based accelerator control
- AXI4-Lite slave interface

## PS–PL Integration

The accelerator is integrated with the ARM Processing System through an AXI4-Lite memory-mapped interface.

The PS acts as the host controller for accelerator configuration, input data transfer, execution and result retrieval.

The system also supports dynamic host image ingestion through UART using a standalone Vitis software application.

## Verification and Hardware Validation

The accelerator underwent RTL simulation, synthesis, implementation and physical hardware validation.

Verification and deployment included:

- RTL simulation and waveform analysis
- Functional verification of accelerator operations
- Hardware synthesis and implementation
- Static timing analysis
- Design Rule Check (DRC)
- PS–PL integration
- ZedBoard hardware testing
- Dynamic input image testing

## Results

| Metric | Result |
|---|---|
| PL Inference Latency | 80 µs |
| Benchmark Digit Accuracy | 100% |
| PL Clock Frequency | 10 MHz |
| LUT Utilization | 19,475 LUTs |
| Flip-Flops | 801 |
| Block RAM | 4 RAMB36E1 |
| Timing | Positive timing margins |
| DRC | 0 violations |

The deployed accelerator achieved deterministic Programmable Logic inference latency of 80 µs across benchmark test digits, with hardware predictions demonstrating equivalence to the software reference implementation during dynamic image testing.

## Tools and Technologies

- Verilog HDL
- FPGA Design
- Zynq-7000 SoC
- AXI4-Lite
- Quantized Neural Networks
- INT8 Arithmetic
- Fixed-Point Arithmetic
- RTL Verification
- AMD Vivado
- AMD Vitis
- Python
- MNIST

## Repository Structure

```text
qnn-zynq-accelerator/
│
├── rtl/
│   ├── accelerator_top.v
│   ├── mac_unit.v
│   ├── controller.v
│   ├── requantization.v
│   └── ...
│
├── testbench/
│   ├── ...
│
├── software/
│   ├── ...
│
├── model/
│   ├── ...
│
├── docs/
│   ├── architecture/
│   ├── results/
│   └── ...
│
├── images/
│   ├── ...
│
└── README.md
```

*The repository structure will be updated to reflect the actual source files.*

## Future Scope

- Optimisation of FPGA resource utilisation
- Higher-throughput parallel processing architectures
- Evaluation at higher PL clock frequencies
- Support for larger neural network architectures
- Exploration of scalable hardware acceleration for edge AI applications

---

**Developed as a hardware acceleration project exploring Quantized Neural Networks, FPGA-based inference and edge intelligence using the Zynq-7000 SoC.**
</markdown>
