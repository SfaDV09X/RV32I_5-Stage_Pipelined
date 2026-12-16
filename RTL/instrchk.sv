// Legality check and SYSTEM-opcode decode for RV32I + Zicsr + M-mode (Sm).
// Any encoding not listed here is reported as illegal (mcause 2).
module instrchk (
    input  logic [31:0] instr,
    output logic        illegal,
    output logic        ecall,
    output logic        ebreak,
    output logic        mret,
    output logic        csr
);

    logic [6:0] op, f7;
    logic [2:0] f3;

    assign op = instr[6:0];
    assign f3 = instr[14:12];
    assign f7 = instr[31:25];

    always_comb begin
        illegal = 1'b0;
        ecall   = 1'b0;
        ebreak  = 1'b0;
        mret    = 1'b0;
        csr     = 1'b0;
        case (op)
            7'b0110111,                                                   // lui
            7'b0010111,                                                   // auipc
            7'b1101111: illegal = 1'b0;                                   // jal
            7'b1100111: illegal = (f3 != 3'b000);                         // jalr
            7'b1100011: illegal = (f3 == 3'b010) | (f3 == 3'b011);        // branches
            7'b0000011: illegal = (f3 == 3'b011) | (f3 == 3'b110) | (f3 == 3'b111); // loads
            7'b0100011: illegal = f3[2] | (f3 == 3'b011);                 // stores
            7'b0010011: begin                                             // op-imm
                if (f3 == 3'b001)      illegal = (f7 != 7'b0000000);      // slli: shamt[5] must be 0 on RV32
                else if (f3 == 3'b101) illegal = (f7 != 7'b0000000) & (f7 != 7'b0100000); // srli/srai
            end
            7'b0110011: illegal = ~((f7 == 7'b0000000) |
                                    ((f7 == 7'b0100000) & ((f3 == 3'b000) | (f3 == 3'b101)))); // op
            7'b0001111: illegal = (f3 != 3'b000);                         // fence only (no Zifencei)
            7'b1110011: begin                                             // system
                if (f3 == 3'b000) begin
                    case (instr)
                        32'h00000073: ecall   = 1'b1;
                        32'h00100073: ebreak  = 1'b1;
                        32'h30200073: mret    = 1'b1;
                        32'h10500073: illegal = 1'b0;                     // wfi: executes as a nop
                        default:      illegal = 1'b1;
                    endcase
                end
                else if (f3 == 3'b100) illegal = 1'b1;
                else                   csr     = 1'b1;
            end
            default:    illegal = 1'b1;
        endcase
    end

endmodule
