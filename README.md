# RV32I — 5-Stage Pipelined Processor

## Overview

A 5-stage (Fetch, Decode, Execute, Memory, Writeback) pipelined implementation of the RISC-V RV32I base integer ISA in SystemVerilog. The processor includes a hazard unit with full data forwarding (EX-EX and MEM-EX paths), load-use stall detection, and branch/jump flush logic. A self-checking testbench validates correct in-order retirement of instructions against a reference result.

## Architecture

![RV32I 5-Stage Pipelined Datapath](RV32I_Pipelined.png)

## Repository Structure

```
RV32I_Pipelined/
├── RTL/
│   ├── top.sv
│   ├── riscv.sv
│   ├── datapath.sv
│   ├── hazard.sv
│   ├── controller.sv
│   ├── maindec.sv
│   ├── aludec.sv
│   ├── alu.sv
│   ├── regfile.sv
│   ├── extend.sv
│   ├── adder.sv
│   ├── mux2.sv
│   ├── mux3.sv
│   ├── flopr.sv
│   ├── flopenr.sv
│   ├── floprc.sv
│   ├── flopenrc.sv
│   ├── imem.sv
│   └── dmem.sv
├── TB/
│   └── testbench.sv
├── TEST/
│   ├── rvtest.s
│   └── rvtest.hex
├── RV32I_Pipelined.png
└── README.md
```

## References

- Hennessy, J. L. & Patterson, D. A. — *Computer Architecture: A Quantitative Approach*, 5th Edition. Morgan Kaufmann, 2012.
