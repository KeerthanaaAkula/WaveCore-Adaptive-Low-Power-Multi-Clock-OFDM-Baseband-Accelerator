// Independent recursive DIT model, bit-exact integer arithmetic. C++17.
#include <algorithm>
#include <cmath>
#include <complex>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <vector>
struct IQ { int64_t i,q; };
static int64_t sat(int64_t x){return std::clamp<int64_t>(x,-32768,32767);}
static int64_t floor_div(int64_t x,int64_t y){return x>=0?x/y:-((-x+y-1)/y);}
static int64_t round_shift(int64_t x,unsigned s){return floor_div(x+(1LL<<(s-1)),1LL<<s);}
static IQ fft_coefficient(int k,int n){
  double angle=-2*std::acos(-1.)*k/n;
  return {sat(std::llround(std::cos(angle)*32768.)),sat(std::llround(std::sin(angle)*32768.))};
}
static std::vector<IQ> fft(const std::vector<IQ>& x){
  size_t n=x.size(); if(n==1)return {x.front()}; if(n==0 || (n&(n-1)))throw std::runtime_error("bad FFT size");
  std::vector<IQ> e,o; for(size_t k=0;k<n;k+=2){e.push_back(x[k]);o.push_back(x[k+1]);}
  e=fft(e);o=fft(o);std::vector<IQ> y(n);
  for(size_t k=0;k<n/2;k++){auto w=fft_coefficient(k,n);
    auto tr=round_shift(o[k].i*w.i-o[k].q*w.q,15);
    auto ti=round_shift(o[k].i*w.q+o[k].q*w.i,15);
    y[k]={sat(round_shift(e[k].i+tr,1)),sat(round_shift(e[k].q+ti,1))};
    y[k+n/2]={sat(round_shift(e[k].i-tr,1)),sat(round_shift(e[k].q-ti,1))};
  } return y;
}
static IQ unpack(uint32_t x){
  int64_t i=x&65535,q=x>>16;
  return {i>=32768?i-65536:i,q>=32768?q-65536:q};
}
static uint32_t pack(IQ x){return (uint32_t(x.q)&65535)<<16|(uint32_t(x.i)&65535);}
static int bits(IQ x,int qam){return qam ? (x.i<0)*8+(std::abs(x.i)>=512)*4+(x.q<0)*2+(std::abs(x.q)>=512) : (x.i<0)*2+(x.q<0);}
int main(int argc,char**argv){
 try{
  if(argc!=3)throw std::runtime_error("usage: golden N vectors.txt");
  int n=std::stoi(argv[1]), cases=0;
  std::ifstream f(argv[2]);if(!(f>>cases)||cases<1)throw std::runtime_error("invalid file");
  int count=0;
  for(int c=0;c<cases;c++){
   int cp,qam,pilot,lp,gap;if(!(f>>std::dec>>cp>>qam>>pilot>>lp>>gap))throw std::runtime_error("short header");
   std::vector<IQ> x;uint32_t w;
   for(int k=0;k<n+cp;k++){if(!(f>>std::hex>>w))throw std::runtime_error("short input");if(k>=cp)x.push_back(unpack(w));}
   auto z=fft(x);auto p=z[1];
   for(int k=2;k<n;k++){auto y=z[k];
    if(pilot)y={sat(round_shift(y.i*p.i+y.q*p.q,10)),sat(round_shift(y.q*p.i-y.i*p.q,10))};
    uint32_t want,user;if(!(f>>std::hex>>want>>user))throw std::runtime_error("short expected");
    if(pack(y)!=want||unsigned((k<<4)|bits(y,qam))!=user)throw std::runtime_error("mismatch case "+std::to_string(c)+" bin "+std::to_string(k));
    count++;
   }
  }
  std::cout<<"PASS C++ recursive fixed-point reference N="<<std::dec<<n<<" frames="<<cases<<" bins="<<count<<"\n";
 }catch(const std::exception& e){std::cerr<<e.what()<<"\n";return 1;}
}
