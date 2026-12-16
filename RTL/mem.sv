// Unified main memory (RAM): one array shared by instruction fetch and data accesses,
// so stores are visible to later fetches. 2 MiB at 0x80000000 (ADDR_BITS = 21).
//   fetch port: combinational read
//   data port : combinational read, byte-enable write on the rising clock edge
// The address map (which addresses reach this RAM) is decoded in the core and in top.sv.
module mem #(parameter ADDR_BITS = 21, parameter DEFAULT_PROG = "rvtest.hex") (
    input  logic        clk,
    input  logic [31:0] ia,      // instruction fetch address
    output logic [31:0] ird,
    input  logic [31:0] da,      // data address
    input  logic [3:0]  be,      // byte write enables
    input  logic [31:0] wd,
    output logic [31:0] drd
);
    logic [31:0] RAM [0:(1 << (ADDR_BITS - 2)) - 1];
    string       prog;

    initial begin
        for (int k = 0; k < (1 << (ADDR_BITS - 2)); k = k + 1) RAM[k] = 32'b0;
        if (!$value$plusargs("prog=%s", prog)) prog = DEFAULT_PROG;   // +prog=<hex file> overrides
        $readmemh(prog, RAM);
    end

    assign ird = RAM[ia[ADDR_BITS-1:2]];
    assign drd = RAM[da[ADDR_BITS-1:2]];

    always_ff @(posedge clk) begin
        if (be[0]) RAM[da[ADDR_BITS-1:2]][7:0]   <= wd[7:0];
        if (be[1]) RAM[da[ADDR_BITS-1:2]][15:8]  <= wd[15:8];
        if (be[2]) RAM[da[ADDR_BITS-1:2]][23:16] <= wd[23:16];
        if (be[3]) RAM[da[ADDR_BITS-1:2]][31:24] <= wd[31:24];
    end
endmodule
