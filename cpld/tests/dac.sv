`timescale 1ns/1ps
module dac;
`include "common.svh"

// The hardware powers the free-running accumulators up at zero.
initial begin
    dut.dac0_cnt = 0;
    dut.dac1_cnt = 0;
    dut.dac2_cnt = 0;
    dut.dac3_cnt = 0;
end

// Model the four pulse streams with integer arithmetic. Volume takes one
// clock to reach the accumulators. An idle channel follows clk32.
integer phase = 0;
integer accum [0:3];
reg [3:0] enabled = 0, carry;
initial for (int ch = 0; ch < 4; ch++) accum[ch] = 0;

always @(posedge clk32) begin
    for (int ch = 0; ch < 4; ch++) begin
        int volume;
        if (enabled[ch]) accum[ch] += samples[8*ch +: 7];
        carry[ch] = accum[ch] >= 128;
        accum[ch] = accum[ch] % 128;
        volume = volumes[6*ch +: 6];
        enabled[ch] = (volume == 63 || phase < volume);
    end
    phase = (phase + 31) % 64;
end

always @(clk32) begin
    #1;
    for (int ch = 0; ch < 4; ch++)
        if (dac_out[ch] !== (carry[ch] ? samples[8*ch+7] : clk32))
            $fatal(1, "DAC%0d at %t output=%b carry=%b", ch, $time, dac_out[ch], carry[ch]);
end

reg [31:0] expected = 0;
reg [23:0] levels = 0;
initial begin
    reset();
    if ({samples, volumes} !== 0) $fatal(1, "DAC reset");
    for (int ch = 0; ch < 4; ch++)
        for (int data = 0; data < 256; data++) begin
            gs_write(6 + ch, data);
            levels[6*ch +: 6] = data[5:0];
            if (volumes !== levels || samples !== expected)
                $fatal(1, "volume ch=%0d data=%h got %h", ch, data, volumes);
            gs_mem_read('h6000 + (ch << 8), data);
            expected[8*ch +: 8] = data < 128 ? 127 - data : data;
            if (samples !== expected || volumes !== levels)
                $fatal(1, "sample ch=%0d data=%h got %h", ch, data, samples);
        end

    // Exercise both polarities and independent volume settings.
    for (int ch = 0; ch < 4; ch++) begin
        gs_write(6 + ch, ch * 21);
        gs_mem_read('h7cff + (ch << 8), ch[0] ? 'hf0 : 'h10);
    end
    if (samples !== 32'hf06ff06f) $fatal(1, "sample window aliases");
    repeat (512) @(negedge clk32);
    gs_mem_read('h5fff, 'h11);
    gs_mem_read('h8000, 'h22);
    if (samples !== 32'hf06ff06f) $fatal(1, "write outside sample window");
    reset();
    if ({samples, volumes} !== 0) $fatal(1, "DAC reset after playback");
    $finish(0);
end
endmodule
