module riscv(input  logic        clk, reset,
             output logic [31:0] PCF,
             input  logic [31:0] InstrF,
             output logic        MemWriteM,
             output logic [31:0] ALUResultM, WriteDataM,
             input  logic [31:0] ReadDataM);
 
    logic [6:0]  opD;
    logic [2:0]  funct3D, ImmSrcD, ALUControlE;
    logic        funct7b5D;
    logic [4:0]  Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW;
    logic [1:0]  ResultSrcW, ForwardAE, ForwardBE;
    logic        BranchD, JumpD;
    logic        ALUSrcAE, ALUSrcBE;
    logic        ResultSrcEb0, MemtoRegM;
    logic        RegWriteM, RegWriteW;
    logic        ForwardAD, ForwardBD;
    logic        StallF, StallD, FlushD, FlushE;
    logic        PCSrcD;
 
    controller c(clk, reset, FlushE,
                 opD, funct3D, funct7b5D,
                 ImmSrcD, ALUControlE,
                 BranchD, JumpD,
                 ALUSrcAE, ALUSrcBE,
                 ResultSrcW, ResultSrcEb0, MemtoRegM,
                 MemWriteM, RegWriteM, RegWriteW);
 
    datapath dp(clk, reset,
                StallF, StallD, FlushD, FlushE,
                ForwardAE, ForwardBE, ForwardAD, ForwardBD,
                InstrF, ReadDataM,
                ImmSrcD, ALUControlE,
                ALUSrcAE, ALUSrcBE,
                BranchD, JumpD,
                RegWriteW, ResultSrcW,
                PCF, WriteDataM, ALUResultM,
                opD, funct3D, funct7b5D,
                Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW,
                PCSrcD);
 
    hazard hu(Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW,
              BranchD, PCSrcD,
              ResultSrcEb0, MemtoRegM,
              RegWriteM, RegWriteW,
              ForwardAE, ForwardBE, ForwardAD, ForwardBD,
              StallF, StallD, FlushD, FlushE);
 
endmodule
