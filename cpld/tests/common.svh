// Included inside each test module. All delays are in ns.
localparam realtime CLK_PERIOD = 31.25;
localparam GATE_ACTIVE = 1'b0, GATE_IDLE = 1'b1;
localparam [2:0] YM_FE = 3'b001, YM_FF = 3'b010, SAA = 3'b100;

reg clk32 = 0, rst_n = 1;
reg [4:0] cfg = '1;
wire beeper;
always #(CLK_PERIOD / 2) clk32 = ~clk32;

reg [15:0] zxa = 0, ga = 0;
reg [7:0] zx_data = 8'hzz, gs_data = 8'hzz;
reg zxrd_n = 1, zxwr_n = 1, zxiorq_n = 1, zxmreq_n = 1, zxm1_n = 1;
reg grd_n = 1, gwr_n = 1, giorq_n = 1, gmreq_n = 1, gm1_n = 1;
wire [7:0] zxd = zx_data;
wire [7:0] gd = gs_data;
wire [7:0] ad;
wire zxwait_n, zxiorqge_n, aa0, ard_n, awr_n;
wire ym_m, ym1_cs_n, ym2_cs_n, fm1_ena, fm2_ena, saa_cs_n, saa_clk, midi_clk;
wire grst_n, gclk, gint_n, grom_n;
wire [3:0] gram_n;
wire [18:15] gma;
wire [3:0] dac_out;

zx_multisound dut (
    .rst_n(rst_n),
    .clk32(clk32),
    .clkx(1'b0),
    .cfg(cfg),

    .zxa(zxa),
    .zxd(zxd),
    .zxrd_n(zxrd_n),
    .zxwr_n(zxwr_n),
    .zxiorq_n(zxiorq_n),
    .zxmreq_n(zxmreq_n),
    .zxm1_n(zxm1_n),
    .zxwait_n(zxwait_n),
    .zxiorqge_n(zxiorqge_n),
    .zxdos_n(1'b1),
    .zxiodos_n(1'b1),
    .rstout_n(),
    .beeper(beeper),

    .ad(ad),
    .aa0(aa0),
    .ard_n(ard_n),
    .awr_n(awr_n),
    .ym_m(ym_m),
    .ym1_cs_n(ym1_cs_n),
    .ym2_cs_n(ym2_cs_n),
    .fm1_ena(fm1_ena),
    .fm2_ena(fm2_ena),
    .saa_cs_n(saa_cs_n),
    .saa_clk(saa_clk),
    .midi_clk(midi_clk),

    .ga(ga),
    .gd(gd),
    .grst_n(grst_n),
    .gclk(gclk),
    .gint_n(gint_n),
    .grd_n(grd_n),
    .gwr_n(gwr_n),
    .gm1_n(gm1_n),
    .gmreq_n(gmreq_n),
    .giorq_n(giorq_n),
    .grom_n(grom_n),
    .gram1_n(gram_n[0]),
    .gram2_n(gram_n[1]),
    .gram3_n(gram_n[2]),
    .gram4_n(gram_n[3]),
    .gma(gma),

    .dac0_out(dac_out[0]),
    .dac1_out(dac_out[1]),
    .dac2_out(dac_out[2]),
    .dac3_out(dac_out[3])
);

// Active-high selections, in order SAA, YM2, YM1.
wire [2:0] selected = ~{saa_cs_n, ym2_cs_n, ym1_cs_n};
wire [1:0] flags = {dut.gs_flag_data, dut.gs_flag_cmd};
wire [31:0] samples = {dut.dac3, dut.dac2, dut.dac1, dut.dac0};
wire [23:0] volumes = {dut.vol3, dut.vol2, dut.vol1, dut.vol0};

string vcd_path;
initial begin
    if ($value$plusargs("vcd=%s", vcd_path)) begin
        $dumpfile(vcd_path);
        $dumpvars(0, dut);
    end
    #20_000_000;
    $fatal(1, "%m timed out");
end

task automatic reset;
    rst_n = 0;
    repeat (6) @(negedge clk32);
    #1 rst_n = 1;
    #100;
endtask

// Nominal ZX I/O timings in ns, measured from the /RD or /WR falling edge.
// Keep the stretched timing from the Sizif AYtest02 trace.
localparam ZX_3M5 = 0, ZX_7 = 1, ZX_14 = 2, ZX_14_STRETCHED = 3;
localparam realtime ZX_LEAD = 40;
realtime zx_width, zx_period, zx_sample;
integer zx_setup, iorq_skew;
realtime zx_changed;
always @(zxd) zx_changed = $realtime;

task automatic zx_timing(input int speed, input int skew = 0);
    case (speed)
        // 2.5T strobe, 11T between requests, read sampled at 2T.
        ZX_3M5:          begin zx_width = 714.286; zx_period = 3142.857; zx_sample = 571.429; zx_setup = 50; end
        ZX_7:            begin zx_width = 357.143; zx_period = 1571.429; zx_sample = 285.714; zx_setup = 30; end
        ZX_14:           begin zx_width = 178.571; zx_period =  785.714; zx_sample = 142.857; zx_setup = 12; end
        ZX_14_STRETCHED: begin zx_width = 321.426; zx_period = 1071.429; zx_sample = 281.426; zx_setup = 12; end
        default: $fatal(1, "unknown ZX timing %0d", speed);
    endcase
    iorq_skew = skew;
endtask

initial zx_timing(ZX_14);

// Shift /IORQ relative to /RD or /WR. Stress write setup and hold as well.
// For AD writes, start a memory read as soon as the ZX bus is available.
task automatic zx_cycle(input [15:0] addr, input [7:0] data, input bit writing,
                        input bit masked, input bit memory_after = 0);
    realtime start;
    start = $realtime;
    zxa = addr;
    fork
        begin
            #(ZX_LEAD + iorq_skew);
            zxiorq_n = masked;
            #(zx_width);
            zxiorq_n = 1;
        end
        if (writing) begin
            #(ZX_LEAD - (20 + iorq_skew));
            zx_data = data;
        end
        begin
            #(ZX_LEAD);
            zxrd_n = writing;
            zxwr_n = !writing;
            #(writing ? zx_width : zx_sample);
            if (zxd !== data)
                $fatal(1, "ZX write=%b port=%h width=%0.3f skew=%0d expected %h got %h",
                       writing, addr, zx_width, iorq_skew, data, zxd);
            if (!writing) begin
                if ($realtime - zx_changed < zx_setup)
                    $fatal(1, "ZX read %h setup %0.3f ns, need %0d", addr, $realtime - zx_changed, zx_setup);
                #(zx_width - zx_sample);
            end
            zxrd_n = 1;
            zxwr_n = 1;
        end
    join
    #1;
    if (!writing && zxd !== 8'hzz) $fatal(1, "ZX bus held after read %h", addr);
    zx_data = 8'hzz;
    if (memory_after) begin
        zxa = 'h4000;
        zx_data = ~data;
        zxmreq_n = 0;
        zxrd_n = 0;
    end
    #(zx_period - ($realtime - start));
    if (memory_after) begin
        zxrd_n = 1;
        zxmreq_n = 1;
        zx_data = 8'hzz;
    end
endtask

task automatic zx_write(input [15:0] addr, input [7:0] data, input bit masked = 0);
    zx_cycle(addr, data, 1, masked);
endtask

task automatic zx_read(input [15:0] addr, input [7:0] expected, input bit masked = 0);
    zx_cycle(addr, expected, 0, masked);
endtask

// Follow the actual GS clock, including the uneven 12 MHz divider on Sizif.
// Assert in T2, sample after Tw, release halfway through T3. Offset the
// output transitions from clock edges to avoid racing the DUT.
task automatic gs_cycle(input [15:0] addr, input [7:0] data, input bit writing);
    @(posedge gclk);
    ga = addr;
    @(negedge gclk);
    if (writing) gs_data = data;
    @(posedge gclk);
    fork
        begin
            #(15 + iorq_skew) giorq_n = 0;
            repeat (2) @(posedge gclk);
            @(negedge gclk);
            #(15 + iorq_skew) giorq_n = 1;
        end
        begin
            #15;
            grd_n = writing;
            gwr_n = !writing;
            repeat (2) @(posedge gclk);
            if (gd !== data)
                $fatal(1, "GS write=%b port=%h expected %h got %h", writing, addr, data, gd);
            @(negedge gclk);
            #15;
            grd_n = 1;
            gwr_n = 1;
        end
    join
    #1;
    if (!writing && gd !== 8'hzz) $fatal(1, "GS bus held after read %h", addr);
    gs_data = 8'hzz;
    #100;
endtask

task automatic gs_write(input [15:0] addr, input [7:0] data);
    gs_cycle(addr, data, 1);
endtask

task automatic gs_read(input [15:0] addr, input [7:0] expected);
    gs_cycle(addr, expected, 0);
endtask

task automatic gs_mem_read(input [15:0] addr, input [7:0] data);
    @(posedge gclk);
    ga = addr;
    @(negedge gclk);
    #15;
    gmreq_n = 0;
    grd_n = 0;
    gs_data = data;
    repeat (2) @(negedge gclk);
    #15;
    grd_n = 1;
    gmreq_n = 1;
    gs_data = 8'hzz;
    #70;
endtask
