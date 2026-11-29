# QNN Accelerator Architecture

## Overview

The accelerator implements a two-layer fully connected Quantized Neural Network for handwritten digit classification on the Zynq-7000 SoC.

## Neural Network

- **Input layer:** 784 input features
- **Hidden layer:** 16 neurons
- **Output layer:** 10 classes
- **Precision:** INT8
- **Accumulation:** INT32
- **Activation:** ReLU

## Processing Architecture

The design incorporates a 16-Processing-Element (PE) parallel MAC architecture for computation within the neural network.

## PS–PL Integration

The accelerator is integrated with the ARM Processing System through an AXI4-Lite memory-mapped interface.

The Processing System handles software-side control and interaction with the hardware accelerator implemented in Programmable Logic.

## Hardware Platform

- Digilent ZedBoard
- Xilinx Zynq-7000 XC7Z020
- ARM Cortex-A9 Processing System
- Programmable Logic accelerator

