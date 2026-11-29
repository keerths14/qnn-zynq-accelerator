# Vivado Hardware Design

This directory contains the Vivado hardware design artifacts and build automation used to integrate and implement the QNN accelerator on the Zynq-7000 SoC.

## Files

| File | Description |
|---|---|
| `build_bitstream.tcl` | Tcl script for automating the FPGA hardware implementation and bitstream generation flow |
| `qnn_pspl.bd` | Vivado block design integrating the Zynq Processing System and QNN accelerator |

## Hardware Platform

- **Board:** Digilent ZedBoard
- **Device:** Xilinx Zynq-7000 XC7Z020
- **Integration:** Processing System–Programmable Logic
- **Interface:** AXI4-Lite

## Build Flow

The Tcl build script automates the hardware design workflow in Vivado, including project setup, design integration and implementation steps.

Refer to the script and project configuration for the required Vivado environment.

---

