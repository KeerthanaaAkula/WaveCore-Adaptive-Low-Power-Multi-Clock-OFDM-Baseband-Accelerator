`timescale 1ns/1ps
module tb_wavecore #(parameter int N=64, SAMPLE_HALF=10, CORE_HALF=5,
                     RNG_SEED=1, PROFILE=0, OBSERVATION_NS=0,
                     parameter bit PIPELINED=0);
 logic sample_clk=0,core_clk=0,arst_n=0;
 int sample_half=SAMPLE_HALF,core_half=CORE_HALF,seed=RNG_SEED;
 always begin #(sample_half) sample_clk=~sample_clk;end
 always begin #(core_half) core_clk=~core_clk;end
 logic [31:0] s_axis_tdata=0,m_axis_tdata,pwdata=0,prdata;
 logic [11:0] m_axis_tuser;
 logic s_axis_tvalid=0,s_axis_tlast=0,s_axis_tready,m_axis_tvalid,m_axis_tlast,m_axis_tready=0;
 logic psel=0,penable=0,pwrite=0,pready,pslverr,irq;
 logic [7:0] paddr=0; logic [3:0] pstrb=0;
 wavecore_top #(.N(N),.FIFO_AW(4),.PIPELINED(PIPELINED)) dut(.*);
 wc_protocol_sva protocol(.*);
 // Check the carry-free address identity in every active butterfly stage.
 if (PIPELINED && N==128) begin : g_check_addresses
   always @(posedge core_clk) if (dut.crst_n && dut.rx.fft.busy) begin
     if (dut.rx.fft.addr_a !== (dut.rx.fft.group_base + dut.rx.fft.j) ||
         dut.rx.fft.addr_b !== (dut.rx.fft.addr_a + dut.rx.fft.halfspan))
       $fatal(1,"128-point carry-free butterfly address mismatch");
   end
 end
 logic [31:0] rng=32'h1273ae5c;
 int case_count,bins_checked=0,accepted=0,output_count=0,stall_cycles=0,source_stalls=0;
 int fd,rv,cp,qam,pilot,lp,gap,frame_idx;
 int profile=PROFILE;
 logic [31:0] in_vec[0:N+32-1],exp_data[0:N-3];
 logic [11:0] exp_user[0:N-3];
 reg [31:0] data_read,activity_start,activity_end;
 logic expected_active=0,hold_output=0,force_output_stall=0;
 logic [31:0] prev_data; logic [11:0] prev_user;logic prev_last;
 string path,vcd_path;
 always @(negedge core_clk) begin
   rng <= {rng[30:0],rng[31]^rng[21]^rng[1]^rng[0]};
   m_axis_tready<=arst_n && !force_output_stall && (rng[2:0]!=3'b0) && (rng[2:0]!=3'b1);
 end
 always @(posedge sample_clk) if(arst_n) begin
   if(s_axis_tvalid && s_axis_tready)accepted++;
   if(s_axis_tvalid && !s_axis_tready)source_stalls++;
 end
 always @(posedge core_clk) begin
   if(!arst_n)hold_output<=0;
   else begin
     if(hold_output && (!m_axis_tvalid || {m_axis_tdata,m_axis_tuser,m_axis_tlast}!=={prev_data,prev_user,prev_last}))
       $fatal(1,"AXI output changed under stall");
     hold_output<=m_axis_tvalid&&!m_axis_tready;
     prev_data<=m_axis_tdata;prev_user<=m_axis_tuser;prev_last<=m_axis_tlast;
     if(m_axis_tvalid&&!m_axis_tready)stall_cycles++;
     if(m_axis_tvalid&&m_axis_tready)begin
       if(!expected_active)$fatal(1,"unexpected output case %d",frame_idx);
       if(output_count>=N-2)$fatal(1,"extra data");
       if(m_axis_tdata!==exp_data[output_count] || m_axis_tuser!==exp_user[output_count] ||
          m_axis_tlast!==(output_count==N-3))
          $fatal(1,"case=%0d bin=%0d got=%08x/%03x last=%b expected=%08x/%03x",
             frame_idx,output_count+2,m_axis_tdata,m_axis_tuser,m_axis_tlast,exp_data[output_count],exp_user[output_count]);
       bins_checked++;output_count++;
     end
   end
 end
 task automatic apb_wr(input logic [7:0] addr,input logic [31:0] value,input logic [3:0] strobes=4'hf,input logic err=0);
   @(negedge core_clk); psel=1;penable=0;pwrite=1;paddr=addr;pwdata=value;pstrb=strobes;
   @(negedge core_clk); penable=1;
   @(posedge core_clk); if(!pready||pslverr!==err)$fatal(1,"APB write %02x error=%b expected=%b",addr,pslverr,err);
   @(negedge core_clk);psel=0;penable=0;pwrite=0;
 endtask
 task automatic apb_rd(input logic [7:0] addr,output logic [31:0] val,input logic err=0);
   @(negedge core_clk);psel=1;penable=0;pwrite=0;paddr=addr;
   @(negedge core_clk);penable=1;
   @(posedge core_clk);if(!pready||pslverr!==err)$fatal(1,"APB read %02x",addr);
   val=prdata;
   @(negedge core_clk);psel=0;penable=0;
 endtask
 task automatic send(input logic [31:0] x,input logic last,input int delay_cycles=0);
   repeat(delay_cycles)@(negedge sample_clk);
   @(negedge sample_clk);s_axis_tdata=x;s_axis_tlast=last;s_axis_tvalid=1;
   do @(posedge sample_clk); while(!s_axis_tready);
   @(negedge sample_clk);s_axis_tvalid=0;s_axis_tlast=0;
 endtask
 task automatic reset_global;
   @(negedge core_clk);arst_n=0;s_axis_tvalid=0;psel=0;penable=0;
   repeat(5)@(negedge core_clk);arst_n=1;
   repeat(6)@(negedge core_clk);
 endtask
 task automatic check_count(input logic [7:0] addr,input int expected);
   apb_rd(addr,data_read);if(data_read!==32'(expected))$fatal(1,"counter %02x=%0d expected %0d",addr,data_read,expected);
 endtask
 task automatic wait_irq(input logic [3:0] mask);
   for(int k=0;k<5000;k++)begin
     apb_rd(8'h14,data_read);
     if((data_read[3:0]&mask)==mask)return;
   end
   $fatal(1,"timeout IRQ mask %x",mask);
 endtask
 task automatic send_zero_frame;
   apb_wr(8'h08,0);
   apb_wr(8'h00,32'hb);
   for(int j=0;j<N;j++)send(0,j==N-1);
 endtask
 task automatic check_reset_during_processing;
   send_zero_frame();
   wait(dut.rx.fft.busy);
   reset_global();
   check_count(8'h0c,0);check_count(8'h18,0);

   force_output_stall=1;
   send_zero_frame();
   wait(m_axis_tvalid);
   repeat(5)@(negedge core_clk);
   if(!m_axis_tvalid || m_axis_tready)$fatal(1,"did not stall before reset");
   reset_global();
   force_output_stall=0;
   check_count(8'h0c,0);check_count(8'h18,0);

   @(negedge core_clk);
   output_count=0;expected_active=1;
   for(int j=0;j<N-2;j++)begin
     exp_data[j]=0;exp_user[j]={8'(j+2),4'h0};
   end
   send_zero_frame();
   wait(output_count==N-2);
   @(negedge core_clk);expected_active=0;
   wait_irq(1);check_count(8'h0c,1);check_count(8'h18,0);
   $display("PASS active reset N=%0d FFT busy, output backpressure, clean frame recovery",N);
 endtask
 initial begin
   if($value$plusargs("SAMPLE_HALF=%d",sample_half))begin end
   if($value$plusargs("CORE_HALF=%d",core_half))begin end
   if($value$plusargs("SEED=%d",seed))rng=32'(seed);
   if(!$value$plusargs("VECTORS=%s",path))path=$sformatf("tests/vectors_%0d.txt",N);
   if($value$plusargs("PROFILE=%d",profile))begin end
   if($value$plusargs("VCD=%s",vcd_path))begin $dumpfile(vcd_path);$dumpvars(0,tb_wavecore);end
   reset_global();
   check_count(8'h24,N);
   // APB protection, byte strobe and sticky IRQ checks.
   apb_rd(8'h03,data_read,1);
   apb_wr(8'h0c,123,4'hf,1);apb_wr(8'h08,33,4'hf,1);
   apb_wr(8'h08,32'h310,4'hf);apb_wr(8'h08,32'h008,4'h1);
   apb_rd(8'h08,data_read);if(data_read!=32'h308)$fatal(1,"PSTRB");
   // Explicit known-answer self-test (enable must be off).
   apb_wr(8'h00,32'hE);wait_irq(4'b0100);
   if(!irq||data_read[3])$fatal(1,"FFT BIST failed");
   apb_wr(8'h14,4);check_count(8'h14,0);
   apb_wr(8'h00,32'hB);
   apb_wr(8'h00,32'hF,4'hf,1); // BIST while enabled prohibited
   fd=$fopen(path,"r"); if(fd==0)$fatal(1,"cannot open %s",path);
   rv=$fscanf(fd,"%d",case_count);
   if(rv!=1)$fatal(1,"short vectors");
   for(frame_idx=0;frame_idx<case_count;frame_idx++)begin
     rv=$fscanf(fd,"%d %d %d %d %d",cp,qam,pilot,lp,gap);if(rv!=5)$fatal(1,"short header");
     for(int j=0;j<N+cp;j++)begin rv=$fscanf(fd,"%h",in_vec[j]);if(rv!=1)$fatal(1,"short input");end
     for(int j=0;j<N-2;j++)begin rv=$fscanf(fd,"%h %h",exp_data[j],exp_user[j]);if(rv!=2)$fatal(1,"short expected");end
     // Profile overrides all frame power modes; otherwise use vector's mode.
     if(profile==1)lp=0;if(profile==2)lp=1;
     apb_wr(8'h08,32'(cp|(pilot<<8)|(qam<<9)));apb_wr(8'h00,32'(9|(lp<<1)));
     @(negedge core_clk);output_count=0;expected_active=1;
     for(int j=0;j<N+cp;j++)send(in_vec[j],j==N+cp-1,gap);
     // An independent monitor checks output under pseudorandom backpressure.
     for(int waitcycle=0;output_count<N-2;waitcycle++)begin
       @(negedge core_clk);
       if(waitcycle>10000)$fatal(1,"timeout frame %0d",frame_idx);
     end
     @(negedge core_clk);expected_active=0;
     wait_irq(4'b0001);apb_wr(8'h14,1);
     check_count(8'h1c,N*$clog2(N)/2);
     // Identical idle intervals for profile comparability.
     repeat(20)@(negedge core_clk);
   end
   $fclose(fd);
   check_count(8'h0c,case_count);check_count(8'h18,0);
   apb_rd(8'h20,activity_end);apb_rd(8'h10,activity_start);
   $display("PASS data N=%0d frames=%0d bins=%0d accepted_samples=%0d output_stall_cycles=%0d input_stall_cycles=%0d busy_cycles=%0d fft_enable_cycles=%0d profile=%0d",N,case_count,bins_checked,accepted,stall_cycles,source_stalls,activity_start,activity_end,profile);
   // Error scenarios: early TLAST, missing TLAST (drain), weak pilot, recovery.
   apb_wr(8'h08,0);send(0,0);send(0,1);wait_irq(2);check_count(8'h18,1);apb_wr(8'h14,2);
   for(int j=0;j<N;j++)send(0,0);
   send(0,1);wait_irq(2);check_count(8'h18,2);apb_wr(8'h14,2);
   apb_wr(8'h08,32'h100);
   for(int j=0;j<N;j++)send(0,j==N-1);
   wait_irq(2);check_count(8'h18,3);apb_wr(8'h14,2);
   // Reset while partial input is buffered; restart BIST independently.
   for(int j=0;j<9;j++)send(32'h88884444,0);
   reset_global();check_count(8'h0c,0);check_count(8'h18,0);apb_wr(8'h00,14);wait_irq(4);
   if(data_read[3])$fatal(1,"BIST after reset failed");
   if(profile==0)check_reset_during_processing();
   if(OBSERVATION_NS>0)begin
     if($time>OBSERVATION_NS)$fatal(1,"workload exceeds the observation window");
     #(OBSERVATION_NS-$time);
   end
   $display("PASS controls N=%0d malformed=3 reset_recovery BIST APB PSTRB",N);
   $finish;
 end
 initial begin #200000000; $fatal(1,"global timeout");end
endmodule
