`timescale 1ns/1ps
module gs_interrupt;
`include "common.svh"

initial begin
    // Start exactly between 12 MHz edges. The interrupt timer uses this
    // clock on both boards, even when the GS CPU itself runs at 16 MHz.
    rst_n = 0;
    repeat (4) @(negedge midi_clk);
    if (gint_n !== 1 || grst_n !== 0) $fatal(1, "GS reset");
    rst_n = 1;
    for (int i = 1; i <= 320 * 49; i++) begin
        @(posedge midi_clk);
        #1;
        if (gint_n !== (i < 320 || i % 320 >= 33))
            $fatal(1, "cycle %0d unexpected INT_n=%b", i, gint_n);
    end
    rst_n = 0;
    #1;
    if (gint_n !== 1 || dut.g_int_cnt !== 0) $fatal(1, "reset during interrupt");
    $finish(0);
end
endmodule
