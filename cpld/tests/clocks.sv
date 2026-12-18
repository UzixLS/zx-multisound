`timescale 1ns/1ps
module clocks;
`include "common.svh"

// Independent reference dividers, including the original volume sequence.
reg [5:0] ref35 = 0, ref_vol = 0;
reg [2:0] ref12 = 0;
reg check_saa = 1, enable_saa = 0;

always @(posedge clk32) begin
    ref35 = ref35 + 7;
    ref12 = ref12 + 3;
    ref_vol = ref_vol + 31;
    #1;
    if (ym_m !== ref35[5] || midi_clk !== ref12[2] || gclk !== ref35[0])
        $fatal(1, "clock mismatch YM=%b MIDI=%b GS=%b", ym_m, midi_clk, gclk);
    if (check_saa && saa_clk !== (enable_saa && ref35[1])) $fatal(1, "SAA clock phase");
    if (dut.vol_cnt !== ref_vol) $fatal(1, "volume phase %d expected %d", dut.vol_cnt, ref_vol);
end

task automatic set_saa_clock(input bit enabled);
    check_saa = 0;
    zx_write('hfffd, enabled ? 8'hf7 : 8'hff);
    enable_saa = enabled;
    check_saa = 1;
    repeat (128) @(negedge clk32);
endtask

initial begin
    reset();
    repeat (256) @(negedge clk32);
    set_saa_clock(1);
    set_saa_clock(0);
    cfg[0] = 0;
    set_saa_clock(1);
    set_saa_clock(0);
    cfg[1] = 0;
    zx_write('hfffd, 'hf7);
    repeat (64) @(negedge clk32);
    $finish(0);
end
endmodule
