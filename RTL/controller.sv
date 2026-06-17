module controller(input  logic        clk, reset, FlushE,
                  input  logic [6:0]  opD,
                  input  logic [2:0]  funct3D,
                  input  logic        funct7b5D,
                  output logic [2:0]  ImmSrcD, ALUControlE,
                  output logic        BranchD, JumpD,
                  output logic        ALUSrcAE, ALUSrcBE,
                  output logic [1:0]  ResultSrcW,
                  output logic        ResultSrcEb0, MemtoRegM,
                  output logic        MemWriteM, RegWriteM, RegWriteW);

    logic [2:0]  ALUControlD;
    logic [1:0]  ALUOpD, ResultSrcD, ResultSrcE, ResultSrcM;
    logic        RegWriteD, RegWriteE;
    logic        MemWriteD, MemWriteE;
    logic        ALUSrcAD, ALUSrcBD;

    maindec md(opD, ImmSrcD, ResultSrcD, ALUOpD,
               MemWriteD, BranchD, ALUSrcAD, ALUSrcBD, RegWriteD, JumpD);

    aludec  ad(funct7b5D, ALUOpD, funct3D, ALUControlD);

    floprc #(9) regE(clk, reset, FlushE,
                     {RegWriteD, ResultSrcD, MemWriteD, ALUControlD, ALUSrcAD, ALUSrcBD},
                     {RegWriteE, ResultSrcE, MemWriteE, ALUControlE, ALUSrcAE, ALUSrcBE});

    flopr  #(4) regM(clk, reset,
                     {RegWriteE, ResultSrcE, MemWriteE},
                     {RegWriteM, ResultSrcM, MemWriteM});

    flopr  #(3) regW(clk, reset,
                     {RegWriteM, ResultSrcM},
                     {RegWriteW, ResultSrcW});

    assign ResultSrcEb0 = ResultSrcE[0];
    assign MemtoRegM    = ResultSrcM[0];

endmodule
