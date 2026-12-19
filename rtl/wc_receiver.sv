`timescale 1ns/1ps
// Frame-aligned baseband receiver. DC & pilot bin 1 excluded from output.
// Malformed frames are discarded, never partially emitted. A missing TLAST
// drains through the next TLAST before accepting another frame.
module wc_receiver #(parameter int N=64, L=$clog2(N), parameter bit PIPELINED=0)(
 input logic clk,rst_n,
 input logic enable,low_power,pilot_enable,qam16,input logic [7:0] cp_len,
 input logic bist_start,
 input logic in_valid, input logic [31:0] in_data, input logic in_last, output logic in_ready,
 output logic out_valid, input logic out_ready, output logic [31:0] out_data,
 output logic [11:0] out_user, output logic out_last,
 output logic busy, frame_done, frame_error,bist_done,bist_fail,
 output logic [31:0] butterflies,
 output logic [31:0] fft_activity
);
 typedef enum logic [3:0] {IDLE,FILL,DROP,START,WAIT_FFT,PILOT,OUTPUT,
                             BIST_FILL,BIST_CHECK} state_t;
 state_t state;
 logic [8:0] pos; logic [7:0] cp_reg;
 logic lp_reg,pilot_reg,qam_reg,bist_reg;
 logic [L-1:0] bin;
 logic [8:0] total;
 logic load_we,fft_start,fft_done,arithmetic_enable;
 logic signed [15:0] load_i,load_q,raw_i,raw_q,pilot_i,pilot_q,correct_i,correct_q;
 logic [L-1:0] load_index,read_index;
 logic signed [31:0] ci0,ci1,cq0,cq1;
 logic signed [32:0] ci,cq;
 logic mismatch,bist_bad;
 function automatic logic signed [15:0] sat16(input logic signed [32:0] x);
   if(x>33'sd32767) sat16=16'sh7fff;
   else if(x< -33'sd32768) sat16=16'sh8000;
   else sat16=x[15:0];
 endfunction
 function automatic logic outer(input logic signed [15:0] v);
   outer=(v>=16'sd512 || v<=-16'sd512);
 endfunction
 assign busy=(state!=IDLE);
 assign total=9'(N)+{1'b0,cp_reg};
 assign in_ready=rst_n && ((state==FILL)||(state==DROP));
 assign load_we=(state==BIST_FILL)||(state==FILL && in_valid && in_ready && pos>={1'b0,cp_reg});
 assign load_index=(state==BIST_FILL)?pos[L-1:0]:L'(pos-{1'b0,cp_reg});
 assign load_i=(state==BIST_FILL)?((pos==0)?16'sd16384:16'sd0):$signed(in_data[15:0]);
 assign load_q=(state==BIST_FILL)?16'sd0:$signed(in_data[31:16]);
 assign fft_start=(state==START);
 assign read_index=(state==PILOT)?L'(1):bin;
 wc_fft #(.N(N),.PIPELINED(PIPELINED)) fft(.clk(clk),.rst_n(rst_n),.load_we(load_we),.load_index(load_index),
   .load_i(load_i),.load_q(load_q),.start(fft_start),.low_power(lp_reg),.busy(),.done(fft_done),
   .read_index(read_index),.read_i(raw_i),.read_q(raw_q),.butterfly_count(butterflies),.arithmetic_enable(arithmetic_enable));
 // Pilot is a known real bin of magnitude 1024 in the normalized FFT output.
 // Multiplication by conj(pilot)/1024 compensates common phase. No separate
 // amplitude normalization/channel equalizer; weak pilot explicitly flagged.
 always_comb begin
   ci0=0;ci1=0;cq0=0;cq1=0;
   if(!lp_reg || (state==OUTPUT && pilot_reg)) begin
     ci0=raw_i*pilot_i;ci1=raw_q*pilot_q;
     cq0=raw_q*pilot_i;cq1=raw_i*pilot_q;
   end
   ci=($signed({ci0[31],ci0})+$signed({ci1[31],ci1})+33'sd512)>>>10;
   cq=($signed({cq0[31],cq0})-$signed({cq1[31],cq1})+33'sd512)>>>10;
   correct_i=pilot_reg?sat16(ci):raw_i;
   correct_q=pilot_reg?sat16(cq):raw_q;
 end
 assign out_valid=rst_n && state==OUTPUT;
 assign out_last=out_valid && bin==L'(N-1);
 assign out_data={correct_q,correct_i};
 assign out_user={8'(bin),qam_reg ? {correct_i[15],outer(correct_i),correct_q[15],outer(correct_q)} :
                                    {2'b00,correct_i[15],correct_q[15]}};
 assign mismatch=(raw_i!=16'(16384/N))||(raw_q!=0);
 // Operand-capture enable activity proxy (not a power estimate). Counts
 // core clock cycles on which the FFT operand registers are enabled.
 always_ff @(posedge clk)
   if(!rst_n) fft_activity<=0;
   else if(arithmetic_enable) fft_activity<=fft_activity+1;
 always_ff @(posedge clk) begin
  if(!rst_n) begin
   state<=IDLE;pos<=0;cp_reg<=0;lp_reg<=1;pilot_reg<=0;qam_reg<=0;bist_reg<=0;
   bin<=0;pilot_i<=0;pilot_q<=0;frame_done<=0;frame_error<=0;bist_done<=0;bist_fail<=0;bist_bad<=0;
  end else begin
   frame_done<=0;frame_error<=0;bist_done<=0;bist_fail<=0;
   case(state)
    IDLE: begin
     pos<=0;lp_reg<=low_power;bist_reg<=0;
     if(bist_start) begin bist_reg<=1;pilot_reg<=0;bist_bad<=0;state<=BIST_FILL;end
     else if(enable && in_valid) begin cp_reg<=cp_len;pilot_reg<=pilot_enable;qam_reg<=qam16;state<=FILL;end
    end
    FILL: if(in_valid&&in_ready) begin
      if(in_last && pos!=total-1) begin frame_error<=1;state<=IDLE;end
      else if(pos==total-1) begin
        if(in_last) state<=START;
        else begin frame_error<=1;state<=DROP;end
      end else pos<=pos+1;
    end
    DROP: if(in_valid&&in_ready&&in_last) state<=IDLE;
    BIST_FILL: if(pos==9'(N-1)) state<=START; else pos<=pos+1;
    START: state<=WAIT_FFT;
    WAIT_FFT: if(fft_done) begin
       if(bist_reg) begin bin<=0;state<=BIST_CHECK;end
       else state<=PILOT;
    end
    PILOT: begin
      pilot_i<=raw_i;pilot_q<=raw_q;bin<=L'(2);
      if(pilot_reg && raw_i<16'sd128 && raw_i>-16'sd128 && raw_q<16'sd128 && raw_q>-16'sd128)
        begin frame_error<=1;state<=IDLE;end
      else state<=OUTPUT;
    end
    OUTPUT: if(out_valid&&out_ready) begin
      if(bin==L'(N-1)) begin frame_done<=1;state<=IDLE;end
      else bin<=bin+1;
    end
    BIST_CHECK: begin
      if(mismatch) bist_bad<=1;
      if(bin==L'(N-1)) begin bist_done<=1;bist_fail<=bist_bad||mismatch;state<=IDLE;end
      else bin<=bin+1;
    end
    default: state<=IDLE;
   endcase
  end
 end
endmodule
