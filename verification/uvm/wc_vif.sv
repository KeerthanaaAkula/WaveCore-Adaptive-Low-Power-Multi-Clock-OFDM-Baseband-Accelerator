`timescale 1ns/1ps
interface wc_vif(input logic sample_clk,core_clk);
 logic arst_n=0;
 logic [31:0] s_axis_tdata=0,m_axis_tdata,pwdata=0,prdata;
 logic [11:0] m_axis_tuser;
 logic s_axis_tvalid=0,s_axis_tlast=0,s_axis_tready,m_axis_tvalid,m_axis_tlast,m_axis_tready=0;
 logic psel=0,penable=0,pwrite=0,pready,pslverr,irq;
 logic [7:0] paddr=0;logic [3:0] pstrb=4'hf;
endinterface
