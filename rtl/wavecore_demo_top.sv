`timescale 1ns/1ps
// Board-neutral known-answer streaming demo. Both domains use the same board
// clock; it does NOT demonstrate physically asynchronous board clocks.
// Active-high LED[0]=PASS, LED[1]=FAIL, LED[2]=RUNNING, LED[3]=heartbeat.
module wavecore_demo_top #(parameter int N=64, parameter bit PIPELINED=0)
 (input logic clk,arst_n,output logic [3:0] led);
 localparam int L=$clog2(N);
 logic rst_n;wc_reset demo_reset(.clk(clk),.arst_n(arst_n),.rst_n(rst_n));
 typedef enum logic [3:0]{CFG_SETUP,CFG_ACCESS,CTRL_SETUP,CTRL_ACCESS,STREAM,WAIT_RESULT,PASS,FAIL} st_t;
 st_t state;
 logic [L-1:0] in_idx,out_idx;
 logic [31:0] sdata,mdata,expected,prdata,pwdata;
 logic [11:0] muser,expected_user;
 logic svalid,sready,mlast,mvalid,psel,penable,pready,pslverr,irq;
 logic [7:0] paddr;
 logic [27:0] heartbeat;logic [19:0] watchdog;
 if(N==128) begin : g_rom128
   wc_demo_rom128 rom(.in_index(in_idx),.out_index(out_idx),.sample_data(sdata),.expected_data(expected),.expected_user(expected_user));
 end else begin : g_rom64
   wc_demo_rom rom(.in_index(in_idx),.out_index(out_idx),.sample_data(sdata),.expected_data(expected),.expected_user(expected_user));
 end
 assign psel=(state==CFG_SETUP||state==CFG_ACCESS||state==CTRL_SETUP||state==CTRL_ACCESS);
 assign penable=(state==CFG_ACCESS||state==CTRL_ACCESS);
 assign paddr=(state==CFG_SETUP||state==CFG_ACCESS)?8'h08:8'h00;
 assign pwdata=(state==CFG_SETUP||state==CFG_ACCESS)?32'h0:32'h3;
 assign svalid=(state==STREAM);
 assign led={heartbeat[24],(state!=PASS&&state!=FAIL),state==FAIL,state==PASS};
 wavecore_top #(.N(N),.FIFO_AW(6),.PIPELINED(PIPELINED)) dut(.sample_clk(clk),.core_clk(clk),.arst_n(arst_n),
  .s_axis_tdata(sdata),.s_axis_tvalid(svalid),.s_axis_tlast(in_idx==L'(N-1)),.s_axis_tready(sready),
  .m_axis_tdata(mdata),.m_axis_tuser(muser),.m_axis_tvalid(mvalid),.m_axis_tlast(mlast),.m_axis_tready(1'b1),
  .psel(psel),.penable(penable),.pwrite(1'b1),.paddr(paddr),.pwdata(pwdata),.pstrb(4'hf),
  .prdata(prdata),.pready(pready),.pslverr(pslverr),.irq(irq));
 always_ff @(posedge clk)begin
   if(!rst_n)begin state<=CFG_SETUP;in_idx<=0;out_idx<=0;heartbeat<=0;watchdog<=0;end
   else begin
    heartbeat<=heartbeat+1;watchdog<=watchdog+1;
    case(state)
     CFG_SETUP:state<=CFG_ACCESS;
     CFG_ACCESS:if(pready)state<=pslverr?FAIL:CTRL_SETUP;
     CTRL_SETUP:state<=CTRL_ACCESS;
     CTRL_ACCESS:if(pready)state<=pslverr?FAIL:STREAM;
     STREAM:if(svalid&&sready)begin if(in_idx==L'(N-1))state<=WAIT_RESULT;else in_idx<=in_idx+1;end
     WAIT_RESULT:if(mvalid)begin
       if(mdata!==expected || muser!==expected_user || mlast!==(out_idx==L'(N-3)))state<=FAIL;
       else if(out_idx==L'(N-3))state<=PASS;else out_idx<=out_idx+1;
     end
     PASS:state<=PASS;FAIL:state<=FAIL;default:state<=FAIL;
    endcase
    if(watchdog==20'hfffff && state!=PASS && state!=FAIL)state<=FAIL;
   end
 end
endmodule
