`timescale 1ns/1ps
module tb_fifo;
 logic wclk=0,rclk=0,wrst_n=0,rrst_n=0,wvalid=0,rready=0,wready,rvalid;
 logic [32:0] wdata=0,rdata;
 always #3 wclk=~wclk;always #7 rclk=~rclk;
 localparam int AW=3, DEPTH=2**AW;
`ifdef WC_FIFO_NETLIST
 wc_async_fifo dut(.*);
`else
 wc_async_fifo #(.AW(AW),.WIDTH(33)) dut(.*);
`endif
 int written=0,read_count=0,wstall=0,empty_seen=0;
 logic [32:0] hold_data; logic held=0;
 logic allow_read=0;
 function automatic logic [32:0] payload(input int seq);
   return {(seq%11)==10, (32'(seq)*32'h9e3779b9)^32'hc4515ed1};
 endfunction
 // Fill the RAM while its first word is held at the read interface. Then
 // repeatedly wrap the pointers under bursty reader backpressure.
 always @(negedge wclk)if(wrst_n)begin
    wdata=payload(written);
    wvalid=(written<3000);
 end
 always @(posedge wclk)if(wrst_n)begin
   if(wvalid&&wready)written++;
   if(wvalid&&!wready)wstall++;
 end
 always @(negedge rclk)if(rrst_n)rready=allow_read && ($time%109<73);
 always @(posedge rclk)if(rrst_n)begin
   if(held && (!rvalid || rdata!==hold_data))$fatal(1,"FIFO output not stable");
   held<=rvalid&&!rready;hold_data<=rdata;
   if(!rvalid)empty_seen++;
   if(rvalid&&rready)begin
     if(rdata!==payload(read_count))$fatal(1,"FIFO mismatch at %0d",read_count);
     read_count++;
     if(read_count==3000)begin
       if(written!=3000 || wstall==0 || empty_seen==0)$fatal(1,"FIFO test did not exercise full and empty");
       $display("PASS async FIFO ordered=%0d capacity=%0d write_stalls=%0d empty_cycles=%0d",read_count,DEPTH,wstall,empty_seen);$finish;
     end
   end
 end
 initial begin
`ifdef WC_FIFO_NETLIST
   // The UNISIM global startup reset is active for the first 100 ns.
   #100;
`endif
   #41;wrst_n=1;#14;rrst_n=1;
   #90;
   if(written!=DEPTH || wready || !rvalid || rdata!==payload(0))
     $fatal(1,"FIFO must hold exactly %0d beats including its stalled output",DEPTH);
   allow_read=1;
 end
 initial begin #2000000;$fatal(1,"timeout");end
endmodule
