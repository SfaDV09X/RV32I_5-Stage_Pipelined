module top(input  logic        clk, reset,
           output logic [31:0] WriteData, DataAdr,
           output logic        MemWrite);

    logic [31:0] PC, Instr, ReadData;

    riscv  rv  (clk, reset, PC, Instr, MemWrite, DataAdr, WriteData, ReadData);
    imem   im  (PC, Instr);
    dmem   dm  (clk, MemWrite, DataAdr, WriteData, ReadData);

endmodule
