`timescale 1ns/1ps
// Single-write/single-read dual-clock block RAM. Depth is 2**AW (AW >= 2).
// Global reset must reach both domains; unilateral reset is not supported.
module wc_async_fifo #(parameter int AW=6, WIDTH=33)(
 input logic wclk, wrst_n, wvalid, output logic wready,
 input logic [WIDTH-1:0] wdata,
 input logic rclk, rrst_n, output logic rvalid, input logic rready,
 output logic [WIDTH-1:0] rdata
);
 localparam int DEPTH=1<<AW;
 (* ram_style="block" *) logic [WIDTH-1:0] mem [0:DEPTH-1];
 logic [AW:0] wbin,wgray,rbin,rgray,wnext,wgnext,rnext,rgnext;
 (* ASYNC_REG="TRUE" *) logic [AW:0] rgray_w1,rgray_w2,wgray_r1,wgray_r2;
 logic full,output_valid,read_slot_open,fetch;
 assign wready=wrst_n && !full;
 assign rvalid=rrst_n && output_valid;
 assign wnext=wbin+{{AW{1'b0}},(wvalid&&wready)};
 assign rnext=rbin+{{AW{1'b0}},(rvalid&&rready)};
 assign wgnext=(wnext>>1)^wnext;
 assign rgnext=(rnext>>1)^rnext;
 // The synchronous RAM read is the output slot. Refill it when empty or
 // when its current word transfers, so a nonempty FIFO can deliver a word
 // on every read clock. Only a transfer releases a RAM address to the writer.
 assign read_slot_open=!output_valid || rready;
 assign fetch=rrst_n && read_slot_open && (rgnext!=wgray_r2);
 always_ff @(posedge wclk) if(wvalid&&wready) mem[wbin[AW-1:0]]<=wdata;
 always_ff @(posedge rclk) if(fetch) rdata<=mem[rnext[AW-1:0]];
 always_ff @(posedge wclk or negedge wrst_n)
   if(!wrst_n) begin wbin<='0; wgray<='0; full<=1'b0; rgray_w1<='0; rgray_w2<='0; end
   else begin
     wbin<=wnext; wgray<=wgnext;
     rgray_w1<=rgray; rgray_w2<=rgray_w1;
     full<=(wgnext=={~rgray_w2[AW:AW-1],rgray_w2[AW-2:0]});
   end
 always_ff @(posedge rclk or negedge rrst_n)
   if(!rrst_n) begin rbin<='0; rgray<='0; output_valid<=1'b0; wgray_r1<='0; wgray_r2<='0; end
   else begin
     rbin<=rnext; rgray<=rgnext;
     wgray_r1<=wgray; wgray_r2<=wgray_r1;
     if (read_slot_open) output_valid<=fetch;
   end
endmodule
