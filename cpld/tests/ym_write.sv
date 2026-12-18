`timescale 1ns/1ps
module ym_write;
`include "common.svh"
`include "ad_write.svh"

reg [2:0] chip = 3'b001;
reg fm = 0, read_data = 1;
task automatic check_config;
    if ({fm1_ena, fm2_ena} !== {2{fm}} || aa0 !== read_data)
        $fatal(1, "YM configuration got FM=%b%b A0=%b", fm1_ena, fm2_ena, aa0);
endtask

initial begin
    reset();
    // Address writes EF/F0 straddle the command boundary. Data writes
    // must reach the selected chip even when the value looks like a command.
    for (int data = 0; data < 256; data++) begin
        if (data >= 'hf0) begin
            chip = data[0] ? YM_FF : YM_FE;
            fm = data[2] ? 1'b0 : 1'bz;
            read_data = data[1];
        end
        write_ad('hfffd, data, data < 'hf0 ? chip : 0, 0);
        check_config();
        write_ad('hbffd, data, chip, 1);
        check_config();
        write_ad('hdffd, data, data < 'hf0 ? chip : 0, 0);
        check_config();
    end
    write_ad('hdffd, 'hf2, 0, 0);
    sweep_writes('hfffd, YM_FE, 0);
    sweep_writes('hbffd, YM_FE, 1);
    write_ad('hfffd, 'hf3, 0, 0);
    sweep_writes('hfffd, YM_FF, 0);
    sweep_writes('hbffd, YM_FF, 1);

    // ZX Evolution may mask /IORQ for both YM ports.
    write_ad('hfffd, 'hf2, 0, 0, 1);
    write_ad('hbffd, 'h56, YM_FE, 1, 1);

    cfg[0] = 0;
    reset();
    write_ad('hfffd, 'h12, 0, 0);
    write_ad('hbffd, 'h34, 0, 0);
    $finish(0);
end
endmodule
