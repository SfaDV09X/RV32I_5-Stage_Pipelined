// Physical address map (physical memory attributes) shared by the core and top.sv.
//   0x0200_0000 - 0x0200_FFFF  CLINT timer: word loads/stores at msip, mtimecmp, mtime only
//   0x1000_0000 - 0x1000_0FFF  test I/O (console / halt mailboxes): loads and stores, read as 0
//   0x8000_0000 - 0x801F_FFFF  RAM: fetch, loads, stores
// Anything else raises an access fault (fetch 1, load 5, store 7).
module pma (
    input  logic [31:0] a,
    input  logic [1:0]  size,     // 0 byte, 1 half, 2 word (funct3[1:0])
    output logic        ram,      // address is in RAM
    output logic        clint,    // legal CLINT access (register offset and word size)
    output logic        io,       // address is in the test I/O region
    output logic        ok        // a load/store to this address is allowed
);
    logic clint_reg;
    assign ram       = (a[31:21] == 11'h400);
    assign clint_reg = (a[31:16] == 16'h0200) &
                       ((a[15:0] == 16'h0000) | (a[15:0] == 16'h4000) | (a[15:0] == 16'h4004) |
                        (a[15:0] == 16'hBFF8) | (a[15:0] == 16'hBFFC));
    assign clint     = clint_reg & (size == 2'b10);
    assign io        = (a[31:12] == 20'h10000);
    assign ok        = ram | clint | io;
endmodule
