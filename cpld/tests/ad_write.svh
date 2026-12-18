// Shared by YM and SAA write tests. Times are measured on the DUT pins.
reg [7:0] want_data;
reg [2:0] want_chip = 0;
reg want_a0;
integer captures = 0, strobes = 0;
realtime captured_at, selected_at, wr_start, wr_end;

always @(posedge dut.ad_busy) begin
    captured_at = $realtime;
    captures++;
    if (want_chip == 0) $fatal(1, "unexpected AD capture on port %h", zxa);
end

always @(negedge ym1_cs_n or negedge ym2_cs_n or negedge saa_cs_n)
    selected_at = $realtime;

always @(negedge awr_n) begin
    wr_start = $realtime;
    strobes++;
    if (selected !== want_chip || want_chip == 0 || ad !== want_data || aa0 !== want_a0)
        $fatal(1, "write expected CS/A0/AD %b/%b/%h got %b/%b/%h",
               want_chip, want_a0, want_data, selected, aa0, ad);
    if (selected_at - captured_at < CLK_PERIOD || wr_start - selected_at != 2 * CLK_PERIOD)
        $fatal(1, "write setup AD=%t CS=%t WR=%t", captured_at, selected_at, wr_start);
end

always @(posedge awr_n) if (rst_n) begin
    wr_end = $realtime;
    if (wr_end - wr_start != 9 * CLK_PERIOD) $fatal(1, "wrong /WR width");
    #20;
    if (selected !== want_chip || ad !== want_data || aa0 !== want_a0)
        $fatal(1, "short hold after /WR");
end

// Catch changes between the two strobe edges, including when ZX starts
// a memory access before the peripheral has finished the write.
always @(ad, aa0, selected, awr_n, ard_n, zxwait_n, dut.ad_busy) begin
    #0.001;
    if (rst_n) begin
        if (ard_n !== 1 || zxwait_n !== 1'bz) $fatal(1, "unexpected /RD or /WAIT");
        if (dut.ad_busy) begin
            if (ad !== want_data || aa0 !== want_a0)
                $fatal(1, "unstable AD or A0 at %t", $time);
            if ((selected !== 0 || !awr_n) && selected !== want_chip)
                $fatal(1, "wrong or unstable chip select at %t", $time);
        end else if (ad !== 8'hzz || awr_n !== 1 || selected !== 0)
            $fatal(1, "AD not idle at %t", $time);
    end
end

task automatic write_ad(input [15:0] port, input [7:0] data, input [2:0] chip,
                        input a0, input bit masked = 0);
    integer expected;
    expected = strobes + (chip != 0);
    want_chip = chip;
    want_a0 = a0;
    want_data = data;
    zx_cycle(port, data, 1, masked, 1);
    if (captures != expected || strobes != expected || ad !== 8'hzz || awr_n !== 1)
        $fatal(1, "port %h data %h expected %0d writes, captures=%0d strobes=%0d AD=%h",
               port, data, expected, captures, strobes, ad);
    want_chip = 0;
endtask

// Place /WR 250 ps before and after each clk32 edge in every slot.
task automatic sweep_writes(input [15:0] port, input [2:0] chip, input a0);
    for (int speed = ZX_3M5; speed <= ZX_14_STRETCHED; speed++)
        for (int skew = -10; skew <= 10; skew += 10) begin
            zx_timing(speed, skew);
            for (int edge_no = 0; edge_no < 16; edge_no++)
                for (int side = -1; side <= 1; side += 2) begin
                    // Start from the middle of slot 0. Two extra clocks
                    // leave room to drive the address before the first edge.
                    do @(negedge clk32); while (dut.ad_slot !== 0);
                    #(2 * CLK_PERIOD - ZX_LEAD + edge_no * CLK_PERIOD / 2 + side * 0.250);
                    write_ad(port, 8'h40 + edge_no, chip, a0);
                end
        end
    zx_timing(ZX_14);
endtask
