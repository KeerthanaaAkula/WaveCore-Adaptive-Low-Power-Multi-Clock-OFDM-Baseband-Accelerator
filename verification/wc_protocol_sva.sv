`timescale 1ns/1ps
// Bind-free protocol checks, reusable by procedural and UVM benches.
module wc_protocol_sva(
 input logic sample_clk,core_clk,arst_n,
 input logic s_axis_tvalid,s_axis_tready,s_axis_tlast,input logic [31:0] s_axis_tdata,
 input logic m_axis_tvalid,m_axis_tready,m_axis_tlast,input logic [31:0] m_axis_tdata,input logic [11:0] m_axis_tuser,
 input logic psel,penable,pwrite,pready,pslverr,input logic [7:0] paddr,input logic [31:0] pwdata,input logic [3:0] pstrb
);
  assert property (@(posedge sample_clk) disable iff(!arst_n)
    s_axis_tvalid && !s_axis_tready |=> s_axis_tvalid && $stable({s_axis_tdata,s_axis_tlast}))
     else $fatal(1,"input AXIS stalled payload violated");
  assert property (@(posedge core_clk) disable iff(!arst_n)
    m_axis_tvalid && !m_axis_tready |=> m_axis_tvalid && $stable({m_axis_tdata,m_axis_tuser,m_axis_tlast}))
     else $fatal(1,"output AXIS stalled payload violated");
  assert property (@(posedge core_clk) disable iff(!arst_n)
    m_axis_tlast |-> m_axis_tvalid) else $fatal(1,"TLAST without TVALID");
  assert property (@(posedge core_clk) disable iff(!arst_n)
    psel&&!penable |=> psel&&penable&&$stable({paddr,pwrite,pwdata,pstrb}))
    else $fatal(1,"APB setup/access violated");
  assert property (@(posedge core_clk) disable iff(!arst_n)
    psel&&penable&&!pready |=> psel&&penable&&$stable({paddr,pwrite,pwdata,pstrb}))
    else $fatal(1,"APB stalled transaction violated");
  assert property (@(posedge core_clk) disable iff(!arst_n)
    pslverr |-> psel&&penable&&pready) else $fatal(1,"APB error outside transfer");
endmodule
