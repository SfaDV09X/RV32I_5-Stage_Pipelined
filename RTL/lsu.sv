module lsu (
    input  logic        MemWrite,
    input  logic [2:0]  MemOp,
    input  logic [31:0] Addr,
    input  logic [31:0] WD,
    input  logic [31:0] RamRD,
    output logic [3:0]  be,
    output logic [31:0] RamWD,
    output logic [31:0] ReadData
);

    logic [7:0]  rbyte;
    logic [15:0] rhalf;

    always_comb begin
        case (Addr[1:0])
            2'b00:   rbyte = RamRD[7:0];
            2'b01:   rbyte = RamRD[15:8];
            2'b10:   rbyte = RamRD[23:16];
            default: rbyte = RamRD[31:24];
        endcase
    end
    assign rhalf = Addr[1] ? RamRD[31:16] : RamRD[15:0];

    always_comb begin
        be    = 4'b0000;
        RamWD = WD;
        if (MemWrite) begin
            case (MemOp)
                3'b000: begin
                    be    = 4'b0001 << Addr[1:0];
                    RamWD = {4{WD[7:0]}};
                end
                3'b001: begin
                    be    = Addr[1] ? 4'b1100 : 4'b0011;
                    RamWD = {2{WD[15:0]}};
                end
                3'b010: begin
                    be    = 4'b1111;
                    RamWD = WD;
                end
                default: begin
                    be    = 4'b0000;
                    RamWD = WD;
                end
            endcase
        end
    end

    always_comb begin
        case (MemOp)
            3'b000:  ReadData = {{24{rbyte[7]}}, rbyte};
            3'b001:  ReadData = {{16{rhalf[15]}}, rhalf};
            3'b100:  ReadData = {24'b0, rbyte};
            3'b101:  ReadData = {16'b0, rhalf};
            default: ReadData = RamRD;
        endcase
    end

endmodule
