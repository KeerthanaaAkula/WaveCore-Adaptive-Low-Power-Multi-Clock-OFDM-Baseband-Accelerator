`timescale 1ns/1ps
module tb_testability;
 logic clk=0,rst_n=0,scan_en=0,scan_in=0,scan_out,start=0,inject_fault=0,busy,done,fail;
 logic [7:0] functional_d=8'hA5,q;
 always #5 clk=~clk;
 wc_scan_demo scan(.*);
 wc_scratch_mbist mem(.*);
 initial begin
  repeat(3)@(negedge clk);rst_n=1;
  @(negedge clk);if(q!==8'hA5)$fatal(1,"parallel capture");
  scan_en=1;for(int i=7;i>=0;i--)begin
   scan_in=0;@(posedge clk);if(scan_out!==functional_d[i])$fatal(1,"scan serial mismatch");@(negedge clk);
  end
  if(q!==0)$fatal(1,"scan shift");
  scan_en=0;start=1;@(negedge clk);start=0;wait(done);@(negedge clk);if(fail)$fatal(1,"clean scratch BIST");
  inject_fault=1;start=1;@(negedge clk);start=0;wait(done);@(negedge clk);if(!fail)$fatal(1,"fault missed");
  $display("PASS standalone scan chain and scratch-memory test clean/fault-injected");$finish;
 end
 initial begin #50000;$fatal(1,"timeout");end
endmodule
