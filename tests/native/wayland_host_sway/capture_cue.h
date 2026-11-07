#ifndef GUIYOM_SWAY_CAPTURE_CUE_H
#define GUIYOM_SWAY_CAPTURE_CUE_H
#include <stddef.h>
#include <stdint.h>
struct guiyom_sway_cue { uint32_t left,top,right,bottom,x,y; };
static inline uint32_t guiyom_sway_cue_pixel(const uint32_t *pixels,
    uint32_t stride,uint32_t height,int inverted,uint32_t x,uint32_t y) {
    return pixels[(size_t)(inverted?height-1-y:y)*(stride/4)+x]&0xffffffu;
}
/* Fixture-only raster oracle. No widget storage or requested Action identity.
 * The deliberately rectangular two-pixel focus cue must be fully closed. */
static inline int guiyom_sway_capture_cue(const uint32_t *pixels,size_t bytes,
    uint32_t width,uint32_t height,uint32_t stride,int inverted,
    uint32_t px,uint32_t py,uint32_t pr,uint32_t pb,struct guiyom_sway_cue *out) {
    if(!pixels||!out||!width||!height||width>1280||height>720||
       stride%4||stride<width*4||stride>1280*4||bytes<(size_t)stride*height||
       (inverted!=0&&inverted!=1)||px>=pr||py>=pb||pr>=width||pb>=height)return 0;
    uint32_t left=width,top=height,right=0,bottom=0,count=0;
    for(uint32_t y=0;y<height;++y)for(uint32_t x=0;x<width;++x)
        if(guiyom_sway_cue_pixel(pixels,stride,height,inverted,x,y)==0xff00ff) {
            ++count;
            if(x<left)left=x;
            if(x>right)right=x;
            if(y<top)top=y;
            if(y>bottom)bottom=y;
        }
    if(!count||left<=px||right>=pr||top<=py||bottom>=pb||
       right-left<100||right-left>238||bottom-top<8||bottom-top>48)return 0;
    uint32_t ink=0;
    for(uint32_t y=top;y<=bottom;++y)for(uint32_t x=left;x<=right;++x) {
        uint32_t p=guiyom_sway_cue_pixel(pixels,stride,height,inverted,x,y);
        int edge=(x==left||x==right||y==top||y==bottom)&&x>=left&&x<=right;
        if(edge&&p!=0xff00ff)return 0;
        if(p==0xff00ff && x>left+1&&x+1<right&&y>top+1&&y+1<bottom)return 0;
        if(p<0x202020) {
            if(x<=left+2||x+2>=right||y<=top+2||y+2>=bottom)return 0;
            ++ink;
        }
    }
    if(ink<12)return 0;
    *out=(struct guiyom_sway_cue){left,top,right,bottom,left+(right-left)/2,top+(bottom-top)/2};
    return 1;
}
#endif
