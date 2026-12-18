`timescale 1ns/1ps
module config_ports;
`include "common.svh"
`include "ad_write.svh"

task automatic fetch(input [15:0] pc);
    zxa = pc;
    zxm1_n = 0;
    zxmreq_n = 0;
    zxrd_n = 0;
    #140;
    zxrd_n = 1;
    zxmreq_n = 1;
    zxm1_n = 1;
    #100;
endtask

initial begin
    reset();
    // Only the most recent opcode fetch sets the ROM lock.
    fetch('h3fff);
    zx_write('hfe, 'h10);
    if (beeper !== 1) $fatal(1, "beeper disabled after ROM fetch");
    write_ad('h01ff, 'h12, 0, 0);
    zx_write('h800f, 'ha5);
    if (samples !== 0) $fatal(1, "SounDrive enabled after ROM fetch");
    write_ad('hfffd, 'h13, 3'b001, 0);
    fetch('h4000);
    write_ad('h01ff, 'h12, SAA, 1);
    zx_write('h800f, 'ha5);
    if (samples !== 32'ha5) $fatal(1, "SounDrive disabled after RAM fetch");
    $finish(0);
end
endmodule
