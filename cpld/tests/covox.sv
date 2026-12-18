`timescale 1ns/1ps
module covox;
`include "common.svh"

task automatic check_output(input [31:0] data, input [23:0] volume);
    if (samples !== data || volumes !== volume)
        $fatal(1, "CFG=%b expected %h/%h got %h/%h", cfg, data, volume, samples, volumes);
endtask

initial begin
    for (int mode = 0; mode < 4; mode++) begin
        cfg[4:3] = mode;
        reset();
        zx_write('h1ffb, 'ha1);
        check_output(mode[1] ? 32'ha1a1a1a1 : 0, mode[1] ? 24'hffffff : 0);
        zx_write('h340f, 'h92);
        cfg[4] = 0;
        zx_write('hfefb, 'hce, 1);
        case (mode)
            0: check_output(0, 0);
            1: check_output('h92, 'h3f);
            2: check_output('ha1a1a1a1, 'hffffff);
            3: check_output('ha1a1a192, 'hffffff);
        endcase
    end

    cfg[4:3] = 2'b10;
    for (int i = 0; i < 256; i++) begin
        reg [7:0] data;
        zx_write({i[7:0], 8'hfb}, i, i[0]);
        data = i < 128 ? 127 - i : i;
        check_output({4{data}}, 'hffffff);
    end

    for (int speed = ZX_3M5; speed <= ZX_14_STRETCHED; speed++)
        for (int skew = -10; skew <= 10; skew += 10) begin
            zx_timing(speed, skew);
            zx_write('hfb, 'h80);
            check_output('h80808080, 'hffffff);
            zx_write('hfb, 'hff, 1);
            check_output('hffffffff, 'hffffff);
        end
    zx_timing(ZX_14);

    cfg[3] = 1;
    zx_write('h0f, 'ha1);
    zx_write('h1f, 'hb2);
    zx_write('h4f, 'hc3);
    zx_write('h5f, 'hd4);
    check_output('hd4c3b2a1, 'hffffff);
    zxmreq_n = 0;
    zx_write('hfb, 'h40, 1);
    zxmreq_n = 1;
    zx_read('hfb, 'hzz);
    zx_write('hdf, 'h08);
    check_output('hd4c3b2a1, 'hffffff);

    ga = 'h6200;
    gs_data = 'hd7;
    gmreq_n = 0;
    grd_n = 0;
    // End both writes together so a later GS update cannot mask a priority bug.
    fork
        zx_write('hfb, 'h81);
        begin
            @(posedge zxwr_n);
            grd_n = 1;
            gmreq_n = 1;
            gs_data = 8'hzz;
        end
    join
    check_output('h81d78181, 'hffffff);
    gs_write(8, 9);
    check_output('h81d78181, {6'd63, 6'd9, 6'd63, 6'd63});
    zx_write('hfb, 'h83);
    check_output('h83838383, 'hffffff);
    $finish(0);
end
endmodule
