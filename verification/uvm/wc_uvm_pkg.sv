`timescale 1ns/1ps
package wc_uvm_pkg;
 import uvm_pkg::*;
 `include "uvm_macros.svh"
 `uvm_analysis_imp_decl(_input)
 `uvm_analysis_imp_decl(_output)

 class wc_beat extends uvm_sequence_item;
  rand bit [31:0] data;
  rand bit last;
  rand int unsigned gap;
  bit [11:0] user;
  constraint c_gap {gap inside {[0:7]};}
  `uvm_object_utils(wc_beat)
  function new(string name="wc_beat");super.new(name);endfunction
 endclass
 class wc_apb_item extends uvm_sequence_item;
  rand bit [7:0] addr;
  rand bit write_en;
  rand bit [31:0] data;
  rand bit [3:0] strb;
  bit err;
  `uvm_object_utils(wc_apb_item)
  function new(string name="wc_apb_item");super.new(name);endfunction
 endclass
 class wc_axis_driver extends uvm_driver#(wc_beat);
  `uvm_component_utils(wc_axis_driver)
  virtual wc_vif vif;
  function new(string name,uvm_component parent);super.new(name,parent);endfunction
  function void build_phase(uvm_phase phase);
   super.build_phase(phase);
   if(!uvm_config_db#(virtual wc_vif)::get(this,"","vif",vif)) `uvm_fatal("VIF","missing axis interface")
  endfunction
  task run_phase(uvm_phase phase);
   wc_beat req;
   wait(vif.arst_n);
   forever begin
    seq_item_port.get_next_item(req);
    repeat(req.gap)@(negedge vif.sample_clk);
    @(negedge vif.sample_clk);
    vif.s_axis_tdata=req.data;vif.s_axis_tlast=req.last;vif.s_axis_tvalid=1;
    do @(posedge vif.sample_clk); while(!vif.s_axis_tready);
    @(negedge vif.sample_clk);vif.s_axis_tvalid=0;vif.s_axis_tlast=0;
    seq_item_port.item_done();
   end
  endtask
 endclass
 class wc_axis_monitor extends uvm_monitor;
  `uvm_component_utils(wc_axis_monitor)
  virtual wc_vif vif;
  bit is_output;
  uvm_analysis_port#(wc_beat) ap;
  function new(string name,uvm_component parent);super.new(name,parent);ap=new("ap",this);endfunction
  function void build_phase(uvm_phase phase);
   super.build_phase(phase);
   if(!uvm_config_db#(virtual wc_vif)::get(this,"","vif",vif)) `uvm_fatal("VIF","missing monitor interface")
  endfunction
  task run_phase(uvm_phase phase);
   wc_beat item;
   if(is_output)forever begin
    @(posedge vif.core_clk);
    if(vif.arst_n&&vif.m_axis_tvalid&&vif.m_axis_tready)begin
     item=wc_beat::type_id::create("observed_out");
     item.data=vif.m_axis_tdata;item.last=vif.m_axis_tlast;item.user=vif.m_axis_tuser;ap.write(item);
    end
   end else forever begin
    @(posedge vif.sample_clk);
    if(vif.arst_n&&vif.s_axis_tvalid&&vif.s_axis_tready)begin
     item=wc_beat::type_id::create("observed_in");
     item.data=vif.s_axis_tdata;item.last=vif.s_axis_tlast;ap.write(item);
    end
   end
  endtask
 endclass
 class wc_axis_agent extends uvm_agent;
  `uvm_component_utils(wc_axis_agent)
  wc_axis_driver driver;wc_axis_monitor monitor;uvm_sequencer#(wc_beat) sequencer;
  function new(string name,uvm_component parent);super.new(name,parent);endfunction
  function void build_phase(uvm_phase phase);
   super.build_phase(phase);
   driver=wc_axis_driver::type_id::create("driver",this);
   monitor=wc_axis_monitor::type_id::create("monitor",this);
   sequencer=new("sequencer",this);
  endfunction
  function void connect_phase(uvm_phase phase); driver.seq_item_port.connect(sequencer.seq_item_export);endfunction
 endclass
 class wc_apb_driver extends uvm_driver#(wc_apb_item);
  `uvm_component_utils(wc_apb_driver)
  virtual wc_vif vif;
  function new(string name,uvm_component parent);super.new(name,parent);endfunction
  function void build_phase(uvm_phase phase);
   super.build_phase(phase);
   if(!uvm_config_db#(virtual wc_vif)::get(this,"","vif",vif)) `uvm_fatal("VIF","missing APB interface")
  endfunction
  task run_phase(uvm_phase phase);
   wc_apb_item req,rsp;
   wait(vif.arst_n);
   forever begin
    seq_item_port.get_next_item(req);
    @(negedge vif.core_clk);vif.psel=1;vif.penable=0;vif.paddr=req.addr;
    vif.pwrite=req.write_en;vif.pwdata=req.data;vif.pstrb=req.strb;
    @(negedge vif.core_clk);vif.penable=1;
    do @(posedge vif.core_clk); while(!vif.pready);
    rsp=wc_apb_item::type_id::create("rsp");rsp.set_id_info(req);
    rsp.addr=req.addr;rsp.write_en=req.write_en;rsp.data=req.write_en?req.data:vif.prdata;rsp.err=vif.pslverr;
    @(negedge vif.core_clk);vif.psel=0;vif.penable=0;
    seq_item_port.item_done(rsp);
   end
  endtask
 endclass
 class wc_apb_monitor extends uvm_monitor;
  `uvm_component_utils(wc_apb_monitor)
  virtual wc_vif vif;int accesses,writes,errors;
  function new(string name,uvm_component parent);super.new(name,parent);endfunction
  function void build_phase(uvm_phase phase);
   super.build_phase(phase);
   if(!uvm_config_db#(virtual wc_vif)::get(this,"","vif",vif)) `uvm_fatal("VIF","missing APB monitor")
  endfunction
  task run_phase(uvm_phase phase);
   forever begin @(posedge vif.core_clk);
    if(vif.arst_n&&vif.psel&&vif.penable&&vif.pready)begin accesses++;if(vif.pwrite)writes++;if(vif.pslverr)errors++;end
   end
  endtask
  function void report_phase(uvm_phase phase);
   `uvm_info("APB",$sformatf("transfers=%0d writes=%0d errors=%0d",accesses,writes,errors),UVM_LOW)
  endfunction
 endclass
 class wc_apb_agent extends uvm_agent;
  `uvm_component_utils(wc_apb_agent)
  wc_apb_driver driver;wc_apb_monitor monitor;uvm_sequencer#(wc_apb_item) sequencer;
  function new(string name,uvm_component parent);super.new(name,parent);endfunction
  function void build_phase(uvm_phase phase);
   super.build_phase(phase);
   driver=wc_apb_driver::type_id::create("driver",this);monitor=wc_apb_monitor::type_id::create("monitor",this);sequencer=new("sequencer",this);
  endfunction
  function void connect_phase(uvm_phase phase);driver.seq_item_port.connect(sequencer.seq_item_export);endfunction
 endclass
 class wc_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(wc_scoreboard)
  uvm_analysis_imp_input#(wc_beat,wc_scoreboard) input_imp;
  uvm_analysis_imp_output#(wc_beat,wc_scoreboard) output_imp;
  wc_beat expected_in[$],expected_out[$];
  int input_count,output_count;
  function new(string name,uvm_component parent);super.new(name,parent);
   input_imp=new("input_imp",this);output_imp=new("output_imp",this);
  endfunction
  function void write_input(wc_beat got);
   wc_beat exp;
   if(expected_in.size()==0) `uvm_fatal("SB","unexpected input")
   exp=expected_in.pop_front();
   if(got.data!==exp.data||got.last!==exp.last)
     `uvm_fatal("SB","input transport mismatch")
   input_count++;
  endfunction
  function void write_output(wc_beat got);
   wc_beat exp;
   if(expected_out.size()==0) `uvm_fatal("SB","unexpected output")
   exp=expected_out.pop_front();
   if({got.data,got.last,got.user}!=={exp.data,exp.last,exp.user})
    `uvm_fatal("SB",$sformatf("output mismatch idx=%0d got=%h/%h/%b exp=%h/%h/%b",output_count,got.data,got.user,got.last,exp.data,exp.user,exp.last))
   output_count++;
  endfunction
  function void check_phase(uvm_phase phase);
   if(expected_in.size()||expected_out.size()) `uvm_error("SB","unconsumed expected transactions")
  endfunction
 endclass
 class wc_coverage extends uvm_component;
  `uvm_component_utils(wc_coverage)
  int unsigned cp_mod_hits[33][2];
  int unsigned mode_hits[2][2][2];
  int unsigned gap_hits[8];
  covergroup frames_cg with function sample(int cp,bit qam,bit pilot,bit lp,int gap);
   option.per_instance=1;
   cp_length: coverpoint cp {bins lens[]={0,1,8,16,32};}
   modulation: coverpoint qam;
   correction: coverpoint pilot;
   low_power: coverpoint lp;
   source_gap: coverpoint gap {bins gaps[]={[0:7]};}
   modes: cross modulation, correction, low_power;
   cp_mod: cross cp_length,modulation;
  endgroup
  function new(string name,uvm_component parent);super.new(name,parent);frames_cg=new();endfunction
  function void sample_frame(int cp,bit qam,bit pilot,bit lp,int gap);
   frames_cg.sample(cp,qam,pilot,lp,gap);
   cp_mod_hits[cp][qam]++;
   mode_hits[qam][pilot][lp]++;
   gap_hits[gap]++;
  endfunction
  function void report_phase(uvm_phase phase);
   `uvm_info("COVERAGE",$sformatf("configured frame covergroup = %0.2f%%",frames_cg.get_inst_coverage()),UVM_LOW)
   for(int cp=0;cp<=32;cp++)begin
    `uvm_info("CP_MOD_CROSS",$sformatf("cp=%0d qpsk=%0d qam16=%0d",cp,cp_mod_hits[cp][0],cp_mod_hits[cp][1]),UVM_LOW)
   end
   for(int qam=0;qam<2;qam++)for(int pilot=0;pilot<2;pilot++)for(int lp=0;lp<2;lp++)begin
    `uvm_info("MODE_CROSS",$sformatf("qam16=%0d pilot=%0d low_power=%0d frames=%0d",qam,pilot,lp,mode_hits[qam][pilot][lp]),UVM_LOW)
   end
   for(int gap=0;gap<8;gap++)begin
    `uvm_info("SOURCE_GAP",$sformatf("gap=%0d frames=%0d",gap,gap_hits[gap]),UVM_LOW)
   end
  endfunction
 endclass
 class wc_env extends uvm_env;
  `uvm_component_utils(wc_env)
  wc_axis_agent axis;wc_apb_agent apb;wc_axis_monitor out_mon;wc_scoreboard sb;wc_coverage cov;
  function new(string n,uvm_component p);super.new(n,p);endfunction
  function void build_phase(uvm_phase phase);
   super.build_phase(phase);
   axis=wc_axis_agent::type_id::create("axis",this);apb=wc_apb_agent::type_id::create("apb",this);
   out_mon=wc_axis_monitor::type_id::create("out_mon",this);out_mon.is_output=1;
   sb=wc_scoreboard::type_id::create("sb",this);cov=wc_coverage::type_id::create("cov",this);
  endfunction
  function void connect_phase(uvm_phase phase);
   axis.monitor.ap.connect(sb.input_imp);out_mon.ap.connect(sb.output_imp);
  endfunction
 endclass
 class wc_frame_sequence extends uvm_sequence#(wc_beat);
  `uvm_object_utils(wc_frame_sequence)
  wc_beat beats[$];
  int chosen_gap;
  function new(string n="wc_frame_sequence");super.new(n);endfunction
  task body();
   wc_beat item;
   foreach(beats[k])begin
    item=wc_beat::type_id::create("beat");start_item(item);
    item.data=beats[k].data;item.last=beats[k].last;item.gap=chosen_gap;
    finish_item(item);
   end
  endtask
 endclass
 class wc_apb_sequence extends uvm_sequence#(wc_apb_item);
  `uvm_object_utils(wc_apb_sequence)
  bit [7:0] addr;bit write_en;bit [31:0] value,result;bit [3:0] strb=4'hf;bit error_seen;
  function new(string n="wc_apb_sequence");super.new(n);endfunction
  task body();
   wc_apb_item req,rsp;
   req=wc_apb_item::type_id::create("req");start_item(req);
   req.addr=addr;req.write_en=write_en;req.data=value;req.strb=strb;finish_item(req);
   get_response(rsp);result=rsp.data;error_seen=rsp.err;
  endtask
 endclass
 class wc_ofdm_test extends uvm_test;
  `uvm_component_utils(wc_ofdm_test)
  wc_env env;virtual wc_vif vif;
  function new(string n,uvm_component p);super.new(n,p);endfunction
  function void build_phase(uvm_phase phase);
   super.build_phase(phase);env=wc_env::type_id::create("env",this);
   if(!uvm_config_db#(virtual wc_vif)::get(this,"","vif",vif)) `uvm_fatal("VIF","missing test vif")
  endfunction
  task apb_access(bit [7:0] addr,bit wr,bit [31:0] value,bit [3:0] strb,bit error_expected,output bit [31:0] result);
   wc_apb_sequence seq=wc_apb_sequence::type_id::create("apb_seq");
   seq.addr=addr;seq.write_en=wr;seq.value=value;seq.strb=strb;seq.start(env.apb.sequencer);
   result=seq.result;
   if(seq.error_seen!==error_expected) `uvm_fatal("APB","unexpected response status")
  endtask
  task test_queued_configuration(int n);
   wc_frame_sequence frames[2];
   wc_beat beat;
   bit [31:0] result;
   int input_target,output_target;
   // The negative real impulse yields the same negative, purely real
   // value in each bin. Only the hard decisions differ between modes.
   for(int frame=0;frame<2;frame++)begin
    frames[frame]=wc_frame_sequence::type_id::create($sformatf("queued_%0d",frame));
    frames[frame].chosen_gap=0;
    for(int k=0;k<n;k++)begin
     beat=wc_beat::type_id::create("queued_input");
     beat.data=(k==0)?32'h0000c000:32'h0;beat.last=(k==n-1);
     frames[frame].beats.push_back(beat);env.sb.expected_in.push_back(beat);
    end
    for(int k=2;k<n;k++)begin
     beat=wc_beat::type_id::create("queued_expected");
     beat.data={16'h0,16'(-16384/n)};
     beat.user={8'(k),((frame==0)?4'h2:4'h8)};beat.last=(k==n-1);
     env.sb.expected_out.push_back(beat);
    end
   end
   input_target=env.sb.input_count+n+1;
   output_target=env.sb.output_count+2*(n-2);
   apb_access(8'h08,1,0,4'hf,0,result);
   frames[0].start(env.axis.sequencer);
   fork
    frames[1].start(env.axis.sequencer);
    begin
     wait(env.sb.input_count>=input_target);
     apb_access(8'h04,0,0,4'hf,0,result);
     if(!result[0]) `uvm_fatal("CONFIG","core must still be processing the first frame")
     apb_access(8'h08,1,32'h200,4'hf,0,result);
    end
   join
   wait(env.sb.output_count==output_target);repeat(3)@(negedge vif.core_clk);
   apb_access(8'h14,0,0,4'hf,0,result);
   if(result[3:0]!=1) `uvm_fatal("CONFIG","queued frames did not complete cleanly")
   apb_access(8'h14,1,1,4'h1,0,result);
   `uvm_info("CONFIG","PASS queued configuration: first frame QPSK, queued frame 16-QAM",UVM_LOW)
  endtask
  task run_phase(uvm_phase phase);
   int fd,rc,count,cp,qam,pilot,lp,gap,n=64,output_target;
   string path="tests/vectors_64.txt";
   bit [31:0] data,result;bit [11:0] user;
   wc_frame_sequence seq;wc_beat item;
   phase.raise_objection(this);
   wait(vif.arst_n);repeat(8)@(negedge vif.core_clk);
   apb_access(8'h24,0,0,4'hf,0,result);n=int'(result);
   if(n==128)path="tests/vectors_128.txt";
   if($value$plusargs("VECTORS=%s",path))begin end
   apb_access(8'h03,0,0,4'hf,1,result);
   apb_access(8'h08,1,33,4'hf,1,result);
   fd=$fopen(path,"r");if(!fd) `uvm_fatal("VECTOR","missing vectors")
   rc=$fscanf(fd,"%d",count);if(rc!=1) `uvm_fatal("VECTOR","bad count")
   for(int c=0;c<count;c++)begin
    rc=$fscanf(fd,"%d %d %d %d %d",cp,qam,pilot,lp,gap);if(rc!=5) `uvm_fatal("VECTOR","bad header")
    seq=wc_frame_sequence::type_id::create("frame");
    // True constrained-random source bubbles; data remains golden-model driven.
    item=wc_beat::type_id::create("gap_randomizer");
    if(!item.randomize()) `uvm_fatal("RAND","source gap randomization failed")
    seq.chosen_gap=int'(item.gap);
    for(int k=0;k<n+cp;k++)begin
     rc=$fscanf(fd,"%h",data);if(rc!=1) `uvm_fatal("VECTOR","short input")
     item=wc_beat::type_id::create("input");item.data=data;item.last=(k==n+cp-1);
     seq.beats.push_back(item);env.sb.expected_in.push_back(item);
    end
    for(int k=0;k<n-2;k++)begin
     rc=$fscanf(fd,"%h %h",data,user);if(rc!=2) `uvm_fatal("VECTOR","short expected")
     item=wc_beat::type_id::create("expected");item.data=data;item.user=user;item.last=(k==n-3);
     env.sb.expected_out.push_back(item);
    end
    output_target=env.sb.output_count+n-2;
    apb_access(8'h08,1,32'(cp|(pilot<<8)|(qam<<9)),4'hf,0,result);
    apb_access(8'h00,1,32'(9|(lp<<1)),4'hf,0,result);
    seq.start(env.axis.sequencer);
    wait(env.sb.output_count==output_target);repeat(3)@(negedge vif.core_clk);
    env.cov.sample_frame(cp,bit'(qam),bit'(pilot),bit'(lp),seq.chosen_gap);
    apb_access(8'h14,0,0,4'hf,0,result);
    if(result[3:0]!=1) `uvm_fatal("IRQ","missing or unexpected frame completion")
    apb_access(8'h14,1,1,4'h1,0,result);
   end
   $fclose(fd);
   // A nonzero prefix followed by an all-zero body makes any accidental
   // retention of prefix samples visible in the expected zero FFT output.
   apb_access(8'h00,1,32'hb,4'hf,0,result);
   for(int prefix=0;prefix<=32;prefix++)begin
    seq=wc_frame_sequence::type_id::create("cp_frame");
    seq.chosen_gap=0;
    for(int k=0;k<n+prefix;k++)begin
     item=wc_beat::type_id::create("cp_input");
     item.data=k<prefix ? 32'h70007000 : 32'h0;
     item.last=(k==n+prefix-1);
     seq.beats.push_back(item);env.sb.expected_in.push_back(item);
    end
    for(int k=2;k<n;k++)begin
     item=wc_beat::type_id::create("cp_expected");
     item.data=0;item.user={8'(k),4'h0};item.last=(k==n-1);
     env.sb.expected_out.push_back(item);
    end
    output_target=env.sb.output_count+n-2;
    apb_access(8'h08,1,32'(prefix),4'hf,0,result);
    seq.start(env.axis.sequencer);
    wait(env.sb.output_count==output_target);repeat(3)@(negedge vif.core_clk);
    env.cov.sample_frame(prefix,0,0,1,0);
    apb_access(8'h14,0,0,4'hf,0,result);
    if(result[3:0]!=1) `uvm_fatal("IRQ","missing or unexpected CP sweep completion")
    apb_access(8'h14,1,1,4'h1,0,result);
   end
   test_queued_configuration(n);
   apb_access(8'h0c,0,0,4'hf,0,result);
   if(result!=32'(count+35)) `uvm_fatal("COUNT","frame count mismatch")
   apb_access(8'h18,0,0,4'hf,0,result);
   if(result!=0) `uvm_fatal("COUNT","unexpected error count")
   `uvm_info("WAVECORE",$sformatf("PASS UVM golden_frames=%0d cp_sweep_frames=33 queued_frames=2 input=%0d output=%0d",count,env.sb.input_count,env.sb.output_count),UVM_LOW)
   phase.drop_objection(this);
  endtask
 endclass
endpackage
