module datapath(input  logic        clk, reset,
                input  logic        StallF, StallD, FlushD, FlushE,
                input  logic [1:0]  ForwardAE, ForwardBE,
                input  logic        ForwardAD, ForwardBD,
                input  logic [31:0] InstrF, ReadDataM,
                input  logic        FetchFaultF,          // PCF is outside RAM (instruction access fault)
                input  logic [2:0]  ImmSrcD,
                input  logic [3:0]  ALUControlE,
                input  logic [1:0]  ALUSrcAE,
                input  logic        ALUSrcBE,
                input  logic        BranchD, JumpD, JumpRD,
                input  logic        RegWriteW,
                input  logic [1:0]  ResultSrcM, ResultSrcW,
                input  logic        TrapE, MretE, CsrE,  // EX-stage trap / MRET redirect, CSR result select
                input  logic [31:0] Mtvec, Mepc, CsrRDataE,
                output logic [31:0] PCF, WriteDataM, ALUResultM,
                output logic [31:0] InstrD, PCD, PCNextD,  // PCNextD: target of a taken branch/jump in ID
                output logic        ValidD, ValidE, FetchFaultD,
                output logic [31:0] InstrE, PCE, ALUResultE, SrcAEfwd, ImmExtE,
                output logic [4:0]  Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW,
                output logic [1:0]  PCSrcD);

    logic [31:0] PCNextF, PCPlus4F;
    logic [31:0] PCPlus4D;
    logic [31:0] RD1D, RD2D, ImmExtD;
    logic [31:0] BranchAD, BranchBD, PCTargetD, JalrSumD, PCJalrD;
    logic [4:0]  RdD;
    logic        BranchTakenD;

    logic [31:0] RD1E, RD2E, PCPlus4E;
    logic [31:0] SrcBEfwd, SrcAE, SrcBE;
    logic [31:0] ALUOutE, WriteDataE, PCPlus4M, ForwardDataM;

    logic [31:0] ALUResultW, ReadDataW, PCPlus4W, ResultW;

    // === Fetch ===
    // priority: trap entry, MRET (both from EX), then the ID-stage branch/jump redirect
    mux3    #(32) pcmux   (PCPlus4F, PCTargetD, PCJalrD, PCSrcD, PCNextD);
    assign PCNextF = TrapE ? Mtvec : (MretE ? Mepc : PCNextD);
    flopenr #(32, 32'h80000000) pcreg (clk, reset, ~StallF, PCNextF, PCF);
    adder         pcadd4  (PCF, 32'h4, PCPlus4F);

    // === IF/ID register (ValidD = 0 marks a bubble) ===
    // A fetch outside RAM carries a fault flag and a NOP instead of the (meaningless) fetched word,
    // so it cannot redirect, stall or write anything before it reaches the EX commit point.
    logic [31:0] InstrFsafe;
    assign InstrFsafe = FetchFaultF ? 32'h00000013 : InstrF;
    flopenrc #(98) regD(clk, reset, FlushD, ~StallD,
                        {1'b1,   FetchFaultF, InstrFsafe, PCF,  PCPlus4F},
                        {ValidD, FetchFaultD, InstrD,     PCD,  PCPlus4D});

    // === Decode ===
    assign Rs1D     = InstrD[19:15];
    assign Rs2D     = InstrD[24:20];
    assign RdD      = InstrD[11:7];

    regfile rf(clk, RegWriteW, Rs1D, Rs2D, RdW, ResultW, RD1D, RD2D);
    extend  ex(InstrD[31:7], ImmSrcD, ImmExtD);

    // a jump's MEM-stage result is its link address, not the ALU output
    assign ForwardDataM = (ResultSrcM == 2'b10) ? PCPlus4M : ALUResultM;

    mux2 #(32) fwdamuxD(RD1D, ForwardDataM, ForwardAD, BranchAD);
    mux2 #(32) fwdbmuxD(RD2D, ForwardDataM, ForwardBD, BranchBD);

    branchcmp bcmp(BranchAD, BranchBD, InstrD[14:12], BranchTakenD);
    assign PCSrcD   = JumpRD ? 2'b10 : ((BranchD & BranchTakenD) | JumpD) ? 2'b01 : 2'b00;
    adder  branchadd(PCD, ImmExtD, PCTargetD);
    adder  jalradd  (BranchAD, ImmExtD, JalrSumD);
    assign PCJalrD  = {JalrSumD[31:1], 1'b0};

    // === ID/EX register ===
    floprc #(208) regE(clk, reset, FlushE,
                       {ValidD, InstrD, RD1D,  RD2D,  PCD,  Rs1D,  Rs2D,  RdD,  ImmExtD,  PCPlus4D},
                       {ValidE, InstrE, RD1E,  RD2E,  PCE,  Rs1E,  Rs2E,  RdE,  ImmExtE,  PCPlus4E});

    // === Execute ===
    mux3 #(32) fwdamuxE (RD1E, ResultW, ForwardDataM, ForwardAE, SrcAEfwd);
    mux3 #(32) fwdbmuxE (RD2E, ResultW, ForwardDataM, ForwardBE, SrcBEfwd);

    assign WriteDataE = SrcBEfwd;

    mux3 #(32) srcamux  (SrcAEfwd, PCE, 32'b0, ALUSrcAE, SrcAE);
    mux2 #(32) srcbmux  (SrcBEfwd, ImmExtE, ALUSrcBE, SrcBE);

    logic UnusedZero;
    alu alu_u(SrcAE, SrcBE, ALUControlE, ALUResultE, UnusedZero);

    // a CSR instruction's result (the old CSR value) travels down the pipe like an ALU result,
    // so the existing MEM/WB forwarding paths deliver it to dependent instructions
    assign ALUOutE = CsrE ? CsrRDataE : ALUResultE;

    // === EX/MEM register ===
    flopr #(101) regM(clk, reset,
                      {ALUOutE,    WriteDataE, RdE,  PCPlus4E},
                      {ALUResultM, WriteDataM, RdM,  PCPlus4M});

    // === MEM/WB register ===
    flopr #(101) regW(clk, reset,
                      {ALUResultM, ReadDataM, RdM,  PCPlus4M},
                      {ALUResultW, ReadDataW, RdW,  PCPlus4W});

    // === Writeback ===
    mux3 #(32) resultmux(ALUResultW, ReadDataW, PCPlus4W, ResultSrcW, ResultW);

endmodule
