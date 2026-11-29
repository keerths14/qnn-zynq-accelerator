# Quantized Model

This directory contains the quantized neural network model parameters and memory initialization files used by the Verilog-based QNN accelerator.

## Files

| File | Description |
|---|---|
| `b1.mem` | Bias initialization data for Layer 1 |
| `b2.mem` | Bias initialization data for Layer 2 |
| `generate_mem_files.py` | Python script for generating model memory initialization files |
| `input.mem` | Input data initialization file |
| `QNN_INT8_WEIGHTS.npz` | Quantized neural network weights archive |
| `QNN_RTL_GOLDEN_VECTORS.npz` | Golden vectors used for RTL validation |
| `w1.mem` | Weight initialization data for Layer 1 |
| `w2.mem` | Weight initialization data for Layer 2 |

## Model Architecture

The model is a two-layer fully connected network:

- **Input:** 784 features
- **Hidden layer:** 16 neurons
- **Output layer:** 10 classes
- **Weight precision:** INT8
- **Accumulator precision:** INT32

The memory initialization files provide the parameters used by the RTL implementation.

## Usage

These model files are used by the Verilog modules in the [`rtl`](../rtl/) directory for neural network inference and by the testbench for validating the accelerator's predictions against the reference outputs.

---

