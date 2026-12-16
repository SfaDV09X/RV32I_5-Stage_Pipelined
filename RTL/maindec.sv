module maindec(input  logic [6:0] op,
               output logic [2:0] ImmSrc,
               output logic [1:0] ResultSrc, ALUOp,
               output logic       MemWrite, Branch,
                                  ALUSrcB, RegWrite, Jump, JumpR,
               output logic [1:0] ALUSrcA);

    logic [14:0] controls;

    assign {RegWrite, ImmSrc, ALUSrcA, ALUSrcB,
            MemWrite, ResultSrc, Branch, ALUOp, Jump, JumpR} = controls;

    always_comb
        case(op)
            7'b0000011: controls = 15'b1_000_00_1_0_01_0_00_0_0; // lw
            7'b0100011: controls = 15'b0_001_00_1_1_00_0_00_0_0; // sw
            7'b0110011: controls = 15'b1_000_00_0_0_00_0_10_0_0; // R-type  (ALUOp=10)
            7'b1100011: controls = 15'b0_010_00_0_0_00_1_01_0_0; // beq, bne, blt, bge, bltu, bgeu (funct3 selects, branchcmp)
            7'b0010011: controls = 15'b1_000_00_1_0_00_0_11_0_0; // I-type ALU (ALUOp=11)
            7'b1101111: controls = 15'b1_011_00_0_0_10_0_00_1_0; // jal
            7'b0110111: controls = 15'b1_100_10_1_0_00_0_00_0_0; // lui   (0 + imm)
            7'b0010111: controls = 15'b1_100_01_1_0_00_0_00_0_0; // auipc (PC + imm)
            7'b1100111: controls = 15'b1_000_00_1_0_10_0_00_0_1; // jalr  (rd = PC+4, PC = (rs1+imm)&~1, resolved in ID)
            7'b0001111: controls = 15'b0_000_00_0_0_00_0_00_0_0; // fence (architectural NOP: no regfile/memory write, no jump)
            7'b1110011: controls = 15'b1_000_00_0_0_00_0_00_0_0; // system: CSR ops write rd (the CSR value replaces the ALU result in EX)
            default:    controls = 15'b0_000_00_0_0_00_0_00_0_0;
        endcase

endmodule
