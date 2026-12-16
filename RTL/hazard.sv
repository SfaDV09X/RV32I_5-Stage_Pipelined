module hazard(input  logic [6:0] opD,
              input  logic [2:0] funct3D,
              input  logic [4:0] Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW,
              input  logic       BranchD, JumpRD,
              input  logic [1:0] PCSrcD,
              input  logic       ResultSrcEb0, MemtoRegM,
              input  logic       RegWriteE, RegWriteM, RegWriteW,
              input  logic       RedirectE,              // trap entry or MRET in EX
              output logic [1:0] ForwardAE, ForwardBE,
              output logic       ForwardAD, ForwardBD,
              output logic       StallF, StallD, FlushD, FlushE);

    logic useRs1D, useRs2D, idRs1, idRs2, lwStall, branchStall;

    // register operands actually read by the instruction in ID
    // (LUI, AUIPC, JAL, FENCE read none; CSRRWI/CSRRSI/CSRRCI hold an immediate in the rs1 field)
    assign useRs1D = ~((opD == 7'b0110111) | (opD == 7'b0010111) | (opD == 7'b1101111) | (opD == 7'b0001111) |
                       ((opD == 7'b1110011) & funct3D[2]));
    assign useRs2D = (opD == 7'b0110011) | (opD == 7'b0100011) | (opD == 7'b1100011);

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

    // register operands the ID stage needs for resolution: rs1 for branches and JALR, rs2 for branches
    assign idRs1 = BranchD | JumpRD;
    assign idRs2 = BranchD;

    // ID-stage compare operands: forward from MEM unless MEM holds a load (data not ready yet)
    assign ForwardAD = idRs1 & RegWriteM & ~MemtoRegM
                       & (RdM != 5'b0) & (RdM == Rs1D);
    assign ForwardBD = idRs2 & RegWriteM & ~MemtoRegM
                       & (RdM != 5'b0) & (RdM == Rs2D);

    // load in EX feeding any instruction in ID
    assign lwStall = ResultSrcEb0 & RegWriteE & (RdE != 5'b0)
                     & ((useRs1D & (RdE == Rs1D)) | (useRs2D & (RdE == Rs2D)));

    // branch operands are needed in ID itself:
    //   producer in EX            -> 1 stall, then forward from MEM
    //   load in EX                -> that stall, then the load-in-MEM stall below (2 in total)
    //   load in MEM               -> 1 stall, then the regfile supplies the value from WB
    assign branchStall = (RegWriteE & (RdE != 5'b0) & ((idRs1 & (RdE == Rs1D)) | (idRs2 & (RdE == Rs2D))))
                       | (MemtoRegM & RegWriteM & (RdM != 5'b0) & ((idRs1 & (RdM == Rs1D)) | (idRs2 & (RdM == Rs2D))));

    // A trap or MRET in EX redirects fetch and squashes everything younger (IF/ID and ID/EX);
    // it overrides any stall, since the stalled instructions are discarded.
    assign StallF = (lwStall | branchStall) & ~RedirectE;
    assign StallD = (lwStall | branchStall) & ~RedirectE;
    assign FlushE = lwStall | branchStall | RedirectE;

    // a stalled branch/jump has not resolved yet: its redirect (and the flush it would cause) must not
    // fire, otherwise the flush destroys the stalled instruction itself
    assign FlushD = ((PCSrcD != 2'b00) & ~StallD) | RedirectE;

endmodule
