module top(input  logic        clk, reset,
           output logic [31:0] WriteData, DataAdr,
           output logic        MemWrite);

    logic [31:0] PC, Instr, ReadData, RamRD, ClintRD, BusRD, RamWD;
    logic [3:0]  be;
    logic [2:0]  MemOp;
    logic        MTIP, InRam, InClint, InIO, Ok;

    riscv  rv  (clk, reset, PC, Instr, MemWrite, MemOp, DataAdr, WriteData, ReadData, MTIP);

    // data-side address decode in MEM (a faulting access was cancelled in EX and never gets here)
    pma    pm  (DataAdr, MemOp[1:0], InRam, InClint, InIO, Ok);

    lsu    ls  (MemWrite, MemOp, DataAdr, WriteData, BusRD, be, RamWD, ReadData);
    mem #(.DEFAULT_PROG("rvtest.hex")) ram (clk, PC, Instr, DataAdr, be & {4{InRam}}, RamWD, RamRD);
    clint  tmr (clk, reset, DataAdr[15:0], MemWrite & InClint, WriteData, ClintRD, MTIP);

    // test I/O reads as 0; the testbench watches stores to it (console / halt mailboxes)
    assign BusRD = InRam ? RamRD : (InClint ? ClintRD : 32'b0);

endmodule
