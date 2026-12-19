"""Bit-exact WaveCore model and independent floating-point transmitter.
I/Q are signed integer samples, with the 16-bit storage interpreted as Q1.15.
The LUT has Q1.15 coefficients; each FFT stage rounds/scales by 2.
"""
import math
import numpy as np
def clip(x): return max(-32768,min(32767,int(x)))
def quant(x): return clip(round(float(x)))
def twiddle(k,n):
    return (clip(round(math.cos(2*math.pi*k/n)*32768)),
            clip(round(-math.sin(2*math.pi*k/n)*32768)))
def rev(i,b): return int(f"{i:0{b}b}"[::-1],2)
def fft_fixed(samples):
    n=len(samples); l=n.bit_length()-1
    a=[samples[rev(i,l)] for i in range(n)]
    for half in (1<<i for i in range(l)):
        for base in range(0,n,2*half):
            for j in range(half):
                ar,ai=a[base+j]; br,bi=a[base+j+half]
                wr,wi=twiddle(j,2*half)
                tr=(br*wr-bi*wi+16384)>>15
                ti=(br*wi+bi*wr+16384)>>15
                a[base+j]=(clip((ar+tr+1)>>1),clip((ai+ti+1)>>1))
                a[base+j+half]=(clip((ar-tr+1)>>1),clip((ai-ti+1)>>1))
    return a
def demap(i,q,qam):
    return ((i<0)*8+(abs(i)>=512)*4+(q<0)*2+(abs(q)>=512)) if qam else ((i<0)*2+(q<0))
def receive(samples,cp,qam,pilot):
    a=fft_fixed(samples[cp:])
    pi,pq=a[1]
    if pilot and abs(pi)<128 and abs(pq)<128: return None
    o=[]
    for k,(i,q) in enumerate(a[2:],2):
        if pilot: i,q=clip((i*pi+q*pq+512)>>10),clip((q*pi-i*pq+512)>>10)
        o.append((i,q,k,demap(i,q,qam)))
    return o
def tx(n,cp,qam,phase,snr,rng):
    """Synthetic frame-aligned OFDM; one pilot and DC null, no standard mapping."""
    bits=rng.integers(0,16 if qam else 4,n-2)
    const=[]
    for b in bits:
        if qam:
            i=(-1 if b&8 else 1)*(768 if b&4 else 256)
            q=(-1 if b&2 else 1)*(768 if b&1 else 256)
        else: i=(-1 if b&2 else 1)*768;q=(-1 if b&1 else 1)*768
        const.append(complex(i,q))
    spec=np.array([0,1024,*const])
    x=np.fft.ifft(spec)*n*np.exp(1j*phase)
    if snr is not None:
        power=np.mean(np.abs(x)**2)
        sigma=np.sqrt(power/(2*10**(snr/10)))
        x=x+sigma*(rng.normal(size=n)+1j*rng.normal(size=n))
    clipped=int(np.count_nonzero((x.real>32767)|(x.real<-32768)|(x.imag>32767)|(x.imag<-32768)))
    iq=[(quant(z.real),quant(z.imag)) for z in x]
    return (iq[-cp:]+iq if cp else iq),bits,clipped
def pack(i,q): return ((q&65535)<<16)|(i&65535)
def unpack(x):
    a,b=x&65535,(x>>16)&65535
    return (a-65536 if a&32768 else a,b-65536 if b&32768 else b)
