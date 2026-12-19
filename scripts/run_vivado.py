#!/usr/bin/env python3
"""Vivado 2025.2 workflow; fail on missing PASS, missing output or command error."""
import argparse,datetime,os,pathlib,re,shutil,subprocess,sys
ROOT=pathlib.Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser()
p.add_argument("--mode",choices=["all","sim","uvm","impl","activity","power","board"],default="all")
p.add_argument("--part",default="xc7a35tcpg236-1");p.add_argument("--fft-size",type=int,choices=[64,128],default=64)
p.add_argument("--vivado-bin",default=os.environ.get("VIVADO_BIN",""))
p.add_argument("--out");p.add_argument("--board-xdc")
p.add_argument("--checkpoint",type=pathlib.Path,help="Matching synth_before_cdc.dcp in impl mode or post_route.dcp in power mode")
p.add_argument("--waves",action="store_true",help="Record nominal datapath waveforms")
p.add_argument("--pipelined",action="store_true",help="Evaluate the three-cycle FFT butterfly")
p.add_argument("--observe-ns",type=int,default=0,help="Pad activity simulations to this observation time in ns")
a=p.parse_args()
OUT=pathlib.Path(a.out).resolve() if a.out else ROOT/"build_vivado"/datetime.datetime.now().strftime("%Y%m%d_%H%M%S_%f")
OUT.mkdir(parents=True,exist_ok=False)
RTL=[str(ROOT/"rtl"/f"{x}.sv") for x in ("wc_reset","wc_async_fifo","wc_twiddle","wc_fft","wc_receiver","wc_apb","wavecore_top")]
SVA=str(ROOT/"verification/wc_protocol_sva.sv")
def exe(name):
 names=[name+".bat",name+".exe",name] if os.name=="nt" else [name]
 for n in names:
  if a.vivado_bin and (pathlib.Path(a.vivado_bin)/n).is_file():return str(pathlib.Path(a.vivado_bin)/n)
  found=shutil.which(n)
  if found:return found
 raise RuntimeError(f"Cannot locate {name}; pass --vivado-bin or add tools to PATH")
def run(tool,args,cwd,log,pass_marker=None):
 # Tcl treats backslashes in paths as escapes. Forward slashes also work
 # for Vivado's native Windows tools and avoid mangling Tcl batch paths.
 cmd=[exe(tool),*(arg.as_posix() if isinstance(arg,pathlib.Path) else str(arg) for arg in args)]
 # Windows .bat files need cmd; do not rely on where.exe or PATH lookup alone.
 if os.name=="nt" and cmd[0].lower().endswith(".bat"):
  cmd=[os.environ.get("COMSPEC","cmd.exe"),"/d","/c","call",*cmd]
 print("Running",tool,"->",log,flush=True)
 env=os.environ.copy()
 if tool=="vivado" and os.name=="nt":
  # Use the installed Tcl catalog when the Windows profile is read-only.
  env.setdefault("XILINX_LOCAL_USER_DATA","NO")
 with open(log,"w",encoding="utf8") as f:
  res=subprocess.run(cmd,cwd=cwd,env=env,stdout=f,stderr=subprocess.STDOUT)
 txt=log.read_text(errors="replace")
 if res.returncode or (pass_marker and pass_marker not in txt):
  raise RuntimeError(f"{tool} failed or PASS marker missing. See {log}")
 if pass_marker=="PASS UVM":
  if not re.search(r"UVM_ERROR\s*:\s*0\b",txt) or not re.search(r"UVM_FATAL\s*:\s*0\b",txt):
   raise RuntimeError(f"UVM reported an error/fatal; see {log}")
 return txt
def sim_folder(name):
 d=OUT/name;d.mkdir();shutil.copytree(ROOT/"tests",d/"tests");return d
def compile_sim(d,top,sources,params=None,uvm=False):
 lib=["-L","uvm"] if uvm else []
 # Vivado 2025.2 on Windows mis-parses both -generic_top N=<value> and
 # -testplusarg NAME=<value>. Compile a small, statically parameterized
 # wrapper instead. This also avoids shell-specific quoting differences.
 if params:
  configured_top=f"{top}_cfg"
  wrapper=d/f"{configured_top}.sv"
  overrides=", ".join(f".{key}({value})" for key,value in params.items())
  wrapper.write_text(
   ("" if uvm else "`timescale 1ns/1ps\n") +
   f"module {configured_top};\n"
   f"  {top} #({overrides}) i_test();\n"
   "endmodule\n",encoding="utf8")
  sources=[*sources,str(wrapper)]
  top=configured_top
 if uvm:
  # XSim's shipped UVM package has no explicit timescale. It is compatible
  # only when companion modules also use their default time unit. Keep the
  # checked-in RTL untouched and strip directives in a generated test copy.
  staged=d/"sources_without_timescale";staged.mkdir()
  clean=[]
  for index,source in enumerate(sources):
   src=pathlib.Path(source)
   dst=staged/f"{index:02d}_{src.name}"
   dst.write_text(src.read_text(encoding="utf8").replace("`timescale 1ns/1ps\n",""),encoding="utf8")
   clean.append(str(dst))
  sources=clean
 run("xvlog",["-sv",*lib,*sources],d,d/"compile.log")
 options=["-mt","2","-debug","off"] if uvm else ["-debug","typical"]
 run("xelab",[*lib,*options,f"work.{top}","-s","wc_sim"],d,d/"elab.log")
def sim():
 for name,params in [("nominal",{"N":a.fft_size}),("fast_input",{"N":a.fft_size,"SAMPLE_HALF":3,"CORE_HALF":7,"RNG_SEED":17})]:
  d=sim_folder("sim_"+name)
  compile_sim(d,"tb_wavecore",RTL+[SVA,str(ROOT/"tb/tb_wavecore.sv")],{**params,"PIPELINED":int(a.pipelined)})
  capture=["-tclbatch",ROOT/"scripts/xsim_waves.tcl","-wdb","wavecore.wdb"] if a.waves and name=="nominal" else ["-runall"]
  txt=run("xsim",["wc_sim",*capture,"-onfinish","quit","-onerror","quit"],d,d/"run.log","PASS data")
  if "PASS controls" not in txt or "PASS active reset" not in txt:
   raise RuntimeError("Control or active-reset regression missing")
 for top,src,mark,extra in [
  ("tb_fifo",[str(ROOT/"rtl/wc_async_fifo.sv"),str(ROOT/"tb/tb_fifo.sv")],"PASS async FIFO",[]),
  ("tb_burst",RTL+[SVA,str(ROOT/"tb/tb_burst.sv")],"PASS burst",[]),
  ("tb_testability",[str(ROOT/"rtl/wc_testability.sv"),str(ROOT/"tb/tb_testability.sv")],"PASS standalone",[]),
  ("tb_demo",RTL+[str(ROOT/"rtl/wc_demo_rom.sv"),str(ROOT/"rtl/wavecore_demo_top.sv"),str(ROOT/"tb/tb_demo.sv")],"PASS board-neutral",[])]:
  burst_params={"N":a.fft_size,"PIPELINED":int(a.pipelined)}
  t=sim_folder(top);compile_sim(t,top,src,burst_params if top=="tb_burst" else None)
  run("xsim",["wc_sim","-runall","-onfinish","quit","-onerror","quit"],t,t/"run.log",mark)
  if top=="tb_burst":
   stress=sim_folder("tb_burst_stress")
   compile_sim(stress,top,src,{**burst_params,"PERIOD":1})
   run("xsim",["wc_sim","-runall","-onfinish","quit","-onerror","quit"],stress,stress/"run.log",mark)
def uvm():
 d=sim_folder("uvm");v=ROOT/"verification/uvm"
 compile_sim(d,"tb_uvm",RTL+[SVA,str(v/"wc_vif.sv"),str(v/"wc_uvm_pkg.sv"),str(v/"tb_uvm.sv")],{"N":a.fft_size,"PIPELINED":int(a.pipelined)},True)
 run("xsim",["wc_sim","-runall","-onfinish","quit","-onerror","quit"],d,d/"run.log","PASS UVM")
def impl():
 d=OUT/"impl";d.mkdir()
 checkpoint=[]
 if a.mode=="impl" and a.checkpoint:
  if not a.checkpoint.is_file():raise RuntimeError(f"Checkpoint does not exist: {a.checkpoint}")
  checkpoint=[a.checkpoint.resolve()]
 run("vivado",["-mode","batch","-source",ROOT/"scripts/vivado_impl.tcl","-tclargs",a.part,a.fft_size,".",int(a.pipelined),*checkpoint],d,d/"console.log")
 if not (d/"FLOW_COMPLETED.txt").exists():raise RuntimeError("Vivado completion marker missing")
def activity(checkpoint=None):
 for profile,name in [(1,"baseline"),(2,"low_power")]:
  params={"N":a.fft_size,"PROFILE":profile,"PIPELINED":int(a.pipelined),"OBSERVATION_NS":a.observe_ns}
  x=sim_folder("power_"+name);compile_sim(x,"tb_wavecore",RTL+[SVA,str(ROOT/"tb/tb_wavecore.sv")],params)
  run("xsim",["wc_sim","-tclbatch",ROOT/"scripts/xsim_saif.tcl","-onfinish","stop","-onerror","quit"],x,x/"sim.log","PASS controls")
  saif=x/"activity.saif"
  if not saif.exists():raise RuntimeError("SAIF not written; inspect simulator log")
  if checkpoint:
   run("vivado",["-mode","batch","-source",ROOT/"scripts/vivado_power.tcl","-tclargs",checkpoint,saif,x/"power.rpt"],x,x/"power_console.log")
   if not (x/"power.rpt").is_file():raise RuntimeError("Missing Vivado power report")
def power():
 checkpoint=a.checkpoint.resolve() if a.checkpoint else OUT/"impl/post_route.dcp"
 if not checkpoint.is_file():
  if a.checkpoint:raise RuntimeError(f"Checkpoint does not exist: {checkpoint}")
  impl()
 activity(checkpoint)
def board():
 if not a.board_xdc:raise RuntimeError("Supply a completed --board-xdc for the exact board")
 xdc=pathlib.Path(a.board_xdc).resolve()
 if not xdc.is_file():raise RuntimeError("Board XDC does not exist")
 d=OUT/"board";d.mkdir()
 run("vivado",["-mode","batch","-source",ROOT/"scripts/vivado_board.tcl","-tclargs",a.part,xdc,d],d,d/"console.log")
try:
 print("Output:",OUT,flush=True)
 if a.mode in ("sim","all"):sim()
 if a.mode in ("impl","all"):impl()
 if a.mode in ("uvm","all"):uvm()
 if a.mode in ("power","all"):power()
 if a.mode=="activity":activity()
 if a.mode=="board":board()
 print("Requested tools completed. Inspect the reports for timing, CDC, power estimation confidence and DRC; this is not automatic sign-off.")
except Exception as e:
 print("STOP:",e,file=sys.stderr);sys.exit(1)
