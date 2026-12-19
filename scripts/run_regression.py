#!/usr/bin/env python3
"""Portable Verilator procedural regression. Run from any directory."""
import argparse,datetime,os,pathlib,shutil,subprocess
R=pathlib.Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument("--verilator",default=os.environ.get("VERILATOR","verilator"))
p.add_argument("--jobs",type=int,default=4);p.add_argument("--out");p.add_argument("--profiles",action="store_true");a=p.parse_args()
out=pathlib.Path(a.out).resolve() if a.out else R/"build"/datetime.datetime.now().strftime("%Y%m%d_%H%M%S_%f")
out.mkdir(parents=True,exist_ok=False)
rtl=[str(x) for x in sorted((R/"rtl").glob("*.sv"))]
sva=str(R/"verification/wc_protocol_sva.sv")
def run(cmd,log,marker=None):
 print(log.name,flush=True)
 with open(log,"w") as f:subprocess.run(cmd,cwd=R,stdout=f,stderr=subprocess.STDOUT,check=True)
 if marker and marker not in log.read_text(errors="replace"):raise RuntimeError(f"Missing PASS: {log}")
def build(top,label,args=(),trace=False):
 d=out/label;src=str(R/"tb"/(top+".sv"))
 run([a.verilator,"--binary","--timing","--assert","-j",str(a.jobs),"-Wno-fatal",*(["--trace"] if trace else []),
 "--top-module",top,"--Mdir",str(d),*args,*rtl,sva,src],out/f"compile_{label}.log")
 return str(d/("V"+top+(".exe" if os.name=="nt" else "")))
for n,clocks in [(64,[("nominal",[]),("fast_input",["+SAMPLE_HALF=3","+CORE_HALF=7","+SEED=17"]),("slow_input",["+SAMPLE_HALF=13","+CORE_HALF=5","+SEED=931"])]),(128,[("nominal",[]),("fast_input",["+SAMPLE_HALF=7","+CORE_HALF=11","+SEED=19"])])]:
 b=build("tb_wavecore",f"fft{n}",[f"-GN={n}"],trace=a.profiles and n==64)
 for tag,extra in clocks:
  log=out/f"rtl_{n}_{tag}.log"; run([b,*extra],log,"PASS data")
  if "PASS controls" not in log.read_text():raise RuntimeError("control regression failed")
 if a.profiles and n==64:
  for profile,name in [(1,"baseline"),(2,"low_power")]:
   run([b,f"+PROFILE={profile}",f"+VCD={out/name}.vcd"],out/f"profile_{name}.log","PASS controls")
  run([os.environ.get("PYTHON","python3"),str(R/"experiments/toggle_compare.py"),str(out/"baseline.vcd"),str(out/"low_power.vcd"),"--out",str(out/"toggle_compare.csv")],out/"toggles.log")
for top,marker in [("tb_fifo","PASS async FIFO"),("tb_burst","PASS burst"),("tb_testability","PASS standalone"),("tb_demo","PASS board-neutral")]:
 b=build(top,top);run([b],out/(top+".log"),marker)
 if top=="tb_burst":run([b,"+PERIOD=1"],out/"burst_stress.log",marker)
print("PASS procedural regression. Logs:",out)
