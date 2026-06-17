module datapath(input  logic        clk, reset,
                input  logic        StallF, StallD, FlushD, FlushE,
                input  logic [1:0]  ForwardAE, ForwardBE,
                input  logic        ForwardAD, ForwardBD,
                input  logic [31:0] InstrF, ReadDataM,
                input  logic [2:0]  ImmSrcD, ALUControlE,
                input  logic        ALUSrcAE, ALUSrcBE,
                input  logic        BranchD, JumpD,
                input  logic        RegWriteW,
                input  logic [1:0]  ResultSrcW,
                output logic [31:0] PCF, WriteDataM, ALUResultM,
                output logic [6:0]  opD,
                output logic [2:0]  funct3D,
                output logic        funct7b5D,
                output logic [4:0]  Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW,
                output logic        PCSrcD);

    logic [31:0] PCNextF, PCPlus4F;
    logic [31:0] InstrD, PCD, PCPlus4D;
    logic [31:0] RD1D, RD2D, ImmExtD;
    logic [31:0] BranchAD, BranchBD, PCTargetD;
    logic [4:0]  RdD;
    logic        EqualD;

    logic [31:0] RD1E, RD2E, PCE, PCPlus4E, ImmExtE;
    logic [31:0] SrcAEfwd, SrcBEfwd, SrcAE, SrcBE;
    logic [31:0] ALUResultE, WriteDataE, PCPlus4M;

    logic [31:0] ALUResultW, ReadDataW, PCPlus4W, ResultW;

    // === Fetch ===
    mux2    #(32) pcmux   (PCPlus4F, PCTargetD, PCSrcD, PCNextF);
    flopenr #(32) pcreg   (clk, reset, ~StallF, PCNextF, PCF);
    adder         pcadd4  (PCF, 32'h4, PCPlus4F);

    // === IF/ID register ===
    flopenrc #(96) regD(clk, reset, FlushD, ~StallD,
                        {InstrF,  PCF,  PCPlus4F},
                        {InstrD,  PCD,  PCPlus4D});

    // === Decode ===
    assign opD      = InstrD[6:0];
    assign funct3D  = InstrD[14:12];
    assign funct7b5D= InstrD[30];
    assign Rs1D     = InstrD[19:15];
    assign Rs2D     = InstrD[24:20];
    assign RdD      = InstrD[11:7];

    regfile rf(clk, RegWriteW, Rs1D, Rs2D, RdW, ResultW, RD1D, RD2D);
    extend  ex(InstrD[31:7], ImmSrcD, ImmExtD);

    mux2 #(32) fwdamuxD(RD1D, ALUResultM, ForwardAD, BranchAD);
    mux2 #(32) fwdbmuxD(RD2D, ALUResultM, ForwardBD, BranchBD);

    assign EqualD   = (BranchAD == BranchBD);
    assign PCSrcD   = (BranchD & EqualD) | JumpD;
    adder  branchadd(PCD, ImmExtD, PCTargetD);

    // === ID/EX register ===
    floprc #(175) regE(clk, reset, FlushE,
                       {RD1D,  RD2D,  PCD,  Rs1D,  Rs2D,  RdD,  ImmExtD,  PCPlus4D},
                       {RD1E,  RD2E,  PCE,  Rs1E,  Rs2E,  RdE,  ImmExtE,  PCPlus4E});

    // === Execute ===
    mux3 #(32) fwdamuxE (RD1E, ResultW, ALUResultM, ForwardAE, SrcAEfwd);
    mux3 #(32) fwdbmuxE (RD2E, ResultW, ALUResultM, ForwardBE, SrcBEfwd);

    assign WriteDataE = SrcBEfwd;

    mux2 #(32) srcamux  (SrcAEfwd, 32'b0, ALUSrcAE, SrcAE);
    mux2 #(32) srcbmux  (SrcBEfwd, ImmExtE, ALUSrcBE, SrcBE);

    logic UnusedZero;
    alu alu_u(SrcAE, SrcBE, ALUControlE, ALUResultE, UnusedZero);

    // === EX/MEM register ===
    flopr #(101) regM(clk, reset,
                      {ALUResultE, WriteDataE, RdE,  PCPlus4E},
                      {ALUResultM, WriteDataM, RdM,  PCPlus4M});

    // === MEM/WB register ===
    flopr #(101) regW(clk, reset,
                      {ALUResultM, ReadDataM, RdM,  PCPlus4M},
                      {ALUResultW, ReadDataW, RdW,  PCPlus4W});

    // === Writeback ===
    mux3 #(32) resultmux(ALUResultW, ReadDataW, PCPlus4W, ResultSrcW, ResultW);

endmodule
