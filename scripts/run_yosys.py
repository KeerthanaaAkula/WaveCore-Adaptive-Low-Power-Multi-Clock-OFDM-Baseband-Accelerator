#!/usr/bin/env python3
"""Reproduce structural check and pre-LUT XC7 partial mapping (no final timing)."""
import argparse,datetime,os,pathlib,subprocess
p=argparse.ArgumentParser();p.add_argument('--yosys',default=os.environ.get('YOSYS','yosys'));p.add_argument('--out');a=p.parse_args()
R=pathlib.Path(__file__).resolve().parents[1]
out=pathlib.Path(a.out).resolve() if a.out else R/'build'/('yosys_'+datetime.datetime.now().strftime('%Y%m%d_%H%M%S_%f'))
out.mkdir(parents=True,exist_ok=False)
head='rtl/wc_reset.sv rtl/wc_async_fifo.sv rtl/wc_twiddle.sv'
tail='rtl/wc_receiver.sv rtl/wc_apb.sv rtl/wavecore_top.sv'
for variant,fft in [('baseline','experiments/baseline/wc_fft.sv'),('banked','rtl/wc_fft.sv')]:
 command=f'read_verilog -sv {head} {fft} {tail}; synth_xilinx -family xc7 -top wavecore_top -flatten -noiopad -noclkbuf -run begin:map_ffs; stat'
 with open(out/f'partial_map_{variant}.log','w') as f:subprocess.run([a.yosys,'-p',command],cwd=R,stdout=f,stderr=subprocess.STDOUT,check=True)
with open(out/'structure.log','w') as f:
 subprocess.run([a.yosys,'-p',f'read_verilog -sv {head} rtl/wc_fft.sv {tail}; hierarchy -check -top wavecore_top; proc; opt; memory_collect; check -assert; stat'],cwd=R,stdout=f,stderr=subprocess.STDOUT,check=True)
print('PASS structural and partial mapping only:',out)
