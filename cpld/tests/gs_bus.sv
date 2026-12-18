`timescale 1ns/1ps
module gs_bus;
`include "common.svh"

task automatic gate(input [15:0] addr, input m1_n, input hit);
    zxa = addr;
    zxm1_n = m1_n;
    #2;
    if (zxiorqge_n !== (hit ? GATE_ACTIVE : GATE_IDLE))
        $fatal(1, "IORQGE addr=%h M1_n=%b got %b", addr, m1_n, zxiorqge_n);
endtask

task automatic int_ack(input [3:0] port);
    ga = port;
    gm1_n = 0;
    giorq_n = 0;
    #160;
    if (gd !== 8'hff || flags !== 2'b11)
        $fatal(1, "INT acknowledge port=%h gd=%h flags=%b", port, gd, flags);
    giorq_n = 1;
    gm1_n = 1;
    #120;
    if (gd !== 8'hzz || flags !== 2'b11)
        $fatal(1, "INT acknowledge changed status at %h", port);
endtask

initial begin
    reset();
    for (int i = 0; i < 256; i++) begin
        gate({i[7:0], 8'hb3}, 1, 1);
        gate({i[7:0], 8'hbb}, 1, 1);
        gate({i[7:0], 8'hb3}, 0, 0);
        gate({i[7:0], 8'hbb}, 0, 0);
        gate({i[7:0], 8'hba}, 1, 0);
    end
    gate(16'hfffd, 1, 1);
    gate(16'hbffd, 1, 1);
    gate(16'hdffd, 1, 0);

    zx_read('hbb, 'h7e);
    for (int speed = ZX_3M5; speed <= ZX_14_STRETCHED; speed++)
        for (int skew = -10; skew <= 10; skew += 10) begin
            reg [7:0] data;
            zx_timing(speed, skew);
            data = 8'h5a + speed * 32 + skew;
            zx_write('h12bb, data);
            gs_read(1, data);
            gs_read(4, 'h7f);
            gs_write(5, 0);
            zx_read('hffbb, 'h7e);

            zx_write('ha5b3, ~data);
            gs_read(4, 'hfe);
            gs_read(2, ~data);
            zx_read('hbb, 'h7e);

            gs_write(3, data);
            zx_read('hbb, 'hfe);
            zx_read('hf0b3, data);
            gs_read(4, 'h7e);
        end
    zx_timing(ZX_14);

    // D7 stays set until /RD ends, even when /IORQ ends first.
    gs_write(3, 'ha5);
    zxa = 'hf0b3;
    zxiorq_n = 0;
    zxrd_n = 0;
    #125;
    if (zxd !== 8'ha5 || flags !== 2'b10) $fatal(1, "D7 during ZX read");
    zxiorq_n = 1;
    #90;
    if (zxd !== 8'hzz || flags !== 2'b10) $fatal(1, "early ZX read completion");
    zxrd_n = 1;
    #100;
    gs_read(4, 'h7e);

    // #0A and #0B would clear both flags if INTA counted as a port access.
    gs_write(0, 1);
    gs_write(9, 0);
    zx_write('hb3, 'h42);
    zx_write('hbb, 'h32);
    int_ack(2);
    int_ack(3);
    int_ack(5);
    int_ack(10);
    int_ack(11);

    // Wrong direction, missing /IORQ and /M1 must not consume the byte.
    gs_write(2, 'hff);
    gs_read(3, 'hff);
    zx_read('hb3, 'hzz, 1);
    zx_write('hbb, 0, 1);
    zxm1_n = 0;
    zx_read('hb3, 'hzz);
    zx_write('hbb, 0);
    zxm1_n = 1;
    gs_read(1, 'h32);
    gs_read(4, 'hff);

    ga = 2;
    grd_n = 0;
    giorq_n = 0;
    #125;
    if (gd !== 8'h42 || flags !== 2'b11) $fatal(1, "D7 during GS read");
    giorq_n = 1;
    #90;
    if (gd !== 8'hzz || flags !== 2'b11) $fatal(1, "early GS read completion");
    grd_n = 1;
    #100;
    zx_read('hbb, 'h7f);
    gs_read(5, 'hff);
    zx_read('hbb, 'h7e);

    cfg[2] = 0;
    reset();
    gate('hb3, 1, 0);
    gate('hbb, 1, 0);
    zx_write('hb3, 'hff);
    zx_write('hbb, 'hff);
    zx_read('hb3, 'hzz);
    zx_read('hbb, 'hzz);
    if ({dut.gs_regdata, dut.gs_regcmd, flags} !== 0) $fatal(1, "disabled GS");
    $finish(0);
end
endmodule
