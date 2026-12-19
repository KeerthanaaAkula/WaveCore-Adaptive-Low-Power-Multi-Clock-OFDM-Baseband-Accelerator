`timescale 1ns/1ps
// Standalone PL-only demo. The ROM producer and receiver share the 100 MHz clock.
module wavecore_pynq_z2_top(input wire sysclk, btn0, output wire [3:0] led);
 wire refclk, feedback, feedback_buffered, core_unbuffered, core_clk, locked;
 IBUF ref_input (.I(sysclk),.O(refclk));
 MMCME2_BASE #(.CLKIN1_PERIOD(8.000),.DIVCLK_DIVIDE(1),
               .CLKFBOUT_MULT_F(8.000),.CLKOUT0_DIVIDE_F(10.000)) mmcm (
   .CLKIN1(refclk),.CLKFBIN(feedback_buffered),.CLKFBOUT(feedback),
   .CLKOUT0(core_unbuffered),.LOCKED(locked),.PWRDWN(1'b0),.RST(btn0));
 BUFG feedback_buf (.I(feedback),.O(feedback_buffered));
 BUFG core_buf (.I(core_unbuffered),.O(core_clk));
 // Assertion is asynchronous. Each existing wc_reset synchronizes release.
 wavecore_demo_top #(.N(128),.PIPELINED(1)) demo (
   .clk(core_clk),.arst_n(locked && !btn0),.led(led));
endmodule
