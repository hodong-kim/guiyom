#include "capture_cue.h"
#include <assert.h>
#include <stdio.h>
static uint32_t pixels[320*240];
static void valid(void) {
    for(size_t n=0;n<320*240;++n)pixels[n]=0xffffff;
    for(unsigned y=50;y<=74;++y)for(unsigned x=30;x<=230;++x)
        if(x<=31||x>=229||y<=51||y>=73)pixels[y*320+x]=0xff00ff;
    for(unsigned y=57;y<63;++y)for(unsigned x=40;x<48;++x)pixels[y*320+x]=0;
}
static int check(void) {
    struct guiyom_sway_cue cue;
    return guiyom_sway_capture_cue(pixels,sizeof pixels,320,240,1280,0,20,40,259,231,&cue);
}
int main(void) {
    struct guiyom_sway_cue cue;
    valid();assert(check());
    valid();pixels[50*320+100]=0xffffff;assert(!check());
    valid();pixels[100*320+40]=0xff00ff;assert(!check());
    valid();pixels[60*320+35]=0xff00ff;assert(!check());
    valid();pixels[60*320+25]=0;assert(check()); /* unrelated chrome outside cue */
    valid();pixels[50*320+40]=0;assert(!check());
    valid();assert(!guiyom_sway_capture_cue(pixels,sizeof pixels,320,240,1280,0,30,40,259,231,&cue));
    valid();assert(!guiyom_sway_capture_cue(pixels,sizeof pixels,320,240,1280,0,20,50,259,231,&cue));
    for(size_t n=0;n<320*240;++n)pixels[n]=0xffffff;
    pixels[60*320+40]=0;assert(!check());
    valid();assert(!guiyom_sway_capture_cue(pixels,sizeof pixels,0,240,1280,0,20,40,259,231,&cue));
    assert(!guiyom_sway_capture_cue(pixels,sizeof pixels,UINT32_MAX,240,1280,0,20,40,259,231,&cue));
    assert(!guiyom_sway_capture_cue(pixels,1,320,240,1280,0,20,40,259,231,&cue));
    assert(!guiyom_sway_capture_cue(pixels,sizeof pixels,320,240,UINT32_MAX,0,20,40,259,231,&cue));
    valid();
    uint32_t padded[324*240],inverted[320*240];
    for(unsigned y=0;y<240;++y)for(unsigned x=0;x<324;++x)
        padded[y*324+x]=x<320?pixels[y*320+x]:0xffffff;
    for(unsigned y=0;y<240;++y)for(unsigned x=0;x<320;++x)
        inverted[(239-y)*320+x]=pixels[y*320+x];
    assert(guiyom_sway_capture_cue(padded,sizeof padded,320,240,1296,0,20,40,259,231,&cue));
    assert(guiyom_sway_capture_cue(inverted,sizeof inverted,320,240,1280,1,20,40,259,231,&cue));
    for(size_t n=0;n<320*240;++n)pixels[n]=0xffffff;
    for(unsigned k=0;k<2;++k) {
        unsigned left=30+k*110,right=left+100;
        for(unsigned y=50;y<=74;++y)for(unsigned x=left;x<=right;++x)
            if(x<=left+1||x>=right-1||y<=51||y>=73)pixels[y*320+x]=0xff00ff;
        for(unsigned y=57;y<63;++y)for(unsigned x=left+10;x<left+18;++x)pixels[y*320+x]=0;
    }
    assert(!check()); /* two complete disjoint cues cannot be merged */
    puts("PASS bounded closed captured focus cue positive and refusal cases");
    return 0;
}
