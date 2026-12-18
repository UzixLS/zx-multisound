`timescale 1ns/1ps
module ports;
`include "common.svh"

// In this test only the explicitly requested YM reads may drive AD.
// In particular, keep the ZX data bus active during unrelated cycles.
reg reading = 0;
assign ad = !ard_n ? 8'h96 : 8'hzz;
always @(negedge ard_n) if (!reading) $fatal(1, "spurious peripheral read at %h", zxa);
always @(negedge awr_n) $fatal(1, "spurious peripheral write at %h", zxa);
always @(ad) if (!reading && ad !== 8'hzz) $fatal(1, "AD driven at %h data=%h", zxa, ad);

task automatic read_ym(input [15:0] addr, input [2:0] chip, input a0, input masked = 0);
    reading = 1;
    zxa = addr;
    #40;
    zxiorq_n = masked;
    zxrd_n = 0;
    // Check decoding mid-cycle. ym_read checks when /RD asserts.
    #90;
    if (ard_n !== 0 || selected !== chip || aa0 !== a0 || zxd !== 8'h96)
        $fatal(1, "YM read %h CS=%b A0=%b data=%h", addr, selected, aa0, zxd);
    #90;
    zxrd_n = 1;
    zxiorq_n = 1;
    #0.001;
    if (ard_n !== 1 || zxd !== 8'hzz || ad !== 8'hzz) $fatal(1, "YM bus held at %h", addr);
    reading = 0;
    #100;
endtask

task automatic memory_cycle(input [15:0] addr);
    zxa = addr;
    zxmreq_n = 0;
    zxrd_n = 0;
    #10;
    if (zxd !== 8'hzz) $fatal(1, "CPLD drives ZX memory read at %h", addr);
    zx_data = 'h55;
    #75 zx_data = 'haa;
    #75;
    zxrd_n = 1;
    #100 zxwr_n = 0;
    #180;
    zxwr_n = 1;
    zxmreq_n = 1;
    zx_data = 8'hzz;
    #800;
endtask

initial begin
    reset();
    memory_cycle('hfffd);
    memory_cycle('hbffd);
    memory_cycle('h01ff);
    memory_cycle('h00ff);
    zx_write('h1234, 'h5a);
    zx_read('h1234, 'hzz);
    zx_read('hbffd, 'hzz);
    zx_read('h01ff, 'hzz);

    zxm1_n = 0;
    zx_read('hfffd, 'hzz);
    zx_write('hbffd, 'h33);
    zx_write('hfffd, 'hf0);
    zxm1_n = 1;
    read_ym('hfffd, 3'b001, 1);

    zx_write('hfffd, 'hf0);
    read_ym('hfffd, YM_FE, 0);
    zx_write('hfffd, 'hff);
    read_ym('hfffd, YM_FF, 1);
    // Partial read decode deliberately differs from /IORQGE at DFFD.
    read_ym('hdffd, YM_FF, 1);
    read_ym('hfffd, YM_FF, 1, 1);
    zx_read('hfff9, 'hzz);

    cfg[0] = 0;
    reset();
    zx_read('hfffd, 'hzz);
    if (zxiorqge_n !== GATE_IDLE) $fatal(1, "disabled YM still claims port");
    $finish(0);
end
endmodule
