# Verification Methodology

## RTL Verification

The accelerator was verified using Verilog testbenches for the individual neural network layers and the integrated top-level design.

## Testbench Components

- Layer 1 testbench
- Layer 2 testbench
- Top-level accelerator testbench
- Benchmark input vectors

## Benchmark Validation

Nine benchmark input samples were used for testing the accelerator predictions against reference outputs.

## Hardware Validation

The accelerator was subsequently deployed and validated on the Digilent ZedBoard.

Hardware execution logs and validation evidence are available in the [`results`](../results/) directory.

