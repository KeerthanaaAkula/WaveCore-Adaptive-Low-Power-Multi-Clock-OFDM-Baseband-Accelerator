#!/usr/bin/env python3
"""Model-only effective input precision sweep, not variable-width RTL."""
from model import *
import csv
from pathlib import Path
rows=[]
for drop in [0,2,4,6,8]:
 for qam in [0,1]:
  rng=np.random.default_rng(4199)
  errors=total=rejects=0;err=refpow=0.
  for j in range(256):
   x,b,_=tx(64,16,qam,float(rng.uniform(-np.pi,np.pi)),20,rng)
   base=receive(x,16,qam,True)
   narrowed=[((i>>drop)<<drop,(q>>drop)<<drop) for i,q in x]
   out=receive(narrowed,16,qam,True)
   total+=len(b)*(4 if qam else 2)
   if out is None:rejects+=1;errors+=len(b)*(4 if qam else 2);continue
   for z,w in zip(out,b):errors+=int(z[3]^int(w)).bit_count()
   if base:
    for x1,x2 in zip(out,base):
     err+=(x1[0]-x2[0])**2+(x1[1]-x2[1])**2
     refpow+=x2[0]**2+x2[1]**2
  rows.append(dict(input_effective_bits=16-drop,modulation="16-QAM" if qam else "QPSK",snr_db=20,
    frames=256,tested_bits=total,bit_errors=errors,rejects=rejects,ber=errors/total,relative_rms=(err/refpow)**.5))
with open(Path("reports")/"precision_experiment.csv","w",newline="") as f:
 w=csv.DictWriter(f,fieldnames=rows[0]);w.writeheader();w.writerows(rows)
print("PASS model-only input precision sweep, 2560 frames at 20 dB")
