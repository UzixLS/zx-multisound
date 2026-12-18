`timescale 1ns/1ps
module ym_read;
`include "common.svh"

// Replay the TurboSound detection in AYtest02. Only register 0 is needed.
// A 200 ns device fits the stretched trace. Use an illustrative 80 ns
// device for the short, unstretched 14 MHz read.
reg [7:0] reg0 [0:1];
reg [7:0] address [0:1];
integer writes = 0;
always @(posedge awr_n) if (rst_n) begin
    if (selected !== YM_FE && selected !== YM_FF) $fatal(1, "invalid chip select");
    if (aa0 === 0)
        address[ym1_cs_n] = ad;
    else if (aa0 === 1 && address[ym1_cs_n] === 0)
        reg0[ym1_cs_n] = ad;
    else
        $fatal(1, "unexpected access to YM register %h", address[ym1_cs_n]);
    writes++;
end

reg fast_ym = 0;
wire reading = !ard_n && aa0 && (ym1_cs_n ^ ym2_cs_n);
wire #(200, 0) normal_valid = reading;
wire #(80, 0) fast_valid = reading;
assign ad = (fast_ym ? fast_valid : normal_valid) ? reg0[ym1_cs_n] : 8'hzz;

realtime start;
task automatic send_at(input realtime at_ns, input [15:0] port, input [7:0] data);
    #(start + at_ns - 50 - $realtime);
    zxa = port;
    zx_data = data;
    #50;
    zxiorq_n = 0;
    zxwr_n = 0;
    #321.426;
    zxwr_n = 1;
    zxiorq_n = 1;
    #20 zx_data = 8'hzz;
endtask

task automatic read_at(input realtime at_ns, input [2:0] chip, input [7:0] expected);
    #(start + at_ns - 50 - $realtime);
    zxa = 'hfffd;
    #50;
    if (aa0 !== 1 || ad !== 8'hzz || zxd !== 8'hzz || ard_n !== 1)
        $fatal(1, "bus unavailable before read at %t", $time);
    zxiorq_n = 0;
    zxrd_n = 0;
    // One simulation step for combinational settling. Waiting for the
    // next falling edge of clk32 here used to lose part of the read.
    #0.001;
    if (ard_n !== 0 || selected !== chip || aa0 !== 1 || zxiorqge_n !== GATE_ACTIVE)
        $fatal(1, "late or incorrect YM read at %t selected=%b RD_n=%b", $time, selected, ard_n);
    // 281.426 ns to sampling at 14 MHz, less 12 ns of CPU setup.
    #269.425;
    if (selected !== chip || aa0 !== 1 || zxd !== expected || address[ym1_cs_n] !== 0)
        $fatal(1, "read expected %h got %h", expected, zxd);
    #52;
    zxiorq_n = 1;
    zxrd_n = 1;
    #0.001;
    if (ard_n !== 1 || zxd !== 8'hzz || ad !== 8'hzz) $fatal(1, "late read release");
endtask

// ports checks the decode. Here the control pins must settle immediately
// even on reads outside the AYtest02 sequence.
bit check_stable;
always @(ard_n, selected, aa0)
    if (check_stable) $fatal(1, "late YM control change at port %h", zxa);

task automatic check_start(input [15:0] port, input bit masked = 0);
    zxa = port;
    @(negedge clk32);
    @(posedge clk32);
    #1;
    zxiorq_n = masked;
    zxrd_n = 0;
    #0.001;
    if (selected !== 0 && ard_n !== 0)
        $fatal(1, "missing or late /RD at port %h", port);
    check_stable = 1;
    #(zx_width - 0.001) check_stable = 0;
    zxrd_n = 1;
    zxiorq_n = 1;
    #100;
endtask

initial begin
    reset();
    for (int speed = ZX_3M5; speed <= ZX_14_STRETCHED; speed++)
        for (int skew = -10; skew <= 10; skew += 10) begin
            zx_timing(speed, skew);
            fast_ym = speed == ZX_14;
            for (int chip = 0; chip < 2; chip++) begin
                reg [7:0] value;
                value = 8'h80 + speed * 32 + skew + chip;
                zx_write('hfffd, 'hfe + chip);
                zx_write('hfffd, 0);
                zx_write('hbffd, value);
                // A lost select command can send both the write and read to the wrong chip.
                fork
                    zx_read('hfffd, value);
                    begin
                        @(negedge zxrd_n);
                        #(zx_sample);
                        if (selected !== (chip ? YM_FF : YM_FE))
                            $fatal(1, "YM command %h selected=%b speed=%0d skew=%0d",
                                   8'hfe + chip[0], selected, speed, skew);
                    end
                join
            end
        end
    fast_ym = 0;

    // Repeat the same trace at 250 ps intervals over a full clk32 period.
    for (int phase = 0; phase < 125; phase++) begin
        reset();
        reg0[0] = 0;
        reg0[1] = 0;
        address[0] = 'hff;
        address[1] = 'hff;
        writes = 0;
        @(posedge clk32);
        #(phase * 0.250 + 0.014);
        start = $realtime;
        send_at( 6669.947, 'hfffd, 'hfe);
        send_at( 7812.795, 'hfffd, 'h00);
        send_at( 9312.783, 'hbffd, 'hfd);
        send_at(10812.771, 'hfffd, 'hff);
        send_at(11955.619, 'hfffd, 'h00);
        send_at(13455.607, 'hbffd, 'hfe);
        send_at(14955.595, 'hfffd, 'hfe);
        send_at(16098.443, 'hfffd, 'h00);
        read_at(17241.291, YM_FE, 'hfd);
        send_at(18384.139, 'hfffd, 'hff);
        send_at(19526.987, 'hfffd, 'h00);
        read_at(20669.835, YM_FF, 'hfe);
        if (writes != 6) $fatal(1, "phase %0d expected 6 writes got %0d", phase, writes);
    end

    zx_timing(ZX_14_STRETCHED);
    check_start('hdffd);
    check_start('hfffd, 1); // Masked /IORQ on ZX Evolution.
    zx_write('hfffd, 'hf0);
    check_start('hfffd); // Status (A0=0).
    $finish(0);
end
endmodule
