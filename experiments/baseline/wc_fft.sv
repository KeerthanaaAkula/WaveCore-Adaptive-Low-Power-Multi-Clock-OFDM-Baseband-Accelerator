`timescale 1ns/1ps
// In-place radix-2 DIT. Bit-reversed writes, natural-order reads.
// Each butterfly executes READ then WRITE. Scaling by 1/2 per stage.
// N is compile-time 64 or 128; no live reconfiguration of the memory geometry.
// PIPELINED is accepted for interface compatibility with the current receiver.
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
 typedef enum logic [1:0] {IDLE,READ,WRITE} state_t;
 state_t state;
 logic signed [15:0] mem_i[0:N-1],mem_q[0:N-1];
 logic [L-1:0] group_base, j, halfspan, addr_a,addr_b;
 logic [L:0] group_next;
 logic [2:0] stage_no;
 logic [5:0] tw_index,tw_latched;
 logic signed [15:0] ar,ai,br,bi,wr,wi;
 logic signed [31:0] p0,p1,p2,p3;
 logic signed [32:0] mr,mi,tr,ti;
 logic signed [33:0] sum_i,sum_q,diff_i,diff_q;
 logic [L-1:0] read_a,read_b;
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
 assign read_i=mem_i[read_index]; assign read_q=mem_q[read_index];
 assign addr_a=group_base+j; assign addr_b=addr_a+halfspan;
 assign group_next={1'b0,group_base}+({1'b0,halfspan}<<1);
 // A common 128-point ROM. Shift = 6-stage_no, stage 0 .. L-1.
 assign tw_index=6'(j << (6-stage_no));
 assign read_a=addr_a; assign read_b=addr_b;
 wc_twiddle tw(.index(tw_latched),.wr(wr),.wi(wi));
 // Low-power mode isolates the arithmetic during idle/read. This is an RTL
 // switching optimization, not clock-tree gating or an absolute power claim.
 always_comb begin
   p0=br*wr; p1=bi*wi; p2=br*wi; p3=bi*wr;
   mr={p0[31],p0}-{p1[31],p1};
   mi={p2[31],p2}+{p3[31],p3};
   // Nearest, ties toward +infinity, followed by saturation after /2.
   tr=($signed(mr)+33'sd16384)>>>15;
   ti=($signed(mi)+33'sd16384)>>>15;
   sum_i=($signed({{18{ar[15]}},ar})+$signed({tr[32],tr})+34'sd1)>>>1;
   sum_q=($signed({{18{ai[15]}},ai})+$signed({ti[32],ti})+34'sd1)>>>1;
   diff_i=($signed({{18{ar[15]}},ar})-$signed({tr[32],tr})+34'sd1)>>>1;
   diff_q=($signed({{18{ai[15]}},ai})-$signed({ti[32],ti})+34'sd1)>>>1;
 end
 // No reset of data storage: every frame writes all N entries before start.
 always_ff @(posedge clk) begin
   if(rst_n && state==IDLE && load_we) begin
     mem_i[reverse_bits(load_index)]<=load_i;
     mem_q[reverse_bits(load_index)]<=load_q;
   end
   if(rst_n && state==WRITE) begin
     mem_i[addr_a]<=sat16(sum_i); mem_q[addr_a]<=sat16(sum_q);
     mem_i[addr_b]<=sat16(diff_i);mem_q[addr_b]<=sat16(diff_q);
   end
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
       ar<=mem_i[read_a]; ai<=mem_q[read_a]; br<=mem_i[read_b];bi<=mem_q[read_b];tw_latched<=tw_index;
     end
     case(state)
      IDLE: if(start) begin group_base<=0;j<=0;halfspan<=1;stage_no<=0;butterfly_count<=0;state<=READ; end
      READ: state<=WRITE;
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
