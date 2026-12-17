`timescale 1ns/1ps
module testbench_top;

reg clk32 = 0, rst_n = 0;
always #15.625 clk32 = ~clk32;

reg [15:0] zxa = 0, ga = 0;
reg [7:0] zx_data = 0, gs_data = 0;
reg zxrd_n = 1, zxwr_n = 1, zxiorq_n = 1;
reg grd_n = 1, gwr_n = 1, giorq_n = 1, gmreq_n = 1;
wire [7:0] zxd = !zxwr_n ? zx_data : 8'hzz;
wire [7:0] gd = (!gwr_n || !gmreq_n) ? gs_data : 8'hzz;
wire [7:0] ad;
wire [18:15] gma;
wire [3:0] gram_n;
wire grom_n, gint_n, dac0_out;

zx_multisound zx_multisound0(
    .rst_n(rst_n),
    .clk32(clk32),
    .clkx(1'b0),

    .cfg(5'b11111),

    .zxa(zxa),
    .zxd(zxd),
    .zxrd_n(zxrd_n),
    .zxwr_n(zxwr_n),
    .zxiorq_n(zxiorq_n),
    .zxmreq_n(1'b1),
    .zxm1_n(1'b1),
    .zxwait_n(),
    .zxiorqge_n(),
    .zxdos_n(1'b1),
    .zxiodos_n(1'b1),

    .aa0(),
    .ad(ad),
    .rstout_n(),
    .ard_n(),
    .awr_n(),
    .ym_m(),
    .ym1_cs_n(),
    .ym2_cs_n(),
    .fm1_ena(),
    .fm2_ena(),
    .saa_cs_n(),
    .saa_clk(),
    .midi_clk(),

    .ga(ga),
    .gd(gd),
    .grst_n(),
    .gclk(),
    .gint_n(gint_n),
    .grd_n(grd_n),
    .gwr_n(gwr_n),
    .gm1_n(1'b1),
    .gmreq_n(gmreq_n),
    .giorq_n(giorq_n),
    .grom_n(grom_n),
    .gram1_n(gram_n[0]),
    .gram2_n(gram_n[1]),
    .gram3_n(gram_n[2]),
    .gram4_n(gram_n[3]),
    .gma(gma),

    .dac0_out(dac0_out),
    .dac1_out(),
    .dac2_out(),
    .dac3_out()
);

// DDS clock = clk32 / 3. FCW = round(frequency * 2^24 / DDS clock).
localparam [23:0] TONE_FCW = 24'd1573; // ~1 kHz
localparam [5:0] VOLUME = 6'd63;
wire [15:0] sine;
sine_dds tone(
    .clk(clk32),
    .reset(~rst_n),
    .fcw(TONE_FCW),
    .dds_sin(sine),
    .dds_clk(),
    .dds_stb()
);

initial begin
    // Model the CPLD power-up state of the accumulators without reset inputs.
    zx_multisound0.vol_cnt = 0;
    zx_multisound0.dac0_cnt = 0;
    zx_multisound0.dac1_cnt = 0;
    zx_multisound0.dac2_cnt = 0;
    zx_multisound0.dac3_cnt = 0;
    #200 rst_n = 1;

    // Set GS channel 0 volume, then feed it a sine wave on each interrupt.
    #100 ga = 16'h0006; gs_data = VOLUME;
    #40 giorq_n = 0; gwr_n = 0;
    #125 giorq_n = 1; gwr_n = 1;

    forever begin
        @(negedge gint_n);
        ga = 16'h6000; gs_data = sine[15:8];
        #40 gmreq_n = 0; grd_n = 0;
        #100 gmreq_n = 1; grd_n = 1;
    end
end

integer pwl = 0;
reg last_out = 0;
initial begin
    if ($test$plusargs("pwl")) begin
        pwl = $fopen("testbench_pwl.txt", "w");
        if (!pwl) $fatal(1, "Cannot open testbench_pwl.txt");
        $fwrite(pwl, "0 0\n");
        #10_000_000;
        $fwrite(pwl, "0.010 %.1f\n", last_out * 3.3);
        $fclose(pwl);
    end else begin
        $dumpfile("testbench.vcd");
        $dumpvars(0, testbench_top);
        #3_000_000;
    end
    $finish;
end

// Sample after the RTL settles. Hold the previous PWL level up to each edge.
always @(clk32) begin
    #0.001;
    if (pwl && dac0_out !== last_out) begin
        $fwrite(pwl, "%.12f %.1f\n", ($realtime - 0.001) * 1e-9, last_out * 3.3);
        $fwrite(pwl, "%.12f %.1f\n", $realtime * 1e-9, dac0_out * 3.3);
        last_out = dac0_out;
    end
end

endmodule
