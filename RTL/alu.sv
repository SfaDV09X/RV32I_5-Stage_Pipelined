module alu(input  logic [31:0] a, b,
           input  logic [3:0]  alucontrol,
           output logic [31:0] result,
           output logic        zero);

    logic signed [31:0] sa;
    assign sa = a;

    always_comb
        case(alucontrol)
            4'b0000: result = a + b;
            4'b0001: result = a - b;
            4'b0010: result = a & b;
            4'b0011: result = a | b;
            4'b0100: result = a ^ b;
            4'b0101: result = {31'b0, ($signed(a) < $signed(b))};
            4'b0110: result = {31'b0, (a < b)};
            4'b0111: result = a << b[4:0];
            4'b1000: result = a >> b[4:0];
            4'b1001: result = sa >>> b[4:0];
            default: result = 32'b0;
        endcase

    assign zero = (result == 32'b0);

endmodule
