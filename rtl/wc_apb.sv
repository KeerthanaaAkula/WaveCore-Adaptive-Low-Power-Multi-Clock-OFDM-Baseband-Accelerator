`timescale 1ns/1ps
// APB4 zero-wait register bank. PSTRB byte enables on writes.
// Control/config apply at next frame boundary; IRQ is sticky, W1C.
module wc_apb #(parameter int N=64)(
 input logic clk,rst_n,psel,penable,pwrite,
 input logic [7:0] paddr, input logic [31:0] pwdata, input logic [3:0] pstrb,
 output logic [31:0] prdata,output logic pready,pslverr,
 output logic enable,low_power,pilot_enable,qam16,output logic [7:0] cp_len,
 output logic bist_start,irq,
 input logic busy,frame_done,frame_error,bist_done,bist_fail,
 input logic [31:0] butterflies,fft_activity
);
 logic [31:0] ctrl,config_reg,ctrl_new,config_new,strobe_mask;
 logic [31:0] frames,cycles,errors;
 logic [3:0] irq_status;
 logic last_bist_fail,irq_enable;
 logic access,valid_addr,writeable,config_valid,bist_req;
 logic [3:0] w1c;
 function automatic logic [31:0] merge(input logic [31:0] oldv,newv,input logic [3:0] mask);
  for(int k=0;k<4;k++) merge[k*8+:8]=mask[k]?newv[k*8+:8]:oldv[k*8+:8];
 endfunction
 assign ctrl_new=merge(ctrl,pwdata,pstrb);
 assign config_new=merge(config_reg,pwdata,pstrb);
 assign strobe_mask={{8{pstrb[3]}},{8{pstrb[2]}},{8{pstrb[1]}},{8{pstrb[0]}}};
 assign access=psel&&penable&&rst_n;
 assign pready=rst_n;
 assign config_valid=(config_new[7:0]<=8'd32)&&((config_new&32'hfffffc00)==0);
 assign bist_req=paddr==8'h00 && pstrb[0] && pwdata[2];
 assign pslverr=access && (!valid_addr || (pwrite && (!writeable ||
    (paddr==8'h08 && !config_valid) || (bist_req && (busy || ctrl[0] || ctrl_new[0])))));
 assign enable=ctrl[0];assign low_power=ctrl[1];assign irq_enable=ctrl[3];
 assign cp_len=config_reg[7:0];assign pilot_enable=config_reg[8];assign qam16=config_reg[9];
 assign irq=rst_n && irq_enable && |irq_status;
 assign w1c=(access&&pwrite&&!pslverr&&paddr==8'h14)?4'(pwdata&strobe_mask):4'b0;
 always_comb begin
  prdata=0;valid_addr=1;writeable=0;
  case(paddr)
   8'h00: begin prdata=ctrl;writeable=1;end
   8'h04: prdata={26'b0,last_bist_fail,irq_status,busy};
   8'h08: begin prdata=config_reg;writeable=1;end
   8'h0c: prdata=frames;
   8'h10: prdata=cycles;
   8'h14: begin prdata={28'b0,irq_status};writeable=1;end
   8'h18: prdata=errors;
   8'h1c: prdata=butterflies;
   8'h20: prdata=fft_activity;
   8'h24: prdata=32'(N);
   default: valid_addr=0;
  endcase
 end
 always_ff @(posedge clk) begin
  if(!rst_n) begin ctrl<=32'h2;config_reg<=32'h110;frames<=0;cycles<=0;errors<=0;
    irq_status<=0;bist_start<=0;last_bist_fail<=0;
  end else begin
    bist_start<=0;
    irq_status<=(irq_status&~w1c)|{bist_fail,bist_done,frame_error,frame_done};
    if(frame_done)frames<=frames+1;
    if(busy)cycles<=cycles+1;
    if(frame_error||bist_fail)errors<=errors+1;
    if(bist_done)last_bist_fail<=bist_fail;
    if(access&&pwrite&&!pslverr) begin
      case(paddr)
       8'h00: begin ctrl<=ctrl_new&32'hb; if(bist_req)bist_start<=1;end
       8'h08: config_reg<=config_new;
       default: ;
      endcase
    end
  end
 end
endmodule
