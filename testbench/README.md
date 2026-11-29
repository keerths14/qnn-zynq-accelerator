# Testbench and Verification

This directory contains the Verilog testbenches, input test vectors and automated testing script used to verify the QNN accelerator.

## Testbench Files

| File | Description |
|---|---|
| `tb_qnn_layer1.v` | Testbench for Layer 1 of the QNN accelerator |
| `tb_qnn_layer2.v` | Testbench for Layer 2 of the QNN accelerator |
| `tb_qnn_top.v` | Testbench for the integrated QNN top-level design |
| `run_9_rtl_tests.py` | Python script for running the RTL benchmark tests |

## Input Test Vectors

The `input_vectors/` directory contains nine input memory files used for benchmark testing.

| File | Description |
|---|---|
| `input_test_1.mem` – `input_test_9.mem` | Input test vectors for RTL validation |

## Verification

The testbench setup supports verification of the individual neural network layers and the integrated top-level accelerator.

The benchmark test vectors are used to evaluate the accelerator's predictions against the reference outputs.

## Running Tests

The automated testing script is provided in this directory. The execution environment and required RTL files should be configured according to the script's dependencies.

---

