// Machine timer block, CLINT-compatible layout at 0x02000000 (word accesses only):
//   +0x0000 msip      bit 0 read/write (no software-interrupt source is wired to the core)
//   +0x4000 mtimecmp  low word,  +0x4004 high word
//   +0xBFF8 mtime     low word,  +0xBFFC high word
// mtime counts one tick per clock cycle. MTIP = (mtime >= mtimecmp), unsigned 64-bit.
// mtimecmp resets to 0 (as in the Sail model), so MTIP is pending until software raises it;
// the core takes the interrupt only when mstatus.MIE and mie.MTIE are both set.
module clint (
    input  logic        clk,
    input  logic        reset,
    input  logic [15:0] off,     // address offset within the block
    input  logic        we,      // word store (legality checked by the core)
    input  logic [31:0] wd,
    output logic [31:0] rd,
    output logic        mtip
);
    logic [63:0] mtime, mtimecmp;
    logic        msip;

    always_comb
        case (off)
            16'h0000: rd = {31'b0, msip};
            16'h4000: rd = mtimecmp[31:0];
            16'h4004: rd = mtimecmp[63:32];
            16'hBFF8: rd = mtime[31:0];
            16'hBFFC: rd = mtime[63:32];
            default:  rd = 32'b0;
        endcase

    always_ff @(posedge clk, posedge reset)
        if (reset) begin
            mtime    <= 64'b0;
            mtimecmp <= 64'b0;
            msip     <= 1'b0;
        end
        else begin
            if      (we & (off == 16'hBFF8)) mtime[31:0]  <= wd;
            else if (we & (off == 16'hBFFC)) mtime[63:32] <= wd;
            else                             mtime        <= mtime + 64'd1;
            if (we & (off == 16'h4000)) mtimecmp[31:0]  <= wd;
            if (we & (off == 16'h4004)) mtimecmp[63:32] <= wd;
            if (we & (off == 16'h0000)) msip            <= wd[0];
        end

    assign mtip = (mtime >= mtimecmp);
endmodule
