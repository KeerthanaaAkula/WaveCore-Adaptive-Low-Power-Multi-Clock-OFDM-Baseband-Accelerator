`timescale 1ns/1ps
// Asynchronous assertion, independent synchronous release in each clock domain.
module wc_reset(input logic clk, input logic arst_n, output logic rst_n);
  (* ASYNC_REG = "TRUE" *) logic [1:0] sync_ff;
  always_ff @(posedge clk or negedge arst_n)
    if (!arst_n) sync_ff <= '0;
    else sync_ff <= {sync_ff[0],1'b1};
  assign rst_n = sync_ff[1];
endmodule
