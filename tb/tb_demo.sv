`timescale 1ns/1ps
module tb_demo;
 logic clk=0,arst_n=0;logic [3:0] led;
 always #5 clk=~clk;
 wavecore_demo_top dut(.*);
 initial begin
  #38;arst_n=1;
  wait(led[0]||led[1]);if(!led[0]||led[1])$fatal(1,"demo failed");
  $display("PASS board-neutral ROM-to-FFT-to-scoreboard LED demo in RTL simulation");
  #70;arst_n=0;#40;arst_n=1;
  wait(led[0]||led[1]);if(!led[0]||led[1])$fatal(1,"demo restart failed");
  $finish;
 end
 initial begin #100000;$fatal(1,"demo timeout");end
endmodule
