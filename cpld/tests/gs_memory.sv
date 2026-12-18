`timescale 1ns/1ps
module gs_memory;
`include "common.svh"

// Selection bits are ROM, RAM4, RAM3, RAM2, RAM1.
wire [4:0] cs = ~{grom_n, gram_n};
reg [63:0] seen = 0;

task automatic window(input [15:0] addr, input [4:0] expected, input [3:0] bank);
    ga = addr;
    #5;
    if (cs !== 0) $fatal(1, "memory selected with MREQ inactive at %h", addr);
    gmreq_n = 0;
    #5;
    if (cs !== expected || gma !== bank)
        $fatal(1, "page %h addr %h expected %b/%h got %b/%h",
               dut.gs_page, addr, expected, bank, cs, gma);
    gmreq_n = 1;
    #5;
    if (cs !== 0) $fatal(1, "memory still selected at %h", addr);
endtask

initial begin
    reset();
    for (int code = 0; code < 256; code++) begin
        int page, chip;
        reg [4:0] upper;
        gs_write(0, code);
        page = code % 128;
        // Banks 32 and 64 replace the otherwise inaccessible RAM banks
        // behind ROM. Codes 65..127 repeat the upper window mapping.
        chip = (page / 16) % 4;
        case (page)
            32, 96: chip = 0;
            64:     chip = 2;
        endcase
        upper = page == 0 ? 5'b10000 : (1 << chip);
        window('h0000, 5'b10000, 1);
        window('h3fff, 5'b10000, 1);
        window('h4000, 5'b00001, 1);
        window('h7fff, 5'b00001, 1);
        window('h8000, upper, page[3:0]);
        window('hffff, upper, page[3:0]);

        if (code >= 1 && code <= 64) begin
            if (seen[chip * 16 + gma]) $fatal(1, "page %0d aliases another page", code);
            seen[chip * 16 + gma] = 1;
            if (code == 32 && seen !== 64'hffffffff) $fatal(1, "incomplete 1 MiB map");
            if (code == 64 && !(&seen)) $fatal(1, "incomplete 2 MiB map");
        end
    end
    reset();
    window('h8000, 5'b10000, 0);
    $finish(0);
end
endmodule
