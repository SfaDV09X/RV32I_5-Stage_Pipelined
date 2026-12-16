module aludec(input  logic       funct7b5,
              input  logic [1:0] ALUOp,
              input  logic [2:0] funct3,
              output logic [3:0] ALUControl);

    logic RtypeSub;
    assign RtypeSub = funct7b5 & (ALUOp == 2'b10);

    always_comb
        case(ALUOp)
            2'b00: ALUControl = 4'b0000;
            2'b01: ALUControl = 4'b0001;
            default: case(funct3)
                3'b000: ALUControl = RtypeSub ? 4'b0001 : 4'b0000;
                3'b001: ALUControl = 4'b0111;
                3'b010: ALUControl = 4'b0101;
                3'b011: ALUControl = 4'b0110;
                3'b100: ALUControl = 4'b0100;
                3'b101: ALUControl = funct7b5 ? 4'b1001 : 4'b1000;
                3'b110: ALUControl = 4'b0011;
                3'b111: ALUControl = 4'b0010;
                default: ALUControl = 4'b0000;
            endcase
        endcase

endmodule
