# RTL Design

This directory contains the Verilog HDL implementation of the quantized neural network accelerator, including the individual neural network layers, top-level integration and AXI4-Lite interface.

## RTL Modules

| File | Description |
|---|---|
| `qnn_layer1.v` | Implements the first fully connected layer (784 input features → 16 hidden neurons) with parallel MAC processing and activation logic. |
| `qnn_layer2.v` | Implements the output layer (16 hidden activations → 10 output classes). |
| `qnn_top.v` | Integrates the neural network layers into the accelerator's top-level datapath. |
| `qnn_axi_lite.v` | Implements the AXI4-Lite interface for communication between the Zynq Processing System and the QNN accelerator in Programmable Logic. |

## Architecture

The accelerator uses a two-layer fully connected neural network architecture:

- **Layer 1:** 784 → 16
- **Layer 2:** 16 → 10
- **Data precision:** INT8
- **Accumulation:** INT32
- **Processing architecture:** Parallel Processing Elements (PEs)
- **Activation:** ReLU in the hidden layer

## Hardware Integration

The RTL design is integrated with the Zynq-7000 Processing System through an AXI4-Lite memory-mapped interface. The ARM Processing System controls accelerator operation and exchanges data with the Programmable Logic.

## Verification

The RTL modules were verified using Verilog testbenches and benchmark input vectors. The complete design was subsequently synthesized and validated on the Digilent ZedBoard.

---

For testbenches and verification files, see the [`testbench`](../testbench/) directory.

