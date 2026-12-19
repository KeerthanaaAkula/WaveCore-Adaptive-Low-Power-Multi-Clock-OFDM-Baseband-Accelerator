#!/usr/bin/env python3
"""Hamming transitions on named RTL nets only; not gate-level activity or watts."""
import argparse,csv,re
from pathlib import Path
NAMES={"ar","ai","br","bi","p0","p1","p2","p3","tr","ti","sum_i","sum_q","diff_i","diff_q"}
def count(path):
    names={}; prev={}; counts={}; scopes=[];duration=0
    with open(path) as f:
        for line in f:
            v=line.strip().split()
            if not v: continue
            if v[0]=="$scope":scopes.append(v[2])
            elif v[0]=="$upscope":scopes.pop()
            elif v[0]=="$var" and scopes[-3:]==["dut","rx","fft"] and v[4] in NAMES:
                names[v[3]]=v[4];counts[v[4]]=0
            elif v[0]=="$enddefinitions":break
        if set(names.values())!=NAMES:raise ValueError(f"Missing nets: {NAMES-set(names.values())}")
        for line in f:
            if line[0]=="#":duration=int(line[1:]);continue
            if line[0]!="b":continue
            val,code=line[1:].split()
            if code in names and not any(c in val.lower() for c in "xz"):
                value=int(val,2);old=prev.get(code,value)
                counts[names[code]]+=(old^value).bit_count();prev[code]=value
    return duration,counts
if __name__=="__main__":
 ap=argparse.ArgumentParser();ap.add_argument("baseline");ap.add_argument("optimized");ap.add_argument("--out",default="reports/toggle_compare.csv");args=ap.parse_args()
 d1,a=count(args.baseline);d2,b=count(args.optimized)
 if d1!=d2:raise SystemExit("Trace lengths differ, comparison requires matched stimulus.")
 with open(args.out,"w",newline="") as f:
  w=csv.writer(f);w.writerow(["net","baseline_bit_transitions","optimized_bit_transitions","reduction_percent"])
  for k in sorted(a):w.writerow([k,a[k],b[k],round(100*(a[k]-b[k])/max(a[k],1),2)])
  w.writerow(["selected_nets_total",sum(a.values()),sum(b.values()),round(100*(sum(a.values())-sum(b.values()))/sum(a.values()),2)])
 print("Matched VCD duration (trace ticks)",d1,"selected-net transitions",sum(a.values()),"->",sum(b.values()))
