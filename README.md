# RV32I — 5-Stage Pipelined Processor

## Overview

This repository contains a 5-stage pipelined processor (Fetch, Decode, Execute, Memory, Writeback) that implements the RISC-V RV32I instruction set in SystemVerilog, extended with CSR instructions, precise machine-mode traps and a machine timer interrupt.

The design was checked against the official RISC-V architectural tests (riscv-arch-test, ACT4 framework) with the Sail reference model: all tests pass.

## Repository Structure

```
RV32I_5-Stage_Pipelined/
├── RTL/
│   ├── top.sv
│   ├── riscv.sv
│   ├── datapath.sv
│   ├── hazard.sv
│   ├── controller.sv
│   ├── maindec.sv
│   ├── aludec.sv
│   ├── instrchk.sv
│   ├── csr.sv
│   ├── alu.sv
│   ├── branchcmp.sv
│   ├── lsu.sv
│   ├── regfile.sv
│   ├── extend.sv
│   ├── adder.sv
│   ├── mux2.sv
│   ├── mux3.sv
│   ├── flopr.sv
│   ├── flopenr.sv
│   ├── floprc.sv
│   ├── flopenrc.sv
│   ├── pma.sv
│   ├── clint.sv
│   └── mem.sv
├── TB/
│   └── testbench.sv
├── TEST/
│   ├── rvtest.s
│   └── rvtest.hex
└── README.md
```

## References

- Hennessy, J. L. & Patterson, D. A. — *Computer Architecture: A Quantitative Approach*, 5th Edition. Morgan Kaufmann, 2012.
- *The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture* and *Volume II: Privileged Architecture*, version 20260120, RISC-V International — https://docs.riscv.org
