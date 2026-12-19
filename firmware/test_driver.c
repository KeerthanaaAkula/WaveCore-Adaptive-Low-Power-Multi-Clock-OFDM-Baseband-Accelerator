#include "wavecore.h"
#include <assert.h>
#include <stdio.h>
typedef struct{uint32_t regs[10];unsigned fail;} model;
static uint32_t rd(void *p,uint32_t address){model*m=p;return m->regs[address/4];}
static void wr(void *p,uint32_t address,uint32_t val){model*m=p;
 if(address==WC_IRQ)m->regs[WC_IRQ/4]&=~val;
 else if(address==WC_CTRL){m->regs[WC_CTRL/4]=val&~WC_BIST_START;
  if(val&WC_BIST_START)m->regs[WC_IRQ/4]|=WC_BIST_DONE|(m->fail?WC_BIST_FAIL:0);
 }else m->regs[address/4]=val;
}
int main(void){
 model m={0};wc_bus b={&m,rd,wr};
 assert(wc_configure(b,33,1,0,1)==-1);
 assert(wc_configure(b,16,1,1,1)==0);assert(rd(&m,WC_CONFIG)==0x310);
 assert(wc_selftest(b,10)==0);m.fail=1;assert(wc_selftest(b,10)==-2);
 wc_start(b);assert(wc_selftest(b,10)==-1);assert(wc_wait_done(b,3)==-3);
 m.regs[WC_IRQ/4]=WC_FRAME_ERROR;assert(wc_wait_done(b,3)==-2);
 m.regs[WC_IRQ/4]=WC_DONE;assert(wc_wait_done(b,3)==0);wc_stop(b);assert(!(rd(&m,WC_CTRL)&WC_ENABLE));
 puts("PASS host C register-driver mock tests");
}
