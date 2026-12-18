`timescale 1ns/1ps
module soundrive;
`include "common.svh"

reg [31:0] expected = 0;
reg [23:0] levels = 0;

task automatic verify(input [15:0] port, input [7:0] data);
    if (samples !== expected || volumes !== levels)
        $fatal(1, "port %h byte %h expected %h/%h got %h/%h",
               port, data, expected, levels, samples, volumes);
endtask

// GS and SounDrive update the same channel on the same clocks.
// GS supplies the sample and SounDrive sets the volume to maximum.
task automatic overlap(input int ch, input [15:0] port, input [7:0] data);
    zxa = port;
    zx_data = data ^ 8'hc3;
    ga = 'h6000 + (ch << 8);
    gs_data = data;
    #40;
    zxiorq_n = 0;
    zxwr_n = 0;
    gmreq_n = 0;
    grd_n = 0;
    #125;
    zxwr_n = 1;
    zxiorq_n = 1;
    grd_n = 1;
    gmreq_n = 1;
    gs_data = 8'hzz;
    zx_data = 8'hzz;
    #100;
endtask

initial begin
    reset();
    for (int ch = 0; ch < 4; ch++) begin
        reg [15:0] port;
        port = {8'h80, 1'b0, ch[1], 1'b0, ch[0], 4'hf};
        for (int speed = ZX_3M5; speed <= ZX_14_STRETCHED; speed++)
            for (int skew = -10; skew <= 10; skew += 10) begin
                zx_timing(speed, skew);
                expected[ch*8 +: 8] = 8'h90 + speed * 32 + skew;
                levels[ch*6 +: 6] = 63;
                zx_write(port, expected[ch*8 +: 8]);
                verify(port, expected[ch*8 +: 8]);
            end
        zx_timing(ZX_14);
        for (int data = 0; data < 256; data++) begin
            zx_write(port, data, data[0]);
            expected[ch*8 +: 8] = data < 128 ? 127 - data : data;
            levels[ch*6 +: 6] = 63;
            verify(port, data);

            gs_write(6 + ch, 0);
            overlap(ch, port, ~data);
            expected[ch*8 +: 8] = data < 128 ? 255 - data : data - 128;
            verify(port, ~data);
        end
        zx_read(port, 'hzz);
        zxmreq_n = 0;
        zx_write(port, 'h80, 1);
        zxmreq_n = 1;
        verify(port, 'h80);
    end

    // Neighbouring ports and disabled SounDrive must leave all channels alone.
    zx_write('h2f, 'h92);
    zx_write('h8f, 'h93);
    cfg[3] = 0;
    zx_write('h0f, 'h94);
    verify('h0f, 'h94);
    $finish(0);
end
endmodule
