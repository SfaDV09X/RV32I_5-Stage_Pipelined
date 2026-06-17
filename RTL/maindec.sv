module maindec(input  logic [6:0] op,
               output logic [2:0] ImmSrc,
               output logic [1:0] ResultSrc, ALUOp,
               output logic       MemWrite, Branch,
                                  ALUSrcA, ALUSrcB,
                                  RegWrite, Jump);

    logic [12:0] controls;

    assign {RegWrite, ImmSrc, ALUSrcA, ALUSrcB,
            MemWrite, ResultSrc, Branch, ALUOp, Jump} = controls;

    always_comb
        case(op)
            7'b0000011: controls = 13'b1_000_0_1_0_01_0_00_0; // lw
            7'b0100011: controls = 13'b0_001_0_1_1_00_0_00_0; // sw
            7'b0110011: controls = 13'b1_000_0_0_0_00_0_10_0; // R-type  (ALUOp=10)
            7'b1100011: controls = 13'b0_010_0_0_0_00_1_01_0; // beq
            7'b0010011: controls = 13'b1_000_0_1_0_00_0_11_0; // I-type ALU (ALUOp=11)
            7'b1101111: controls = 13'b1_011_0_0_0_10_0_00_1; // jal
            7'b0110111: controls = 13'b1_100_1_1_0_00_0_00_0; // lui
            default:    controls = 13'b0_000_0_0_0_00_0_00_0;
        endcase

endmodule
