module flopenrc #(parameter WIDTH = 8)
                 (input  logic             clk, reset, clear, en,
                  input  logic [WIDTH-1:0] d,
                  output logic [WIDTH-1:0] q);

    always_ff @(posedge clk or posedge reset)
        if      (reset) q <= '0;
        else if (clear) q <= '0;
        else if (en)    q <= d;

endmodule
