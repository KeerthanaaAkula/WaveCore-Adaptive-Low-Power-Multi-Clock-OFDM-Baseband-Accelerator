`timescale 1ns/1ps
module tb_pynq_z2;
 logic sysclk=0,btn0=1;
 wire [3:0] led;
 always #4 sysclk=~sysclk;
 wavecore_pynq_z2_top dut(.*);
 task automatic check_demo;
   time first_edge;
   wait(dut.locked===1'b1);
   @(posedge dut.core_clk); first_edge=$time;
   repeat(10) @(posedge dut.core_clk);
   if($time-first_edge!=100) $fatal(1,"100 MHz MMCM output period mismatch");
   wait(led[0]===1'b1 || led[1]===1'b1);
   if(led[1]!==1'b0 || led[2]!==1'b0) $fatal(1,"128-point LED demo failed");
 endtask
 initial begin
   #250; btn0=0;
   check_demo();
   #17; btn0=1; #200;
   if(dut.locked!==1'b0) $fatal(1,"BTN0 did not reset the clock manager");
   btn0=0;
   check_demo();
   $display("PASS PYNQ-Z2 UNISIM 125-to-100 MHz, 128-point golden LED result and BTN0 restart");
   $finish;
 end
 initial begin #2000000;$fatal(1,"PYNQ-Z2 demo timed out");end
endmodule
