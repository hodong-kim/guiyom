/* Test-fixture mapping ownership. No retry or field loss on failed release. */
#ifndef GUIYOM_SWAY_MAPPING_RELEASE_H
#define GUIYOM_SWAY_MAPPING_RELEASE_H
#include <stddef.h>

static inline int guiyom_sway_release_mapping(
    void **pixels, size_t *bytes, int (*unmap)(void *, size_t)) {
    if(!pixels || !bytes || !unmap)return -1;
    if(!*pixels)return *bytes==0?0:-1;
    if(!*bytes)return -1;
    if(unmap(*pixels,*bytes)!=0)return -1;
    *pixels=NULL;
    *bytes=0;
    return 0;
}
#endif
