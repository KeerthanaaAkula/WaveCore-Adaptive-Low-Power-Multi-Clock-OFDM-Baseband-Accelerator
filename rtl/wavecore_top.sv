`timescale 1ns/1ps
module wavecore_top #(parameter int N=64, FIFO_AW=6, parameter bit PIPELINED=0)(
 input logic sample_clk,core_clk,arst_n,
 input logic [31:0] s_axis_tdata,input logic s_axis_tvalid,s_axis_tlast,
 output logic s_axis_tready,
 output logic [31:0] m_axis_tdata,output logic [11:0] m_axis_tuser,
 output logic m_axis_tvalid,m_axis_tlast,input logic m_axis_tready,
 input logic psel,penable,pwrite,input logic [7:0] paddr,
 input logic [31:0] pwdata,input logic [3:0] pstrb,
 output logic [31:0] prdata,output logic pready,pslverr,irq
);
 logic srst_n,crst_n;
 logic fifo_valid,fifo_ready;
 logic [32:0] fifo_data;
 logic enable,low_power,pilot_enable,qam16,bist_start;
 logic [7:0] cp_len;
 logic busy,frame_done,frame_error,bist_done,bist_fail;
 logic [31:0] butterflies,fft_activity;
 wc_reset sample_reset(.clk(sample_clk),.arst_n(arst_n),.rst_n(srst_n));
 wc_reset core_reset(.clk(core_clk),.arst_n(arst_n),.rst_n(crst_n));
 wc_async_fifo #(.AW(FIFO_AW),.WIDTH(33)) ingress(
 .wclk(sample_clk),.wrst_n(srst_n),.wvalid(s_axis_tvalid),.wready(s_axis_tready),.wdata({s_axis_tlast,s_axis_tdata}),
 .rclk(core_clk),.rrst_n(crst_n),.rvalid(fifo_valid),.rready(fifo_ready),.rdata(fifo_data));
 wc_receiver #(.N(N),.PIPELINED(PIPELINED)) rx(.clk(core_clk),.rst_n(crst_n),.enable(enable),.low_power(low_power),
 .pilot_enable(pilot_enable),.qam16(qam16),.cp_len(cp_len),.bist_start(bist_start),
 .in_valid(fifo_valid),.in_data(fifo_data[31:0]),.in_last(fifo_data[32]),.in_ready(fifo_ready),
 .out_valid(m_axis_tvalid),.out_ready(m_axis_tready),.out_data(m_axis_tdata),.out_user(m_axis_tuser),
 .out_last(m_axis_tlast),.busy(busy),.frame_done(frame_done),.frame_error(frame_error),
 .bist_done(bist_done),.bist_fail(bist_fail),.butterflies(butterflies),.fft_activity(fft_activity));
 wc_apb #(.N(N)) apb(.clk(core_clk),.rst_n(crst_n),.psel(psel),.penable(penable),.pwrite(pwrite),
 .paddr(paddr),.pwdata(pwdata),.pstrb(pstrb),.prdata(prdata),.pready(pready),.pslverr(pslverr),
 .enable(enable),.low_power(low_power),.pilot_enable(pilot_enable),.qam16(qam16),.cp_len(cp_len),
 .bist_start(bist_start),.irq(irq),.busy(busy),.frame_done(frame_done),.frame_error(frame_error),
 .bist_done(bist_done),.bist_fail(bist_fail),.butterflies(butterflies),.fft_activity(fft_activity));
endmodule
