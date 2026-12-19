#!/usr/bin/env python3
"""Generate deterministic regression frames incl. saturated inputs and signed extremes."""
from pathlib import Path
import json,csv
from model import *
def make(n,count=128):
    rng=np.random.default_rng(20261219+n)
    out=Path("tests");out.mkdir(exist_ok=True)
    meta=[]
    with open(out/f"vectors_{n}.txt","w") as file:
        file.write(f"{count}\n")
        for c in range(count):
            cp=[0,1,8,16,32][c%5];qam=(c//5)%2;pilot=(c//10)%2;lp=(c//20)%2
            # Pilot disabled cases exercise correction bypass.
            phase=[0,.37,-.85,1.52,-2.3,3.1][(c//3)%6] if pilot else 0
            snr=[None,40,25,15,8][(c//7)%5]
            samples,bits,clipcount=tx(n,cp,qam,phase,snr,rng)
            if c in [120,121,122,123]:
                # Numerical extremes without pilot threshold interaction.
                pilot=0
                a=[(-32768,32767),(32767,-32768),(-1,0),(0,-1)]
                d=[a[int(rng.integers(0,4))] for _ in range(n)]
                samples=(d[-cp:]+d if cp else d)
            expected=receive(samples,cp,qam,pilot)
            # A deep-faded or noisy pilot is treated as an error in dedicated RTL tests.
            if expected is None:
                pilot=0;expected=receive(samples,cp,qam,pilot)
            gap=(c%4)
            file.write(f"{cp} {qam} {pilot} {lp} {gap}\n")
            for i,q in samples: file.write(f"{pack(i,q):08x}\n")
            for i,q,k,b in expected: file.write(f"{pack(i,q):08x} {(k<<4)|b:03x}\n")
            meta.append(dict(case=c,cp=cp,qam16=qam,pilot=pilot,lp=lp,gap=gap,phase=phase,snr=snr,clipped=clipcount))
    (out/f"cases_{n}.json").write_text(json.dumps(meta,indent=2)+"\n")
    print(f"{n}-point: {count} deterministic frames, {count*(n-2)} checked output bins")
if __name__=="__main__":
    make(64);make(128)
