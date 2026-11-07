#include "capture_wheel.h"
#include <assert.h>
#include <string.h>
#include <limits.h>
static void scene(uint32_t *p,int dy) {
    for(unsigned n=0;n<320*240;++n)p[n]=0xffffff;
    for(unsigned x=28;x<=230;++x)p[(100+dy)*320+x]=0x00ff00;
    for(unsigned y=112;y<=120;++y)for(unsigned x=35;x<75;++x)
        if((x+y)%3)p[(y+dy)*320+x]=0;
}
int main(void) {
    uint32_t a[320*240],b[320*240];struct guiyom_sway_wheel_motif m;int d;
    scene(a,0);scene(b,-40);assert(guiyom_sway_wheel_motif(a,&m));
    assert(guiyom_sway_wheel_translation(a,b,m,-1,&d)&&d==-40);
    assert(!guiyom_sway_wheel_translation(a,b,m,1,&d));
    assert(!guiyom_sway_wheel_translation(a,a,m,-1,&d));
    assert(guiyom_sway_wheel_motif(b,&m));
    assert(guiyom_sway_wheel_translation(b,a,m,1,&d)&&d==40);
    scene(b,-40);b[70*320+60]=0;assert(!guiyom_sway_wheel_translation(a,b,(struct guiyom_sway_wheel_motif){28,99,230,122},-1,&d));
    scene(b,-40);b[61*320+30]=0x00ff00;assert(!guiyom_sway_wheel_motif(b,&m));
    scene(b,-40);b[60*320+100]=0xffffff;assert(!guiyom_sway_wheel_motif(b,&m));
    for(unsigned n=0;n<320*240;++n)b[n]=0xffffff;
    assert(!guiyom_sway_wheel_motif(b,&m));
    scene(b,0);
    for(unsigned y=112;y<=120;++y)for(unsigned x=35;x<75;++x)b[y*320+x]=0;
    assert(!guiyom_sway_wheel_motif(b,&m)); /* solid block */
    scene(b,0);b[111*320+40]=0xffeeee;
    assert(!guiyom_sway_wheel_motif(b,&m)); /* non-white surround */
    scene(a,0);assert(guiyom_sway_wheel_motif(a,&m));scene(b,65);
    assert(!guiyom_sway_wheel_translation(a,b,m,1,&d));
    scene(b,-40);assert(guiyom_sway_wheel_motif(b,&m));a[115*320+40]=0x777777;
    assert(!guiyom_sway_wheel_translation(b,a,m,1,&d)); /* reverse corruption */
    scene(b,0);b[100*320+128]=0xffffff;
    assert(!guiyom_sway_wheel_motif(b,&m)); /* incomplete divider */
    scene(a,0);scene(b,-40);
    for(unsigned x=35;x<75;++x)if((x+115)%3) {
        a[115*320+x]=0x777777;b[75*320+x]=0x777777;
    }
    assert(guiyom_sway_wheel_motif(a,&m));
    assert(m.bottom==122&&guiyom_sway_wheel_translation(a,b,m,-1,&d));
    scene(b,0);
    for(unsigned y=112;y<=120;++y)for(unsigned x=35;x<75;++x)
        if((x+y)%3)b[y*320+x]=0xeeeeee;
    assert(!guiyom_sway_wheel_motif(b,&m)); /* no dark-core glyph evidence */
    struct guiyom_sway_disabled_target target;
    scene(b,0);assert(!guiyom_sway_disabled_target(b,&target));
    for(unsigned y=70;y<=80;++y)for(unsigned x=40;x<100;++x)
        if((x+y)%3)b[y*320+x]=0x00ffff;
    assert(guiyom_sway_disabled_target(b,&target));
    assert(b[target.y*320+target.x]==0x00ffff);
    b[120*320+40]=0x00ffff;assert(!guiyom_sway_disabled_target(b,&target));
    assert(!guiyom_sway_disabled_target(NULL,&target));
    assert(!guiyom_sway_wheel_motif(NULL,&m));
    scene(a,0);
    for(unsigned y=160;y<=169;++y)for(unsigned x=35;x<75;++x)
        if((x+y)%3)a[y*320+x]=0;
    for(unsigned y=192;y<=201;++y)for(unsigned x=35;x<75;++x)
        if((x+y)%5)a[y*320+x]=0;
    struct guiyom_sway_clip_reference clip;
    assert(guiyom_sway_clip_reference(a,40,&clip));
    memcpy(b,a,sizeof b);
    for(unsigned y=44;y<108;++y)for(unsigned x=clip.left;x<=clip.right;++x)b[y*320+x]=a[(y+120)*320+x];
    assert(guiyom_sway_clip_sample(a,b,clip));
    unsigned hitx,hity;
    assert(guiyom_sway_clip_hit(a,b,clip,0,&hitx,&hity)&&hity>40&&hity<44);
    assert(a[(hity+120)*320+hitx]<0x202020&&b[hity*320+hitx]==a[hity*320+hitx]);
    assert(guiyom_sway_clip_hit(a,b,clip,1,&hitx,&hity)&&hity>=44);
    assert(b[hity*320+hitx]==a[(hity+120)*320+hitx]);
    assert(!guiyom_sway_clip_hit(a,b,clip,2,&hitx,&hity));
    assert(!guiyom_sway_clip_hit(a,b,clip,1,NULL,&hity));
    assert(!guiyom_sway_clip_sample_shift(a,b,clip,80));
    assert(!guiyom_sway_clip_sample_shift(a,b,clip,UINT_MAX));
    b[42*320+40]=0;assert(!guiyom_sway_clip_sample(a,b,clip)); /* leaked ink */
    b[42*320+40]=a[42*320+40];b[46*320+40]^=0xffffff;
    assert(!guiyom_sway_clip_sample(a,b,clip)); /* missing inside ink */
    assert(!guiyom_sway_clip_sample(a,a,clip)); /* unchanged frame */
    assert(!guiyom_sway_clip_reference(a,42,&clip)); /* no split at wrong boundary */
    assert(!guiyom_sway_clip_reference(NULL,40,&clip));
    assert(!guiyom_sway_clip_reference(a,UINT_MAX,&clip));
    assert(guiyom_sway_clip_reference(a,40,&clip));
    struct guiyom_sway_clip_reference malformed=clip;
    malformed.popup_top=UINT_MAX;assert(!guiyom_sway_clip_sample(a,b,malformed));
    malformed=clip;malformed.top=malformed.bottom+1;assert(!guiyom_sway_clip_sample(a,b,malformed));
    malformed=clip;malformed.viewport_top=UINT_MAX;assert(!guiyom_sway_clip_sample(a,b,malformed));
    malformed=clip;malformed.witness_top=malformed.witness_bottom+1;assert(!guiyom_sway_clip_sample(a,b,malformed));
    return 0;
}
