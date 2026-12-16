// Machine-mode CSR file (Zicsr + Sm), M-mode only; one interrupt source: the machine timer (MTIP).
//   mstatus  : MIE, MPIE read/write; MPP read-only 2'b11; other bits read-only 0
//   mie      : MTIE (bit 7) read/write; other bits read-only 0
//   mip      : MTIP (bit 7) read-only, driven by the CLINT timer; other bits read-only 0
//   mstatush : read/write, all bits read-only 0
//   misa     : read-only 0x40000100 (RV32I); writes ignored
//   mtvec    : direct mode only, {BASE, 2'b00}
//   mepc     : bits [1:0] read-only 0
//   mcause   : WLRL; a write of an unsupported code leaves the register unchanged
//   mtval, mscratch : read/write
//   mcycle(h), minstret(h) : 64-bit read/write counters
//   mvendorid, marchid, mimpid, mhartid, mconfigptr : read-only 0
//   mhpmevent3-31, mhpmcounter3-31, mhpmcounter3h-31h : accessible, read-only 0
//     (writes are accepted and ignored: no hardware performance events)
// Any other address, or a write to a read-only address, is an illegal instruction.
module csr (
    input  logic        clk,
    input  logic        reset,
    input  logic        csr_en,     // a CSR instruction is being executed
    input  logic [2:0]  funct3,
    input  logic [11:0] addr,
    input  logic [4:0]  rs1f,       // rs1 field (register number or zimm)
    input  logic [31:0] rs1v,       // rs1 value
    input  logic        trap,       // a trap (exception or interrupt) is taken at this instruction
    input  logic        intr,       // the trap is an interrupt (mcause bit 31)
    input  logic [3:0]  cause,
    input  logic [31:0] tval,
    input  logic [31:0] epc,
    input  logic        mret,       // an MRET completes
    input  logic        retire,     // an instruction completes without an exception
    input  logic        mtip,       // machine timer interrupt pending (from the CLINT)
    output logic [31:0] rdata,
    output logic        illegal,    // CSR access is illegal (address or read-only write)
    output logic        irq,        // interrupt to take: mstatus.MIE & mie.MTIE & mip.MTIP
    output logic [31:0] mtvec,
    output logic [31:0] mepc
);

    localparam logic [11:0] A_MSTATUS = 12'h300, A_MISA = 12'h301, A_MIE = 12'h304, A_MTVEC = 12'h305,
                            A_MSTATUSH = 12'h310, A_MSCRATCH = 12'h340, A_MEPC = 12'h341,
                            A_MCAUSE = 12'h342, A_MTVAL = 12'h343, A_MIP = 12'h344,
                            A_MCYCLE = 12'hB00, A_MINSTRET = 12'hB02, A_MCYCLEH = 12'hB80, A_MINSTRETH = 12'hB82,
                            A_MVENDORID = 12'hF11, A_MARCHID = 12'hF12, A_MIMPID = 12'hF13,
                            A_MHARTID = 12'hF14, A_MCONFIGPTR = 12'hF15;

    logic        mie_b, mpie_b, mtie;
    logic [31:0] mscratch, mcause, mtval;
    logic [63:0] mcycle, minstret;

    logic        exists, wreq, we, hpm;
    logic [31:0] src, wdata;

    // mhpmevent3-31 (0x323-0x33F), mhpmcounter3-31 (0xB03-0xB1F), mhpmcounter3h-31h (0xB83-0xB9F)
    assign hpm = ((addr[11:5] == 7'h19) | (addr[11:5] == 7'h58) | (addr[11:5] == 7'h5C)) & (addr[4:0] >= 5'd3);

    always_comb begin
        exists = 1'b1;
        if (hpm) rdata = 32'b0;
        else case (addr)
            A_MSTATUS:   rdata = {19'b0, 2'b11, 3'b0, mpie_b, 3'b0, mie_b, 3'b0};
            A_MISA:      rdata = 32'h40000100;
            A_MIE:       rdata = {24'b0, mtie, 7'b0};
            A_MIP:       rdata = {24'b0, mtip, 7'b0};
            A_MSTATUSH,
            A_MVENDORID, A_MARCHID, A_MIMPID, A_MHARTID, A_MCONFIGPTR:
                         rdata = 32'b0;
            A_MTVEC:     rdata = mtvec;
            A_MSCRATCH:  rdata = mscratch;
            A_MEPC:      rdata = mepc;
            A_MCAUSE:    rdata = mcause;
            A_MTVAL:     rdata = mtval;
            A_MCYCLE:    rdata = mcycle[31:0];
            A_MCYCLEH:   rdata = mcycle[63:32];
            A_MINSTRET:  rdata = minstret[31:0];
            A_MINSTRETH: rdata = minstret[63:32];
            default: begin
                rdata  = 32'b0;
                exists = 1'b0;
            end
        endcase
    end

    // csrrw/csrrwi always write; csrrs/csrrc(i) write only when rs1/zimm is nonzero
    assign wreq    = csr_en & ((funct3[1:0] == 2'b01) | (rs1f != 5'b0));
    assign illegal = csr_en & (~exists | (wreq & (addr[11:10] == 2'b11)));
    assign we      = wreq & ~trap;

    assign src = funct3[2] ? {27'b0, rs1f} : rs1v;
    always_comb
        case (funct3[1:0])
            2'b01:   wdata = src;
            2'b10:   wdata = rdata | src;
            default: wdata = rdata & ~src;
        endcase

    function automatic logic cause_legal(input logic [31:0] c);
        if (c[31]) cause_legal = (c[30:0] == 31'd1) | (c[30:0] == 31'd3) | (c[30:0] == 31'd5) |
                                 (c[30:0] == 31'd7) | (c[30:0] == 31'd9) | (c[30:0] == 31'd11);
        else       cause_legal = (c[30:0] <= 31'd9) | (c[30:0] == 31'd11) | (c[30:0] == 31'd12) |
                                 (c[30:0] == 31'd13) | (c[30:0] == 31'd15);
    endfunction

    always_ff @(posedge clk, posedge reset) begin
        if (reset) begin
            mie_b    <= 1'b0;
            mpie_b   <= 1'b0;
            mtie     <= 1'b0;
            mtvec    <= 32'b0;
            mscratch <= 32'b0;
            mepc     <= 32'b0;
            mcause   <= 32'b0;
            mtval    <= 32'b0;
            mcycle   <= 64'b0;
            minstret <= 64'b0;
        end
        else begin
            // cycle counter: a write replaces the value for this cycle
            if      (we & (addr == A_MCYCLE))  mcycle[31:0]  <= wdata;
            else if (we & (addr == A_MCYCLEH)) mcycle[63:32] <= wdata;
            else                               mcycle        <= mcycle + 64'd1;
            // retired-instruction counter: the writing instruction itself is not counted
            if      (we & (addr == A_MINSTRET))  minstret[31:0]  <= wdata;
            else if (we & (addr == A_MINSTRETH)) minstret[63:32] <= wdata;
            else if (retire)                     minstret        <= minstret + 64'd1;

            if (trap) begin
                mepc   <= {epc[31:2], 2'b00};
                mcause <= {intr, 27'b0, cause};
                mtval  <= tval;
                mpie_b <= mie_b;
                mie_b  <= 1'b0;
            end
            else if (mret) begin
                mie_b  <= mpie_b;
                mpie_b <= 1'b1;
            end
            else if (we) begin
                case (addr)
                    A_MSTATUS:  begin mie_b <= wdata[3]; mpie_b <= wdata[7]; end
                    A_MIE:      mtie     <= wdata[7];
                    A_MTVEC:    mtvec    <= {wdata[31:2], 2'b00};
                    A_MSCRATCH: mscratch <= wdata;
                    A_MEPC:     mepc     <= {wdata[31:2], 2'b00};
                    A_MCAUSE:   if (cause_legal(wdata)) mcause <= wdata;
                    A_MTVAL:    mtval    <= wdata;
                    default: ;
                endcase
            end
        end
    end

    assign irq = mie_b & mtie & mtip;

endmodule
