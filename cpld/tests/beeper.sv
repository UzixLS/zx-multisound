`timescale 1ns/1ps
module beeper;
`include "common.svh"

initial begin
    reset();
    if (beeper !== 0) $fatal(1, "cold reset");
    for (int speed = ZX_3M5; speed <= ZX_14_STRETCHED; speed++)
        for (int skew = -10; skew <= 10; skew += 10) begin
            zx_timing(speed, skew);
            zx_write('hfe, 0);
            if (beeper !== 0) $fatal(1, "OUT FE clear");
            zx_write('hfe, 'h10);
            if (beeper !== 1) $fatal(1, "OUT FE set");
        end
    zx_timing(ZX_14);
    reset();
    if (beeper !== 0) $fatal(1, "warm reset");
    cfg[4] = 0;
    zx_write('hfe, 'h10);
    if (beeper !== 0) $fatal(1, "beeper enabled with CFG4 low");
    cfg[4] = 1;

    // ZX Evolution BaseConf masks /IORQ on the expansion bus for these ports.
    zx_write('h10fe, 'h10, 1);
    if (beeper !== 1) $fatal(1, "OUT #10FE ignored with masked /IORQ");
    zx_read('h7ffe, 'hzz, 1);
    if (beeper !== 1) $fatal(1, "keyboard read #7FFE changed beeper");

    // Keep D4 low so any accidental write clears the beeper. The old
    // A[1:0] == 2'b10 decode also accepted #BE and #F6.
    zx_write('hbe, 0, 1);
    if (beeper !== 1) $fatal(1, "NMI clear #BE changed beeper");
    zx_write('hf6, 'h07, 1);
    if (beeper !== 1) $fatal(1, "border write #F6 changed beeper");
    zx_write('h7ffc, 'h03, 1);
    if (beeper !== 1) $fatal(1, "paging and border write #7FFC changed beeper");
    zx_write('h10, 'ha5, 1);
    if (beeper !== 1) $fatal(1, "NemoIDE data write #10 changed beeper");
    zx_write('hff, 0, 1);
    if (beeper !== 1) $fatal(1, "TR-DOS system port #FF changed beeper");

    zx_write('hfe, 0);
    zxmreq_n = 0;
    zx_write('hfe, 'h10, 1);
    zxmreq_n = 1;
    zxm1_n = 0;
    zx_write('hfe, 'h10);
    zxm1_n = 1;
    if (beeper !== 0) $fatal(1, "beeper responded to memory or M1");
    $finish(0);
end
endmodule
