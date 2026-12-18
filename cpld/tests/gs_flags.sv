`timescale 1ns/1ps
module gs_flags;
`include "common.svh"

// Change the order in which the two CPUs release their strobes.
localparam ZX_SEND = 0, GS_SEND = 1, ACK_OUT = 2, ACK_IN = 3;
integer collisions = 0;
always @(posedge clk32)
    if ((dut.gs_write_done && dut.gs_read_done) || (dut.gs_cmd_sent && dut.gs_cmd_ack))
        collisions++;

task automatic exchange(input int mode, input [1:0] prior, input int skew);
    reg [1:0] expected;
    reset();
    if (prior[1]) zx_write('hb3, 'h11);
    if (prior[0]) zx_write('hbb, 'hdd);
    if (flags !== prior) $fatal(1, "initial flags %b", flags);

    @(negedge clk32);
    zxa = mode < ACK_OUT ? 'hb3 : 'hbb;
    ga = mode == ZX_SEND ? 2 : mode == GS_SEND ? 3 : 5;
    zxiorq_n = 0;
    zxwr_n = mode == GS_SEND;
    zxrd_n = !zxwr_n;
    zx_data = zxwr_n ? 8'hzz : 8'ha5;
    giorq_n = 0;
    gwr_n = mode == ZX_SEND || mode == ACK_IN;
    grd_n = !gwr_n;
    gs_data = gwr_n ? 8'hzz : 8'h36;
    repeat (4) @(negedge clk32);
    if (flags !== prior) $fatal(1, "flags changed before strobe release");
    if (mode == ZX_SEND && gd !== 8'ha5) $fatal(1, "wrong ZX byte");
    if (mode == GS_SEND && zxd !== 8'h36) $fatal(1, "wrong GS byte");

    fork
        begin
            repeat (3 + skew) @(negedge clk32);
            zxiorq_n = 1;
            zxwr_n = 1;
            zxrd_n = 1;
            zx_data = 8'hzz;
        end
        begin
            repeat (3) @(negedge clk32);
            giorq_n = 1;
            gwr_n = 1;
            grd_n = 1;
            gs_data = 8'hzz;
        end
    join
    repeat (3) @(negedge clk32);

    // The later event wins. Simultaneous events preserve the previous flag.
    expected = prior;
    if (skew != 0) case (mode)
        ZX_SEND: expected[1] = skew > 0;
        GS_SEND: expected[1] = skew < 0;
        default: expected[0] = skew > 0;
    endcase
    if (flags !== expected)
        $fatal(1, "mode=%0d prior=%b skew=%0d expected %b got %b", mode, prior, skew, expected, flags);
    zx_read('hbb, {expected[1], 6'h3f, expected[0]});
    gs_read(4, {expected[1], 6'h3f, expected[0]});
endtask

initial begin
    for (int mode = ZX_SEND; mode <= ACK_IN; mode++)
        for (int prior = 0; prior < 4; prior++)
            for (int skew = -2; skew <= 2; skew++)
                exchange(mode, prior, skew);
    if (collisions != 16) $fatal(1, "expected 16 simultaneous completions, got %0d", collisions);

    for (int i = 0; i < 4; i++) begin
        gs_write(0, !i[1]);
        gs_write(9, i[0] ? 32 : 0);
        gs_write(10, 0);
        gs_write(11, 0);
        if (flags !== i[1:0]) $fatal(1, "diagnostic ports 0A/0B expected %b got %b", i[1:0], flags);
    end
    $finish(0);
end
endmodule
