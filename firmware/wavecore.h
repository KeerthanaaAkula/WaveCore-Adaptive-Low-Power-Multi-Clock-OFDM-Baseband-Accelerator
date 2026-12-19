#ifndef WAVECORE_H
#define WAVECORE_H
#include <stdint.h>
#include <stddef.h>
enum { WC_CTRL=0x00,WC_STATUS=0x04,WC_CONFIG=0x08,WC_FRAMES=0x0c,WC_CYCLES=0x10,
 WC_IRQ=0x14,WC_ERRORS=0x18,WC_BUTTERFLIES=0x1c,WC_ACTIVITY=0x20,WC_SIZE=0x24 };
enum { WC_ENABLE=1, WC_LOW_POWER=2, WC_BIST_START=4, WC_IRQ_ENABLE=8 };
enum { WC_DONE=1, WC_FRAME_ERROR=2, WC_BIST_DONE=4, WC_BIST_FAIL=8 };
typedef uint32_t (*wc_read_fn)(void*,uint32_t);
typedef void (*wc_write_fn)(void*,uint32_t,uint32_t);
typedef struct {void *ctx;wc_read_fn read;wc_write_fn write;} wc_bus;
// Configuration applies at next frame boundary. Configure with disabled core
// when there must be no queued frame with the old configuration.
static inline int wc_configure(wc_bus b,unsigned cp,unsigned pilot,unsigned qam16,unsigned low_power){
 if(cp>32||pilot>1||qam16>1||low_power>1)return -1;
 b.write(b.ctx,WC_CTRL,(low_power?WC_LOW_POWER:0)|WC_IRQ_ENABLE);
 if(b.read(b.ctx,WC_STATUS)&1)return -2;
 b.write(b.ctx,WC_CONFIG,cp|(pilot<<8)|(qam16<<9));
 return 0;
}
static inline int wc_start(wc_bus b){
 uint32_t v=b.read(b.ctx,WC_CTRL);
 b.write(b.ctx,WC_CTRL,v|WC_ENABLE);return 0;
}
static inline void wc_stop(wc_bus b){b.write(b.ctx,WC_CTRL,b.read(b.ctx,WC_CTRL)&~(uint32_t)WC_ENABLE);}
static inline int wc_wait_done(wc_bus b,unsigned poll_limit){
 while(poll_limit--){uint32_t flags=b.read(b.ctx,WC_IRQ);
  if(flags&WC_FRAME_ERROR){b.write(b.ctx,WC_IRQ,WC_FRAME_ERROR);return -2;}
  if(flags&WC_DONE){b.write(b.ctx,WC_IRQ,WC_DONE);return 0;}
 }return -3;
}
static inline int wc_selftest(wc_bus b,unsigned poll_limit){
 uint32_t v=b.read(b.ctx,WC_CTRL);
 if((v&WC_ENABLE)||(b.read(b.ctx,WC_STATUS)&1))return -1;
 b.write(b.ctx,WC_IRQ,WC_BIST_DONE|WC_BIST_FAIL);
 b.write(b.ctx,WC_CTRL,v|WC_BIST_START);
 while(poll_limit--){uint32_t flags=b.read(b.ctx,WC_IRQ);
  if(flags&WC_BIST_DONE){b.write(b.ctx,WC_IRQ,WC_BIST_DONE|WC_BIST_FAIL);return flags&WC_BIST_FAIL?-2:0;}
 }return -3;
}
#endif
