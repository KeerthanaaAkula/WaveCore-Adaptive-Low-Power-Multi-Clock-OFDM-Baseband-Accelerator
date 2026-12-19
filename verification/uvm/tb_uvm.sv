`timescale 1ns/1ps
module tb_uvm #(parameter int N=64, parameter bit PIPELINED=0);
 import uvm_pkg::*;import wc_uvm_pkg::*;
 logic sample_clk=0,core_clk=0;
 always #10 sample_clk=~sample_clk;
 always #5 core_clk=~core_clk;
 wc_vif bus(sample_clk,core_clk);
 wavecore_top #(.N(N),.FIFO_AW(4),.PIPELINED(PIPELINED)) dut(
 .sample_clk(sample_clk),.core_clk(core_clk),.arst_n(bus.arst_n),
 .s_axis_tvalid(bus.s_axis_tvalid),.s_axis_tready(bus.s_axis_tready),.s_axis_tlast(bus.s_axis_tlast),.s_axis_tdata(bus.s_axis_tdata),
 .m_axis_tvalid(bus.m_axis_tvalid),.m_axis_tready(bus.m_axis_tready),.m_axis_tlast(bus.m_axis_tlast),.m_axis_tdata(bus.m_axis_tdata),.m_axis_tuser(bus.m_axis_tuser),
 .psel(bus.psel),.penable(bus.penable),.pwrite(bus.pwrite),.paddr(bus.paddr),.pwdata(bus.pwdata),.pstrb(bus.pstrb),
 .prdata(bus.prdata),.pready(bus.pready),.pslverr(bus.pslverr),.irq(bus.irq));
 wc_protocol_sva protocol(
 .sample_clk(sample_clk),.core_clk(core_clk),.arst_n(bus.arst_n),
 .s_axis_tvalid(bus.s_axis_tvalid),.s_axis_tready(bus.s_axis_tready),.s_axis_tlast(bus.s_axis_tlast),.s_axis_tdata(bus.s_axis_tdata),
 .m_axis_tvalid(bus.m_axis_tvalid),.m_axis_tready(bus.m_axis_tready),.m_axis_tlast(bus.m_axis_tlast),.m_axis_tdata(bus.m_axis_tdata),.m_axis_tuser(bus.m_axis_tuser),
 .psel(bus.psel),.penable(bus.penable),.pwrite(bus.pwrite),.paddr(bus.paddr),.pwdata(bus.pwdata),.pstrb(bus.pstrb),
 .pready(bus.pready),.pslverr(bus.pslverr));
 initial begin #47;bus.arst_n=1;end
 always @(negedge core_clk)bus.m_axis_tready=bus.arst_n && ($urandom_range(0,3)!=0);
 initial begin
  uvm_config_db#(virtual wc_vif)::set(null,"*","vif",bus);
  run_test("wc_ofdm_test");
 end
 initial begin #200000000;$fatal(1,"UVM global timeout");end
endmodule
