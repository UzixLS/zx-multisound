`timescale 1ns/1ps
module gs_matrix;
`include "common.svh"

// Isolate the flag update logic. gs_flags exercises the actual bus strobes.
reg write_done, read_done, sent, ack;
reg [1:0] expected;
initial begin
    reset();
    force dut.gs_write_done = write_done;
    force dut.gs_read_done = read_done;
    force dut.gs_cmd_sent = sent;
    force dut.gs_cmd_ack = ack;

    for (int prior = 0; prior < 4; prior++)
        for (int events = 0; events < 16; events++)
            for (int diag = 0; diag < 5; diag++) begin
                @(negedge clk32);
                {write_done, read_done, sent, ack} = events;
                dut.gs_flag_data = prior[1];
                dut.gs_flag_cmd = prior[0];
                // No diagnostic access, or set/clear via 0A or 0B.
                dut.gioreq = diag != 0;
                dut.gioreq_prev = 0;
                ga = diag <= 2 ? 10 : 11;
                dut.gs_reg00[0] = !diag[0];
                dut.vol3[5] = diag[0];

                expected = prior;
                case ({write_done, read_done})
                    2'b00: if (diag == 1 || diag == 2) expected[1] = diag[0];
                    2'b01: expected[1] = 0;
                    2'b10: expected[1] = 1;
                endcase
                case ({sent, ack})
                    2'b00: if (diag == 3 || diag == 4) expected[0] = diag[0];
                    2'b01: expected[0] = 0;
                    2'b10: expected[0] = 1;
                endcase
                @(posedge clk32);
                #1;
                if (flags !== expected)
                    $fatal(1, "prior=%b events=%b diag=%0d expected %b got %b",
                           prior[1:0], events[3:0], diag, expected, flags);
            end
    $finish(0);
end
endmodule
