`timescale 1ns/1ps
// Continuous frames, no per-frame software polling. Replays a golden frame
// with CP=16 at a size-specific nominal rate and at maximum source rate.
module tb_burst #(parameter int N=64, FIFO_AW=6, parameter bit PIPELINED=0,
                  parameter int PERIOD=(PIPELINED ? (N==64 ? 8 : 14) : (N==64 ? 5 : 10)));
 localparam int CP=16,FRAMES=64;
 logic sample_clk=0,core_clk=0,arst_n=0;
 always #10 sample_clk=~sample_clk;
 always #5 core_clk=~core_clk;
 logic [31:0] s_axis_tdata=0,m_axis_tdata,pwdata=0,prdata;
 logic [11:0] m_axis_tuser;
 logic s_axis_tvalid=0,s_axis_tlast=0,s_axis_tready,m_axis_tvalid,m_axis_tlast,m_axis_tready=1;
 logic psel=0,penable=0,pwrite=0,pready,pslverr,irq;
 logic [7:0] paddr=0;logic [3:0] pstrb=4'hf;
 wavecore_top #(.N(N),.FIFO_AW(FIFO_AW),.PIPELINED(PIPELINED)) dut(.*);
 wc_protocol_sva protocol(.*);
 int fd,rv,frames,cp,qam,pilot,lp,gap,period=PERIOD;
 logic [31:0] iq[0:N-1],exp_data[0:N-3];logic [11:0] exp_user[0:N-3];
 int accepted=0,outputs=0,stalls=0;time first_sample=0,last_sample=0,last_output=0;
 time input_done[FRAMES],min_latency='1,max_latency=0,sum_latency=0;
 task automatic apb_wr(input logic [7:0] addr,input logic [31:0] val);
  @(negedge core_clk);psel=1;penable=0;pwrite=1;paddr=addr;pwdata=val;
  @(negedge core_clk);penable=1;
  @(posedge core_clk);if(!pready||pslverr)$fatal(1,"APB error");
  @(negedge core_clk);psel=0;penable=0;
 endtask
 always @(posedge sample_clk) if(arst_n)begin
   if(s_axis_tvalid&&!s_axis_tready)stalls++;
   if(s_axis_tvalid&&s_axis_tready)begin
    if(accepted==0)first_sample=$time;
    if(s_axis_tlast)input_done[accepted/(N+CP)]=$time;
    accepted++;last_sample=$time;
   end
 end
 always @(posedge core_clk)if(arst_n&&m_axis_tvalid&&m_axis_tready)begin
   int idx;time latency;
   idx=outputs%(N-2);
   if(outputs>=FRAMES*(N-2)||m_axis_tdata!==exp_data[idx]||m_axis_tuser!==exp_user[idx]||m_axis_tlast!==(idx==N-3))
    $fatal(1,"burst mismatch at %d",outputs);
   if(idx==N-3)begin
    latency=$time-input_done[outputs/(N-2)];
    if(latency<min_latency)min_latency=latency;if(latency>max_latency)max_latency=latency;sum_latency+=latency;
   end
   outputs++;last_output=$time;
 end
 initial begin
  if($value$plusargs("PERIOD=%d",period))begin end
  if(period<1)$fatal(1,"invalid period");
  fd=$fopen($sformatf("tests/vectors_%0d.txt",N),"r");
  if(!fd)$fatal(1,"could not open burst vectors for N=%0d",N);
  rv=$fscanf(fd,"%d",frames);
  if(rv!=1 || frames<1)$fatal(1,"no burst reference frames");
  rv=$fscanf(fd,"%d %d %d %d %d",cp,qam,pilot,lp,gap);
  if(rv!=5)$fatal(1,"invalid burst reference header");
  if(cp!=0||qam!=0||pilot!=0)$fatal(1,"first vector expected CP=0, QPSK, bypass");
  for(int j=0;j<N;j++)begin
   rv=$fscanf(fd,"%h",iq[j]);if(rv!=1)$fatal(1,"missing burst input %0d",j);
  end
  for(int j=0;j<N-2;j++)begin
   rv=$fscanf(fd,"%h %h",exp_data[j],exp_user[j]);if(rv!=2)$fatal(1,"missing burst output %0d",j);
  end
  $fclose(fd);#42;arst_n=1;repeat(10)@(negedge core_clk);
  apb_wr(8'h08,16);apb_wr(8'h00,3);
  for(int f=0;f<FRAMES;f++)for(int k=0;k<N+CP;k++)begin
    @(negedge sample_clk);
    s_axis_tvalid=1;s_axis_tdata=iq[(k+N-CP)%N];s_axis_tlast=(k==N+CP-1);
    do @(posedge sample_clk);while(!s_axis_tready);
    if(period>1)begin
      @(negedge sample_clk);s_axis_tvalid=0;s_axis_tlast=0;
      repeat(period-2)@(negedge sample_clk);
    end
  end
  @(negedge sample_clk);s_axis_tvalid=0;s_axis_tlast=0;
  wait(outputs==FRAMES*(N-2));repeat(4)@(negedge core_clk);
  if(accepted!=FRAMES*(N+CP))$fatal(1,"wrong input count");
  if(period==PERIOD && period!=1 && stalls!=0)$fatal(1,"N=%0d nominal burst stalled",N);
  if(period==1 && stalls==0)$fatal(1,"stress did not exercise backpressure");
  $display("PASS burst N=%0d period=%0d frames=%0d input=%0d output=%0d stalls=%0d input_span_ns=%0d total_span_ns=%0d min_last_in_to_last_out_ns=%0d max_ns=%0d avg_ns=%0d",
    N,period,FRAMES,accepted,outputs,stalls,last_sample-first_sample,last_output-first_sample,min_latency,max_latency,sum_latency/FRAMES);
  $finish;
 end
 initial begin #3000000;$fatal(1,"burst timeout");end
endmodule
