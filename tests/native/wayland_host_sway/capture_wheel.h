#ifndef GUIYOM_SWAY_CAPTURE_WHEEL_H
#define GUIYOM_SWAY_CAPTURE_WHEEL_H
#include <stdint.h>
#include <stddef.h>
/* Test-only exact motif. Pixels are normalized RGB, fixed 320x240 scene.
 * The one green divider and following positive non-solid ink must be complete;
 * no private row geometry, guessed label identity or clipped-marker inference. */
struct guiyom_sway_wheel_motif { unsigned left,top,right,bottom; };
static inline int guiyom_sway_wheel_motif(const uint32_t *p,
    struct guiyom_sway_wheel_motif *out) {
    if(!p||!out)return 0;
    unsigned l=320,r=0,y=240,n=0;
    for(unsigned row=0;row<240;++row)for(unsigned x=0;x<320;++x)
        if((p[row*320+x]&0xffffffu)==0x00ff00) {
            if(y!=240&&y!=row)return 0;
            y=row;if(x<l)l=x;if(x>r)r=x;++n;
        }
    if(!n||r-l<100||r-l>230||n!=r-l+1||l<8||r>=312||y<9||y>=190)return 0;
    unsigned first=240,last=0,ink=0,dark=0,inkleft=320,inkright=0;
    for(unsigned row=y+1;row<y+49&&row<232;++row) {
        unsigned count=0;
        for(unsigned x=l+2;x+2<r;++x) {
            uint32_t q=p[row*320+x]&0xffffffu;
            /* A font row may contain antialias-only grey, not a dark core. */
            if(q!=0xffffffu&&(q&255u)==((q>>8)&255u)&&(q&255u)==((q>>16)&255u)) {
                ++count;if(q<0x202020)++dark;if(x<inkleft)inkleft=x;if(x>inkright)inkright=x;
            }
        }
        if(count){if(first==240)first=row;last=row;ink+=count;}
        else if(first!=240)break;
    }
    if(first==240||last-first<3||last-first>28||ink<12||ink>2000||dark<12)return 0;
    unsigned gaps=0;
    for(unsigned row=first;row<=last;++row)for(unsigned x=inkleft;x<=inkright;++x) {
        uint32_t q=p[row*320+x]&0xffffffu;
        if(q==0xffffffu)++gaps;
        if((q&255u)!=((q>>8)&255u)||(q&255u)!=((q>>16)&255u))return 0;
    }
    if(gaps<12)return 0;
    /* Require genuine white surround, not arbitrary colored fill or solid ink. */
    for(unsigned x=l;x<=r;++x)
        if((p[(first-1)*320+x]&0xffffffu)!=0xffffffu||
           (p[(last+2)*320+x]&0xffffffu)!=0xffffffu)return 0;
    *out=(struct guiyom_sway_wheel_motif){l,y-1,r,last+2};
    return 1;
}
static inline int guiyom_sway_wheel_translation(const uint32_t *before,
    const uint32_t *after,struct guiyom_sway_wheel_motif m,int sign,int *shift) {
    if(!before||!after||!shift||(sign!=1&&sign!=-1)||
       m.left>=m.right||m.right>=320||m.top>=m.bottom||m.bottom>=240)return 0;
    struct guiyom_sway_wheel_motif current;
    if(!guiyom_sway_wheel_motif(after,&current))return 0;
    int dy=(int)current.top-(int)m.top;
    if(dy*sign<1||dy*sign>64||current.left!=m.left||current.right!=m.right||
       (int)current.bottom!=(int)m.bottom+dy)return 0;
    unsigned different=0;
    for(unsigned y=m.top;y<=m.bottom;++y)for(unsigned x=m.left;x<=m.right;++x) {
        int yy=(int)y+dy;if(yy<0||yy>=240)return 0;
        if((before[y*320+x]&0xffffffu)!=(after[(unsigned)yy*320+x]&0xffffffu))return 0;
        if((before[y*320+x]&0xffffffu)!=(after[y*320+x]&0xffffffu))++different;
    }
    if(different<12)return 0;
    *shift=dy;return 1;
}
struct guiyom_sway_disabled_target { unsigned left,top,right,bottom,x,y; };
/* Exact public-theme cyan glyph pixels identify the single visible disabled
 * row in the deliberately initial-origin model. Choose a positive pixel,
 * never the white bounding-box center. Multiple separated rows reject. */
static inline int guiyom_sway_disabled_target(const uint32_t *p,
    struct guiyom_sway_disabled_target *out) {
    if(!p||!out)return 0;
    unsigned l=320,t=240,r=0,b=0,count=0;
    for(unsigned y=0;y<240;++y)for(unsigned x=0;x<320;++x)
        if((p[y*320+x]&0xffffffu)==0x00ffffu) {
            ++count;if(x<l)l=x;if(x>r)r=x;if(y<t)t=y;if(y>b)b=y;
        }
    if(count<12||l<8||r>=312||t<8||b>=232||r-l<20||r-l>220||b-t<3||b-t>28)return 0;
    unsigned cx=l+(r-l)/2,cy=t+(b-t)/2,best=640,bx=0,by=0;
    for(unsigned y=t;y<=b;++y)for(unsigned x=l;x<=r;++x)
        if((p[y*320+x]&0xffffffu)==0x00ffffu) {
            unsigned distance=(x>cx?x-cx:cx-x)+(y>cy?y-cy:cy-y);
            if(distance<best){best=distance;bx=x;by=y;}
        }
    if(best==640)return 0;
    *out=(struct guiyom_sway_disabled_target){l,t,r,b,bx,by};return 1;
}
/* B3's fixed scene: source-pinned 4px root inset at public unit display scale.
 * Two captured glyph bands: one will straddle that boundary, the other remains
 * fully inside and independently proves the actual 120px movement. */
struct guiyom_sway_clip_reference {
    unsigned left,right,top,bottom,witness_top,witness_bottom,popup_top,viewport_top;
};
static inline unsigned guiyom_sway_grey_row(const uint32_t *p,unsigned y,unsigned l,unsigned r) {
    unsigned n=0;
    for(unsigned x=l;x<=r;++x) {
        uint32_t q=p[y*320+x]&0xffffffu;
        if(q!=0xffffffu&&(q&255u)==((q>>8)&255u)&&(q&255u)==((q>>16)&255u))++n;
    }
    return n;
}
static inline int guiyom_sway_clip_reference(const uint32_t *p,unsigned popup_top,
    struct guiyom_sway_clip_reference *out) {
    struct guiyom_sway_wheel_motif m;
    if(!p||!out||popup_top>48||!guiyom_sway_wheel_motif(p,&m))return 0;
    unsigned edge=popup_top+4,l=m.left+2,r=m.right-2;
    unsigned top=0,bottom=0,wt=0,wb=0,splits=0;
    for(unsigned y=edge;y<popup_top+188;) {
        if(!guiyom_sway_grey_row(p,y,l,r)){++y;continue;}
        unsigned a=y;
        while(y+1<popup_top+188&&guiyom_sway_grey_row(p,y+1,l,r))++y;
        unsigned b=y++;
        if(a<edge+120&&b>=edge+120){top=a;bottom=b;++splits;}
        else if(splits==1&&!wt&&a>bottom){wt=a;wb=b;}
    }
    if(splits!=1||!wt||top<popup_top+120||bottom-top<3||bottom-top>28||wb-wt<3||wb-wt>28||wt<edge+124)return 0;
    unsigned outside=0,inside=0,witness=0,gaps=0;
    for(unsigned y=top;y<=bottom;++y)for(unsigned x=l;x<=r;++x) {
        uint32_t q=p[y*320+x]&0xffffffu;
        if(q<0x202020) {
            if(y<edge+120) {
                if(q==(p[(y-120)*320+x]&0xffffffu))return 0;
                ++outside;
            } else ++inside;
        }
    }
    for(unsigned y=wt;y<=wb;++y)for(unsigned x=l;x<=r;++x) {
        uint32_t q=p[y*320+x]&0xffffffu;
        if(q<0x202020)++witness;
        if(q==0xffffffu)++gaps;
    }
    if(outside<4||inside<4||witness<12||gaps<12)return 0;
    *out=(struct guiyom_sway_clip_reference){l,r,top,bottom,wt,wb,popup_top,edge};return 1;
}
static inline int guiyom_sway_clip_sample_shift(const uint32_t *base,const uint32_t *now,
    struct guiyom_sway_clip_reference m,unsigned distance) {
    if((distance!=80&&distance!=120)||!base||!now||m.right>=320||m.left>=m.right||m.bottom>=240||
       m.witness_bottom>=240||m.witness_top>m.witness_bottom||m.top>m.bottom||
       m.popup_top>48||m.viewport_top>=240||m.viewport_top!=m.popup_top+4||
       m.top<m.popup_top+120||m.top>=m.viewport_top+120||m.bottom<m.viewport_top+120||
       m.witness_top<m.bottom+1||m.witness_top<m.viewport_top+124)return 0;
    unsigned matches=0,matched=0;
    for(unsigned dy=1;dy<=160;++dy) {
        if(m.witness_top<dy+m.viewport_top+4)continue;
        int equal=1;
        for(unsigned y=m.witness_top;y<=m.witness_bottom&&equal;++y)
            for(unsigned x=m.left;x<=m.right;++x)
                if((base[y*320+x]&0xffffffu)!=(now[(y-dy)*320+x]&0xffffffu)){equal=0;break;}
        if(equal){++matches;matched=dy;}
    }
    if(matches!=1||matched!=distance)return 0;
    for(unsigned y=m.top;y<=m.bottom;++y)for(unsigned x=m.left;x<=m.right;++x) {
        unsigned yy=y-distance;
        uint32_t expected=(yy<m.viewport_top?base[yy*320+x]:base[y*320+x])&0xffffffu;
        if((now[yy*320+x]&0xffffffu)!=expected)return 0;
    }
    for(unsigned y=m.popup_top;y<m.viewport_top;++y)for(unsigned x=m.left;x<=m.right;++x)
        if((base[y*320+x]&0xffffffu)!=(now[y*320+x]&0xffffffu))return 0;
    return 1;
}
static inline int guiyom_sway_clip_sample(const uint32_t *base,const uint32_t *now,
    struct guiyom_sway_clip_reference m) {
    return guiyom_sway_clip_sample_shift(base,now,m,120);
}
/* Retained positive glyph pixels, never a guessed blank-row center. */
static inline int guiyom_sway_clip_hit(const uint32_t *base,const uint32_t *now,
    struct guiyom_sway_clip_reference m,int inside,unsigned *x,unsigned *y) {
    if(!x||!y||(inside!=0&&inside!=1)||!guiyom_sway_clip_sample(base,now,m))return 0;
    for(unsigned row=m.top;row<=m.bottom;++row) {
        unsigned yy=row-120;
        if(yy<=m.popup_top||((yy>=m.viewport_top)?1:0)!=inside)continue;
        for(unsigned col=m.left;col<=m.right;++col)
            if((base[row*320+col]&0xffffffu)<0x202020) {
                *x=col;*y=yy;return 1;
            }
    }
    return 0;
}
#endif
