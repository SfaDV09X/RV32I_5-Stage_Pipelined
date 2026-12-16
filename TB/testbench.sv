`timescale 1ns/1ps

module testbench();

    logic        clk, reset;
    logic [31:0] WriteData, DataAdr;
    logic        MemWrite;

    top dut(clk, reset, WriteData, DataAdr, MemWrite);

    initial begin
        reset = 1'b1;
        #20;
        reset = 1'b0;
    end

    always begin
        clk = 1'b1; #5;
        clk = 1'b0; #5;
    end

    always @(negedge clk) begin
        if (MemWrite) begin
            $display("t=%0t  sw  adr=%0d  data=%0d (0x%08h)",
                     $time, DataAdr, $signed(WriteData), WriteData);

            if (DataAdr == 32'h80001064 && WriteData == 32'd25) begin
                $display("Simulation succeeded");
                $stop;
            end else if (DataAdr != 32'h80001060) begin
                $display("Simulation failed");
                $stop;
            end
        end
    end

endmodule
