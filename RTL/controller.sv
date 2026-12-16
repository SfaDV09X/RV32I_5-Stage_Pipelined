module controller(input  logic        clk, reset, FlushE, FlushM,
                  input  logic [31:0] InstrD,
                  output logic [2:0]  ImmSrcD,
                  output logic [3:0]  ALUControlE,
                  output logic        BranchD, JumpD, JumpRD,
                  output logic [1:0]  ALUSrcAE,
                  output logic        ALUSrcBE,
                  output logic [1:0]  ResultSrcM, ResultSrcW,
                  output logic        ResultSrcEb0, MemtoRegM,
                  output logic        MemWriteE, MemWriteM, RegWriteE, RegWriteM, RegWriteW,
                  output logic [2:0]  MemOpE, MemOpM,
                  output logic        IllegalD, EcallD, EbreakD, MretD, CsrD);

    logic [6:0]  opD;
    logic [2:0]  funct3D;
    logic [3:0]  ALUControlD;
    logic [1:0]  ALUOpD, ResultSrcD, ResultSrcE;
    logic        RegWriteDec, RegWriteD;
    logic        MemWriteD;
    logic [1:0]  ALUSrcAD;
    logic        ALUSrcBD;

    assign opD     = InstrD[6:0];
    assign funct3D = InstrD[14:12];

    maindec md(opD, ImmSrcD, ResultSrcD, ALUOpD,
               MemWriteD, BranchD, ALUSrcBD, RegWriteDec, JumpD, JumpRD, ALUSrcAD);

    aludec  ad(InstrD[30], ALUOpD, funct3D, ALUControlD);

    instrchk ic(InstrD, IllegalD, EcallD, EbreakD, MretD, CsrD);

    // SYSTEM-opcode instructions write rd only when they are CSR accesses
    assign RegWriteD = RegWriteDec & ((opD != 7'b1110011) | CsrD);

    floprc #(14) regE(clk, reset, FlushE,
                     {RegWriteD, ResultSrcD, MemWriteD, ALUControlD, ALUSrcAD, ALUSrcBD, funct3D},
                     {RegWriteE, ResultSrcE, MemWriteE, ALUControlE, ALUSrcAE, ALUSrcBE, MemOpE});

    // FlushM turns an instruction that traps in EX into a bubble: no store, no register write
    floprc #(7) regM(clk, reset, FlushM,
                     {RegWriteE, ResultSrcE, MemWriteE, MemOpE},
                     {RegWriteM, ResultSrcM, MemWriteM, MemOpM});

    flopr  #(3) regW(clk, reset,
                     {RegWriteM, ResultSrcM},
                     {RegWriteW, ResultSrcW});

    assign ResultSrcEb0 = ResultSrcE[0];
    assign MemtoRegM    = ResultSrcM[0];

endmodule
