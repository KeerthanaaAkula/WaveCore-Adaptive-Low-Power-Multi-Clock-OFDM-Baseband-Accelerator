#!/usr/bin/env python3
import os, pathlib, subprocess, tempfile, sys
r=pathlib.Path(__file__).resolve().parents[1]
def run(cmd):subprocess.run(cmd,cwd=r,check=True)
run([sys.executable,"reference/make_vectors.py"])
run([sys.executable,"reference/make_demo_rom.py"])
with tempfile.TemporaryDirectory() as d:
 exe=str(pathlib.Path(d)/("golden.exe" if os.name=="nt" else "golden"))
 run([os.environ.get("CXX","g++"),"-std=c++17","-O2","-Wall","-Wextra","reference/golden.cpp","-o",exe])
 for n in [64,128]:run([exe,str(n),f"tests/vectors_{n}.txt"])
exe=None
run([sys.executable,"reference/ber_experiment.py"])
