module riscv(input  logic        clk, reset,
             output logic [31:0] PCF,
             input  logic [31:0] InstrF,
             output logic        MemWriteM,
             output logic [2:0]  MemOpM,
             output logic [31:0] ALUResultM, WriteDataM,
             input  logic [31:0] ReadDataM,
             input  logic        MTIP);          // machine timer interrupt pending (CLINT)

    logic [2:0]  ImmSrcD, MemOpE;
    logic [3:0]  ALUControlE;
    logic [4:0]  Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW;
    logic [1:0]  ResultSrcM, ResultSrcW, ForwardAE, ForwardBE;
    logic        BranchD, JumpD, JumpRD;
    logic [1:0]  ALUSrcAE;
    logic        ALUSrcBE;
    logic        ResultSrcEb0, MemtoRegM;
    logic        MemWriteE, RegWriteE, RegWriteM, RegWriteW;
    logic        ForwardAD, ForwardBD;
    logic        StallF, StallD, FlushD, FlushE, FlushM;
    logic [1:0]  PCSrcD;

    logic [31:0] InstrD, PCD, PCNextD, InstrE, PCE, ALUResultE, SrcAEfwd, ImmExtE;
    logic        ValidD, ValidE, FetchFaultF, FetchFaultD;

    // --- exceptions detected in ID: illegal, ECALL, EBREAK, misaligned branch/jump target ---
    logic        IllegalD, EcallD, EbreakD, MretD, CsrD, FetchMisD, ExcD;
    logic [3:0]  CauseD;
    logic [31:0] TvalD;
    // --- EX stage: the commit point for traps, CSR accesses and MRET ---
    logic        ExcE, MretDE, CsrDE, CsrIllegalE, LoadMisE, StoreMisE, MisE;
    logic        LoadFaultE, StoreFaultE, IrqE, IntE, TrapE, MretE, RetireE, RedirectE;
    logic        PCFInRam, DataOkE, UnusedC, UnusedI, UnusedO, UnusedR;
    logic [3:0]  CauseDE, CauseE;
    logic [31:0] TvalDE, TvalE, CsrRDataE, Mtvec, Mepc;

    controller c(clk, reset, FlushE, FlushM,
                 InstrD,
                 ImmSrcD, ALUControlE,
                 BranchD, JumpD, JumpRD,
                 ALUSrcAE, ALUSrcBE,
                 ResultSrcM, ResultSrcW, ResultSrcEb0, MemtoRegM,
                 MemWriteE, MemWriteM, RegWriteE, RegWriteM, RegWriteW,
                 MemOpE, MemOpM,
                 IllegalD, EcallD, EbreakD, MretD, CsrD);

    datapath dp(clk, reset,
                StallF, StallD, FlushD, FlushE,
                ForwardAE, ForwardBE, ForwardAD, ForwardBD,
                InstrF, ReadDataM, FetchFaultF,
                ImmSrcD, ALUControlE,
                ALUSrcAE, ALUSrcBE,
                BranchD, JumpD, JumpRD,
                RegWriteW, ResultSrcM, ResultSrcW,
                TrapE, MretE, CsrDE,
                Mtvec, Mepc, CsrRDataE,
                PCF, WriteDataM, ALUResultM,
                InstrD, PCD, PCNextD,
                ValidD, ValidE, FetchFaultD,
                InstrE, PCE, ALUResultE, SrcAEfwd, ImmExtE,
                Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW,
                PCSrcD);

    hazard hu(InstrD[6:0], InstrD[14:12], Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW,
              BranchD, JumpRD, PCSrcD,
              ResultSrcEb0, MemtoRegM,
              RegWriteE, RegWriteM, RegWriteW,
              RedirectE,
              ForwardAE, ForwardBE, ForwardAD, ForwardBD,
              StallF, StallD, FlushD, FlushE);

    // ---------------- IF: instruction access fault (fetch outside RAM, see pma.sv) ----------------
    pma pmaf(PCF, 2'b10, PCFInRam, UnusedC, UnusedI, UnusedO);
    assign FetchFaultF = ~PCFInRam;

    // ---------------- ID: exception detection ----------------
    // a taken branch/jump whose target is not 4-byte aligned raises the exception on the branch/jump
    assign FetchMisD = ~IllegalD & (PCSrcD != 2'b00) & PCNextD[1];
    assign ExcD      = ValidD & (FetchFaultD | IllegalD | FetchMisD | EcallD | EbreakD);

    always_comb begin
        TvalD = 32'b0;
        if (FetchFaultD)    begin CauseD = 4'd1;  TvalD = PCD; end      // instruction access fault
        else if (IllegalD)  CauseD = 4'd2;
        else if (FetchMisD) begin CauseD = 4'd0;  TvalD = PCNextD; end
        else if (EcallD)    CauseD = 4'd11;
        else                begin CauseD = 4'd3;  TvalD = PCD; end   // EBREAK
    end

    floprc #(39) regXE(clk, reset, FlushE,
                       {ExcD, CauseD,  TvalD,  ValidD & MretD, ValidD & CsrD},
                       {ExcE, CauseDE, TvalDE, MretDE,         CsrDE});

    // ---------------- EX: commit point ----------------
    assign MisE      = (MemOpE[1:0] == 2'b01) ? ALUResultE[0] :
                       (MemOpE[1:0] == 2'b10) ? (ALUResultE[1:0] != 2'b00) : 1'b0;
    assign LoadMisE  = ValidE & ResultSrcEb0 & MisE;
    assign StoreMisE = ValidE & MemWriteE & MisE;
    // load/store access faults (address map, see pma.sv); misaligned has priority
    logic UnusedC2, UnusedI2;
    pma pmad(ALUResultE, MemOpE[1:0], UnusedR, UnusedC2, UnusedI2, DataOkE);
    assign LoadFaultE  = ValidE & ResultSrcEb0 & ~MisE & ~DataOkE;
    assign StoreFaultE = ValidE & MemWriteE & ~MisE & ~DataOkE;
    // a pending enabled interrupt is taken on the instruction in EX, before it commits
    assign IntE        = ValidE & IrqE;

    always_comb begin
        TrapE  = 1'b1;
        CauseE = CauseDE;
        TvalE  = TvalDE;
        if (IntE)             begin CauseE = 4'd7; TvalE = 32'b0; end
        else if (ExcE)        ;
        else if (CsrIllegalE) begin CauseE = 4'd2; TvalE = 32'b0; end
        else if (LoadMisE)    begin CauseE = 4'd4; TvalE = ALUResultE; end
        else if (StoreMisE)   begin CauseE = 4'd6; TvalE = ALUResultE; end
        else if (LoadFaultE)  begin CauseE = 4'd5; TvalE = ALUResultE; end
        else if (StoreFaultE) begin CauseE = 4'd7; TvalE = ALUResultE; end
        else                  begin CauseE = 4'd0; TvalE = 32'b0; TrapE = 1'b0; end
    end

    assign MretE     = MretDE & ~TrapE;
    assign RetireE   = ValidE & ~TrapE;
    assign RedirectE = TrapE | MretE;
    assign FlushM    = TrapE;                // the trapping instruction leaves EX as a bubble

    csr cs(clk, reset, CsrDE, MemOpE, ImmExtE[11:0], Rs1E, SrcAEfwd,
           TrapE, IntE, CauseE, TvalE, PCE, MretE, RetireE, MTIP,
           CsrRDataE, CsrIllegalE, IrqE, Mtvec, Mepc);

endmodule
