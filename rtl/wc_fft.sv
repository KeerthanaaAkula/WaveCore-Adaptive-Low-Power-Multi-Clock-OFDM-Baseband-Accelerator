`timescale 1ns/1ps
// In-place radix-2 DIT. Bit-reversed writes, natural-order reads.
// Each butterfly executes READ then WRITE. Scaling by 1/2 per stage.
// N is compile-time 64 or 128; no live reconfiguration of the memory geometry.
module wc_fft #(parameter int N=64, L=$clog2(N), parameter bit PIPELINED=0)(
 input logic clk, rst_n,
 input logic load_we, input logic [L-1:0] load_index,
 input logic signed [15:0] load_i, load_q,
 input logic start, low_power,
 output logic busy, done,
 input logic [L-1:0] read_index,
 output logic signed [15:0] read_i,read_q,
 output logic [31:0] butterfly_count, output logic arithmetic_enable
);
 typedef enum logic [1:0] {IDLE,READ,WRITE,ROTATE} state_t;
 state_t state;
 // Parity banking: every radix-2 butterfly pairs addresses that differ in
 // exactly one bit, so XOR parity always selects opposite banks. Each bank
 // has one write port and one asynchronous read port; no multiwrite array.
 logic [31:0] bank0[0:N/2-1],bank1[0:N/2-1];
 logic bank_a,load_bank,read_bank;
 logic [L-1:0] load_rev;
 logic [L-2:0] raddr0,raddr1,waddr0,waddr1;
 logic [31:0] rword0,rword1,adata,bdata,wdata0,wdata1;
 logic we0,we1;
 logic [L-1:0] group_base, j, halfspan, addr_a,addr_b;
 logic [L:0] group_next;
 logic [2:0] stage_no;
 logic [5:0] tw_index,tw_latched;
 logic signed [15:0] ar,ai,br,bi,wr,wi;
 logic signed [31:0] p0,p1,p2,p3;
 logic signed [32:0] mr,mi,tr,ti;
 logic signed [32:0] tr_reg,ti_reg,write_tr,write_ti;
 logic signed [33:0] sum_i,sum_q,diff_i,diff_q;
 
 function automatic logic [L-1:0] reverse_bits(input logic [L-1:0] v);
   for(int k=0;k<L;k++) reverse_bits[k]=v[L-1-k];
 endfunction
 function automatic logic signed [15:0] sat16(input logic signed [33:0] x);
   if(x>34'sd32767) sat16=16'sh7fff;
   else if(x< -34'sd32768) sat16=16'sh8000;
   else sat16=x[15:0];
 endfunction
 assign busy=(state!=IDLE);
 assign arithmetic_enable=(!low_power || state==READ);
 assign load_rev=reverse_bits(load_index);
 assign load_bank=^load_rev;
 assign bank_a=^addr_a;
 assign read_bank=^read_index;
 assign raddr0=state==IDLE?read_index[L-2:0]:(bank_a?addr_b[L-2:0]:addr_a[L-2:0]);
 assign raddr1=state==IDLE?read_index[L-2:0]:(bank_a?addr_a[L-2:0]:addr_b[L-2:0]);
 assign rword0=bank0[raddr0];assign rword1=bank1[raddr1];
 assign adata=bank_a?rword1:rword0;assign bdata=bank_a?rword0:rword1;
 assign {read_q,read_i}=read_bank?rword1:rword0;
 if (PIPELINED && N==128) begin : g_carry_free_address
   // group_base is aligned to 2*halfspan, and j is below halfspan.
   // Their fields are disjoint. The partner sets the halfspan bit,
   // which is clear in addr_a. Neither operation needs a carry chain.
   assign addr_a=group_base | j;
   assign addr_b=addr_a | halfspan;
 end else begin : g_add_address
   assign addr_a=group_base+j;
   assign addr_b=addr_a+halfspan;
 end
 assign group_next={1'b0,group_base}+({1'b0,halfspan}<<1);
 // A common 128-point ROM. Shift = 6-stage_no, stage 0 .. L-1.
 assign tw_index=6'(j << (6-stage_no));
 
 wc_twiddle tw(.index(tw_latched),.wr(wr),.wi(wi));
 assign write_tr=PIPELINED?tr_reg:tr;
 assign write_ti=PIPELINED?ti_reg:ti;
 if(PIPELINED) begin : g_rot_reg
   // Hold addresses and A operands across ROTATE and WRITE. Rounding
   // remains bit-identical to the two-cycle butterfly.
   always_ff @(posedge clk) if(state==ROTATE) begin
     tr_reg<=tr;
     ti_reg<=ti;
   end
 end else begin : g_no_rot_reg
   assign tr_reg='0;
   assign ti_reg='0;
 end
 // Low-power mode holds operand registers outside READ. Forcing all
 // multipliers to zero between butterflies was experimentally worse for
 // selected-net switching. Held operands suppress redundant transitions.
 always_comb begin
   p0=br*wr; p1=bi*wi; p2=br*wi; p3=bi*wr;
   mr={p0[31],p0}-{p1[31],p1};
   mi={p2[31],p2}+{p3[31],p3};
   // Nearest, ties toward +infinity, followed by saturation after /2.
   tr=($signed(mr)+33'sd16384)>>>15;
   ti=($signed(mi)+33'sd16384)>>>15;
   sum_i=($signed({{18{ar[15]}},ar})+$signed({write_tr[32],write_tr})+34'sd1)>>>1;
   sum_q=($signed({{18{ai[15]}},ai})+$signed({write_ti[32],write_ti})+34'sd1)>>>1;
   diff_i=($signed({{18{ar[15]}},ar})-$signed({write_tr[32],write_tr})+34'sd1)>>>1;
   diff_q=($signed({{18{ai[15]}},ai})-$signed({write_ti[32],write_ti})+34'sd1)>>>1;
 end
 // One write per bank. No reset: every valid frame writes all N samples.
 always_comb begin
   we0=0;we1=0;waddr0=0;waddr1=0;wdata0=0;wdata1=0;
   if(rst_n && state==IDLE && load_we)begin
     we0=!load_bank;we1=load_bank;
     waddr0=load_rev[L-2:0];waddr1=load_rev[L-2:0];
     wdata0={load_q,load_i};wdata1={load_q,load_i};
   end else if(rst_n && state==WRITE)begin
     we0=1;we1=1;
     waddr0=bank_a?addr_b[L-2:0]:addr_a[L-2:0];
     waddr1=bank_a?addr_a[L-2:0]:addr_b[L-2:0];
     wdata0=bank_a?{sat16(diff_q),sat16(diff_i)}:{sat16(sum_q),sat16(sum_i)};
     wdata1=bank_a?{sat16(sum_q),sat16(sum_i)}:{sat16(diff_q),sat16(diff_i)};
   end
 end
 always_ff @(posedge clk)begin
   if(we0)bank0[waddr0]<=wdata0;
   if(we1)bank1[waddr1]<=wdata1;
 end
 always_ff @(posedge clk) begin
   if(!rst_n) begin
     state<=IDLE; done<=0; group_base<=0; j<=0; halfspan<=1;
     stage_no<=0; butterfly_count<=0;ar<=0;ai<=0;br<=0;bi<=0;tw_latched<=0;
   end else begin
     done<=0;
     // Baseline samples array outputs each cycle for an honest before/after
     // switching comparison. Optimized version captures only when required.
     if(arithmetic_enable) begin
       {ai,ar}<=adata; {bi,br}<=bdata;tw_latched<=tw_index;
     end
     case(state)
      IDLE: if(start) begin group_base<=0;j<=0;halfspan<=1;stage_no<=0;butterfly_count<=0;state<=READ; end
      READ: state<=PIPELINED?ROTATE:WRITE;
      ROTATE: state<=WRITE;
      WRITE: begin
        butterfly_count<=butterfly_count+1;
        if(j==halfspan-1) begin
          j<=0;
          if(group_next==(L+1)'(N)) begin
            group_base<=0;
            if(stage_no==3'(L-1)) begin state<=IDLE;done<=1; end
            else begin halfspan<=halfspan<<1;stage_no<=stage_no+1;state<=READ;end
          end else begin group_base<=group_next[L-1:0];state<=READ;end
        end else begin j<=j+1;state<=READ;end
      end
      default: state<=IDLE;
     endcase
   end
 end
endmodule
