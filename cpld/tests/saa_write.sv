`timescale 1ns/1ps
module saa_write;
`include "common.svh"
`include "ad_write.svh"

initial begin
    reset();
    write_ad('hfffd, 'hf7, 0, 0);
    sweep_writes('h01ff, SAA, 1);
    sweep_writes('h00ff, SAA, 0);
    for (int data = 0; data < 256; data++) begin
        write_ad('hffff, data, SAA, 1);
        write_ad('hfeff, ~data, SAA, 0);
    end

    write_ad('h01ff, 'h12, SAA, 1, 1);
    write_ad('h00ff, 'haa, SAA, 0, 1);

    cfg[1] = 0;
    reset();
    write_ad('h01ff, 'h12, 0, 0);
    write_ad('h00ff, 'haa, 0, 0);
    $finish(0);
end
endmodule
