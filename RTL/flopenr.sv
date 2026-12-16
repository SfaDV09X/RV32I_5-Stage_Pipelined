module flopenr #(parameter             WIDTH     = 8,
                 parameter [WIDTH-1:0] RESET_VAL = '0)
                (input  logic             clk, reset, en,
                 input  logic [WIDTH-1:0] d,
                 output logic [WIDTH-1:0] q);

    always_ff @(posedge clk or posedge reset)
        if      (reset) q <= RESET_VAL;
        else if (en)    q <= d;

endmodule
