`timescale 1ns/1ps
// Standalone teaching extensions; not scan insertion or production DFT.
// Scan cells shift an 8-bit chain or capture parallel inputs.
module wc_scan_demo(input logic clk,rst_n,scan_en,scan_in,input logic [7:0] functional_d,
 output logic [7:0] q,output logic scan_out);
 assign scan_out=q[7];
 always_ff @(posedge clk)if(!rst_n)q<=0;else if(scan_en)q<={q[6:0],scan_in};else q<=functional_d;
endmodule
// Dedicated small scratch-memory March-style clear/read-1/read-0 test.
// fault_mask is a laboratory fault injector on read data, never part of the
// baseband FFT memory. Address coverage is all 16 words.
module wc_scratch_mbist(input logic clk,rst_n,start,input logic inject_fault,
 output logic busy,done,fail);
 typedef enum logic [2:0] {IDLE,W0,R0_W1,R1_W0,R0} st_t;
 st_t state;
 logic [7:0] mem[0:15];logic [3:0] addr;logic [7:0] rd;
 assign busy=(state!=IDLE);
 assign rd=mem[addr]^{7'b0,(inject_fault&&addr==4'd7)};
 always_ff @(posedge clk)begin
  if(!rst_n)begin state<=IDLE;addr<=0;done<=0;fail<=0;end
  else begin
   done<=0;
   case(state)
    IDLE:if(start)begin addr<=0;fail<=0;state<=W0;end
    W0:begin mem[addr]<=0;if(addr==15)begin addr<=0;state<=R0_W1;end else addr<=addr+1;end
    R0_W1:begin if(rd!==0)fail<=1;mem[addr]<=8'hff;if(addr==15)begin addr<=15;state<=R1_W0;end else addr<=addr+1;end
    R1_W0:begin if(rd!==8'hff)fail<=1;mem[addr]<=0;if(addr==0)begin addr<=0;state<=R0;end else addr<=addr-1;end
    R0:begin if(rd!==0)fail<=1;if(addr==15)begin state<=IDLE;done<=1;end else addr<=addr+1;end
    default:state<=IDLE;
   endcase
  end
 end
endmodule
