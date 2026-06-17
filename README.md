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

## Working

This core extends the single-cycle version by splitting the same five logical phases across four pipeline register boundaries. Signal names carry a stage suffix — `F`/`D`/`E`/`M`/`W` for Fetch/Decode/Execute/Memory/Writeback — so any value's journey through the pipeline can be traced just by reading the suffix. It also adds `jal` and `lui` support beyond the single-cycle version.

**Top-level integration (`top.sv`, `riscv.sv`).** `top.sv` instantiates `riscv` (the pipelined core), `imem`, and `dmem`, mirroring the single-cycle version's top-level split between core and memories. `riscv.sv` instantiates three blocks and wires them together: `controller` (pipelined control signals), `datapath` (the actual pipeline registers and datapath logic), and `hazard` (the hazard unit, described below). All three see the same decode-stage fields (`opD`, `funct3D`, `funct7b5D`, `Rs1D`, `Rs2D`) and pipeline-tracking signals (`RdE`, `RdM`, `RdW`), which is what lets the hazard unit reason about the whole pipeline from one place.

**Fetch (F).** Inside `datapath.sv`: `PCF` is held in a `flopenr` instance (`flopenr.sv` — a resettable register with an *enable* input but no clear), enabled by `~StallF` so a stall simply holds the PC steady for a cycle. An `adder.sv` instance (`pcadd4`) computes `PCPlus4F` in parallel, and a `mux2.sv` instance (`pcmux`) chooses between it and a branch/jump target computed one stage ahead in Decode (`PCTargetD`), based on `PCSrcD`. `imem.sv` (loaded via `$readmemh("rvtest.hex", RAM)`, addressed by `a[31:2]`) returns `InstrF`.

**IF/ID boundary.** A `flopenrc` instance (`flopenrc.sv` — resettable, *clearable*, *and* enabled, the combination of all three control inputs) latches `{InstrF, PCF, PCPlus4F}` into `{InstrD, PCD, PCPlus4D}`. It needs all three: `reset` for power-up, `~StallD` as the enable (so a stalled Decode stage doesn't silently accept a new instruction), and `FlushD` to clear it to a NOP when a branch/jump resolved in Decode invalidates whatever was just fetched behind it.

**Decode (D).** Instruction fields are extracted directly from `InstrD`. `regfile` (`regfile.sv`) reads both source registers, and `extend` (`extend.sv`) sign-extends the immediate using a 3-bit `ImmSrcD` selector — one more bit than the single-cycle version's `extend.sv`, because this core adds J-type (`jal`) and U-type (`lui`) immediate formats alongside I/S/B. Branch comparison (`EqualD`) and jump detection happen here rather than in Execute: `PCSrcD = (BranchD & EqualD) | JumpD`, which is what limits the branch penalty to 1 cycle instead of 2. Two `mux2.sv` instances (`fwdamuxD`/`fwdbmuxD`), driven by `ForwardAD`/`ForwardBD` from the hazard unit, let that comparator read `ALUResultM` instead of a stale register-file value when a branch operand was produced by the instruction immediately ahead. A second `adder.sv` instance (`branchadd`) computes `PCTargetD = PCD + ImmExtD`.

**ID/EX boundary.** A `floprc` instance (`floprc.sv` — resettable and clearable, but *not* enabled, since a stall never needs to hold this boundary steady — only to bubble it) latches operands, destination register, immediate, and `PCPlus4D` into the `E`-suffixed signals, clearable by `FlushE`.

**Execute (E).** Two `mux3.sv` instances (`fwdamuxE`/`fwdbmuxE`, a generic 3:1 mux selecting `d0`/`d1`/`d2` via a 2-bit selector) implement the actual forwarding: each ALU operand is chosen from the registered value (`RD1E`/`RD2E`), a producer that just finished in Memory (`ALUResultM`, closing what would otherwise be a 1-cycle bubble), or a producer that just finished in Writeback (`ResultW`, closing a 2-cycle gap), based on `ForwardAE`/`ForwardBE` from the hazard unit. Two more `mux2.sv` instances (`srcamux`/`srcbmux`) then apply `ALUSrcAE`/`ALUSrcBE`: `srcamux` can substitute a literal zero for `SrcAE` (only used for `lui`, whose result is simply `0 + ImmExt`), and `srcbmux` can substitute the sign-extended immediate for `SrcBE`. `alu.sv` itself is implemented differently here than in the single-cycle core: instead of a signed comparison operator for `slt`, it computes the result as a conditional add/subtract (`condinvb`/`sum`, inverting and adding 1 for subtract) and derives `slt` from the sign of the result combined with an explicit overflow bit `v` — the standard two's-complement overflow-aware comparison, rather than relying on a `$signed` compare that a real ALU circuit wouldn't have.

**EX/MEM and MEM/WB boundaries.** Two plain `flopr` instances (`flopr.sv` — reset only, no enable or clear, since by this point any hazard has already been resolved upstream) carry `{ALUResultE, WriteDataE, RdE, PCPlus4E}` into the `M`-suffixed signals, and then `{ALUResultM, ReadDataM, RdM, PCPlus4M}` into the `W`-suffixed signals. The actual memory access happens outside `datapath.sv`, in `top.sv`'s `dmem` instance, gated by `MemWriteM`.

**Writeback (W).** A `mux3.sv` instance (`resultmux`), selected by the 2-bit `ResultSrcW`, picks the value written to the register file: the ALU result, the memory's read data, or `PCPlus4W` (the return-address path for `jal`). `regfile.sv` writes on the *falling* edge of the clock while reads stay combinational, so a value written back in stage W is visible to a Decode-stage read in the very next cycle — no explicit WB→Decode forwarding path is needed for that case.

**Control-signal pipelining (`controller.sv`).** Control doesn't just get computed once in Decode and held — `maindec` and `aludec` decode the opcode in Decode exactly as in the single-cycle version, but `controller.sv` then carries the relevant control bits down the pipeline in lockstep with the data, using its own dedicated registers: a `floprc` (clearable by `FlushE`) into Execute, then two more `flopr` instances into Memory and Writeback. This is why, for example, `MemWriteM` exists as a distinct, already-pipelined signal by the time the Memory stage needs it, rather than being recomputed from a delayed opcode.

**Hazard unit (`hazard.sv`, instantiated as `hu` in `riscv.sv`).** Forwarding into Execute is detected by directly comparing register numbers still in flight: if `Rs1E`/`Rs2E` matches `RdM` and `RegWriteM` is set, `ForwardAE`/`ForwardBE` select the Memory-stage result (`2'b10`); if it instead matches `RdW` with `RegWriteW` set, they select the Writeback-stage result (`2'b01`); otherwise the registered value is used. `ForwardAD`/`ForwardBD` apply the same idea one stage earlier, specifically for branch operands that need to be ready by Decode. A load-use hazard (`lwStall`: a `lw` sitting in Execute, `ResultSrcEb0` set, whose destination matches a register Decode is about to read) and a branch-source hazard (`branchStall`: a producer still in Execute feeding the branch comparison) both assert `StallF`/`StallD` to hold Fetch and Decode for one cycle while `FlushE` injects a bubble into Execute. A taken branch or jump (`PCSrcD`) asserts `FlushD`, squashing whatever was speculatively fetched behind it.

| Instruction | Format | ALUSrcA | ALUSrcB | ALU Operation | Write-back Source |
|---|---|---|---|---|---|
| `add` | R | reg | reg | `SrcA + SrcB` | ALU result |
| `sub` | R | reg | reg | `SrcA - SrcB` | ALU result |
| `and` | R | reg | reg | `SrcA & SrcB` | ALU result |
| `or` | R | reg | reg | `SrcA \| SrcB` | ALU result |
| `xor` | R | reg | reg | `SrcA ^ SrcB` | ALU result |
| `slt` | R | reg | reg | `SrcA < SrcB` (signed) | ALU result |
| `addi` | I-ALU | reg | imm | `SrcA + ImmExt` | ALU result |
| `andi` | I-ALU | reg | imm | `SrcA & ImmExt` | ALU result |
| `ori` | I-ALU | reg | imm | `SrcA \| ImmExt` | ALU result |
| `xori` | I-ALU | reg | imm | `SrcA ^ ImmExt` | ALU result |
| `slti` | I-ALU | reg | imm | `SrcA < ImmExt` (signed) | ALU result |
| `lw` | I-load | reg | imm | `SrcA + ImmExt` | Memory data |
| `sw` | S | reg | imm | `SrcA + ImmExt` | — |
| `beq` | B | — | — | — (resolved by `EqualD` in Decode) | — |
| `jal` | J | — | — | — (target from a separate Decode adder) | `PC + 4` |
| `lui` | U | zero | imm | `0 + ImmExt` | ALU result |

**Testbench and test program (`TB/`, `TEST/`).** `TB/testbench.sv` instantiates `top` as the DUT, generates a 10 ns-period clock and reset pulse, and checks every store the same way the single-cycle testbench does: a store of value 25 to address 100 means the reference program completed correctly; a store to any address other than the known intermediate (96) or final (100) address means the run failed — printed directly via `$display`, with no waveform inspection required. The reference program itself, `TEST/rvtest.s` (assembled into `TEST/rvtest.hex`, the file `imem.sv` actually loads), is the identical instruction sequence used by the single-cycle core's testbench — meaning this run exercises `addi`/`or`/`and`/`add`/`sub`/`slt`/`beq`/`sw`/`lw` and, by construction, the forwarding and stall logic those data-dependent instructions trigger back-to-back in a pipeline, but it doesn't exercise the `jal`/`lui` support this core adds over the single-cycle version.

This project demonstrates 5-stage pipelining (Fetch/Decode/Execute/Memory/Writeback), structural/data/control hazards, data forwarding (EX/MEM and MEM/WB → EX), load-use hazard detection and stalling, early branch resolution and pipeline flushing, pipeline register design (enable, clear, and combined variants), and SystemVerilog RTL design.

## References

- Hennessy, J. L. & Patterson, D. A. — *Computer Architecture: A Quantitative Approach*, 5th Edition. Morgan Kaufmann, 2012.
