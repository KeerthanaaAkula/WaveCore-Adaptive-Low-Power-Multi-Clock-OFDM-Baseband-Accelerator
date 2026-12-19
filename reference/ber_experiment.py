#!/usr/bin/env python3
"""Simulation-only AWGN BER/EVM and fixed vs floating FFT comparison.
Common seeds and identical quantized time-domain samples for both models.
"""
from model import *
import csv
from pathlib import Path
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
P=Path("reports");P.mkdir(exist_ok=True)
rows=[]
for qam in [0,1]:
 for snr in [0,5,10,15,20,25,30,35]:
  rng=np.random.default_rng(20261219)
  bits_total=0; e_fix=e_float=reject=clips=0; err=refpow=0.
  for frame in range(320):
   phase=float(rng.uniform(-np.pi,np.pi))
   x,b,clipn=tx(64,16,qam,phase,snr,rng);clips+=clipn
   yf=np.fft.fft([complex(i,q) for i,q in x[16:]])/64
   ideal=yf[2:]*np.conj(yf[1])/1024
   expected=receive(x,16,qam,True)
   bits_total+=len(b)*(4 if qam else 2)
   if expected is None:
    reject+=1
    # Treat rejected frame as lost information, separately count errors and rejects.
    e_fix+=len(b)*(4 if qam else 2)
   else:
    for (i,q,k,s),w in zip(expected,b):
     e_fix+=int(int(s)^int(w)).bit_count()
     err+=abs(complex(i,q)-ideal[k-2])**2;refpow+=abs(ideal[k-2])**2
   for z,w in zip(ideal,b):
    s=demap(z.real,z.imag,qam);e_float+=int(int(s)^int(w)).bit_count()
  rows.append(dict(modulation="16-QAM" if qam else "QPSK",snr_db=snr,frames=320,bits=bits_total,
     fixed_bit_errors_including_rejects=e_fix,float_bit_errors=e_float,rejected_frames=reject,clipped_time_samples=clips,
     fixed_ber=e_fix/bits_total,float_ber=e_float/bits_total,relative_fixed_vs_float_rms=(err/refpow)**.5 if refpow else None))
with open(P/"ber_experiment.csv","w",newline="") as f:
 w=csv.DictWriter(f,fieldnames=rows[0]);w.writeheader();w.writerows(rows)
fig,ax=plt.subplots(figsize=(8.5,4.8),layout="constrained")
for mod,color in [('QPSK','#1565c0'),('16-QAM','#b45309')]:
 rr=[r for r in rows if r['modulation']==mod]
 for name,style in [('fixed_ber','-o'),('float_ber','--x')]:
  # One-error plotting floor; zero-error points marked hollow, CSV keeps zero.
  y=[max(r[name],1/r['bits']) for r in rr]
  ax.semilogy([r['snr_db'] for r in rr],y,style,color=color,label=f"{mod} {'fixed' if 'fixed' in name else 'float'}")
  for r,v in zip(rr,y):
   if r[name]==0:ax.scatter(r['snr_db'],v,facecolors='white',edgecolors=color,zorder=5)
ax.set(title='Synthetic frame-aligned OFDM: AWGN sweep',xlabel='Time-domain SNR (dB)',ylabel='BER (zero shown at 1 / tested bits)')
ax.grid(True,which='both',alpha=.25);ax.legend();fig.savefig(P/"ber_experiment.png",dpi=160)
print(f"Completed {sum(r['frames'] for r in rows)} model-only frames; see CSV for exact BER and rejected frames.")
