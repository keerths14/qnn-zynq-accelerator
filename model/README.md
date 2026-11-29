# Quantized Model

This directory contains the quantized neural network model parameters and memory initialization files used by the Verilog-based QNN accelerator.

## Files

| File | Description |
|---|---|
| `w1.mem` | INT8 weight values for Layer 1 |
| `w2.mem` | INT8 weight values for Layer 2 |
| `b1.mem` | Bias values for Layer 1 |
| `b2.mem` | Bias values for Layer 2 |
| `generate_mem_files.py` | Script for generating model memory initialization files |
| `QNN_INT8_WEIGHTS.npz` | Quantized model weights archive |
| `QNN_RTL_GOLDEN_VECTORS.npz` | Golden vectors used for RTL validation |

## Model Architecture

The model is a two-layer fully connected network:

- **Input:** 784 features
- **Hidden layer:** 16 neurons
- **Output layer:** 10 classes
- **Weight precision:** INT8
- **Accumulator precision:** INT32

The memory initialization files provide the parameters used by the RTL implementation.

---

These files are used in conjunction with the hardware modules in [`rtl`](../rtl/).
