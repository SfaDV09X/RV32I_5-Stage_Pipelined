module hazard(input  logic [4:0] Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW,
              input  logic       BranchD, PCSrcD,
              input  logic       ResultSrcEb0, MemtoRegM,
              input  logic       RegWriteM, RegWriteW,
              output logic [1:0] ForwardAE, ForwardBE,
              output logic       ForwardAD, ForwardBD,
              output logic       StallF, StallD, FlushD, FlushE);

    logic lwStall, branchStall;

    always_comb begin
        ForwardAE = 2'b00;
        ForwardBE = 2'b00;
        if (Rs1E != 5'b0) begin
            if      ((Rs1E == RdM) & RegWriteM) ForwardAE = 2'b10;
            else if ((Rs1E == RdW) & RegWriteW) ForwardAE = 2'b01;
        end
        if (Rs2E != 5'b0) begin
            if      ((Rs2E == RdM) & RegWriteM) ForwardBE = 2'b10;
            else if ((Rs2E == RdW) & RegWriteW) ForwardBE = 2'b01;
        end
    end

    assign ForwardAD = BranchD & RegWriteM & ~MemtoRegM
                       & (RdM != 5'b0) & (RdM == Rs1D);
    assign ForwardBD = BranchD & RegWriteM & ~MemtoRegM
                       & (RdM != 5'b0) & (RdM == Rs2D);

    assign lwStall     = ResultSrcEb0 & ((RdE == Rs1D) | (RdE == Rs2D));
    assign branchStall = BranchD & (RdE != 5'b0)
                         & ((RdE == Rs1D) | (RdE == Rs2D));

    assign StallF = lwStall | branchStall;
    assign StallD = lwStall | branchStall;
    assign FlushE = lwStall | branchStall;
    assign FlushD = PCSrcD;

endmodule
