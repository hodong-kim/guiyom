#define _POSIX_C_SOURCE 200809L
#include "mapping_release.h"
#include <errno.h>
#include <stdio.h>
#include <sys/mman.h>
#include <unistd.h>

static unsigned refused_calls;
static void *expected_address;
static size_t expected_bytes;
static int wrong_arguments;
static int refuse_unmap(void *address,size_t bytes) {
    ++refused_calls;
    if(address!=expected_address || bytes!=expected_bytes)wrong_arguments=1;
    errno=ENOMEM;
    return -1;
}
static void *mapping(size_t bytes) {
    FILE *file=tmpfile();
    if(!file)return NULL;
    if(ftruncate(fileno(file),(off_t)bytes)) {fclose(file);return NULL;}
    void *result=mmap(NULL,bytes,PROT_READ|PROT_WRITE,MAP_SHARED,fileno(file),0);
    int failed=fclose(file);
    if(result==MAP_FAILED)return NULL;
    if(failed || !result) {munmap(result,bytes);return NULL;}
    return result;
}
#define CHECK(test) do { if(!(test)) {fprintf(stderr,"FAIL mapping-release line %d\n",__LINE__);return 1;} } while(0)
int main(void) {
    size_t bytes=4096;
    void *pixels=mapping(bytes);
    CHECK(pixels);
    expected_address=pixels;expected_bytes=bytes;
    ((volatile unsigned char*)pixels)[0]=17;
    errno=0;
    CHECK(guiyom_sway_release_mapping(&pixels,&bytes,refuse_unmap)==-1);
    CHECK(errno==ENOMEM && refused_calls==1 && !wrong_arguments);
    CHECK(pixels==expected_address && bytes==expected_bytes);
    ((volatile unsigned char*)pixels)[bytes-1]=93;
    CHECK(((volatile unsigned char*)pixels)[0]==17 && ((volatile unsigned char*)pixels)[bytes-1]==93);
    /* Explicit unit-test owner cleanup; the failed helper performs no retry. */
    CHECK(munmap(pixels,bytes)==0);
    pixels=NULL;bytes=0;
    CHECK(guiyom_sway_release_mapping(&pixels,&bytes,refuse_unmap)==0 && refused_calls==1);
    bytes=4096;
    CHECK(guiyom_sway_release_mapping(&pixels,&bytes,refuse_unmap)==-1);
    CHECK(!pixels && bytes==4096 && refused_calls==1);
    pixels=(void*)1;bytes=0;
    CHECK(guiyom_sway_release_mapping(&pixels,&bytes,refuse_unmap)==-1);
    CHECK(pixels==(void*)1 && bytes==0 && refused_calls==1);
    CHECK(guiyom_sway_release_mapping(NULL,&bytes,refuse_unmap)==-1);
    CHECK(guiyom_sway_release_mapping(&pixels,NULL,refuse_unmap)==-1);
    CHECK(guiyom_sway_release_mapping(&pixels,&bytes,NULL)==-1);
    bytes=4096;pixels=mapping(bytes);CHECK(pixels);
    CHECK(guiyom_sway_release_mapping(&pixels,&bytes,munmap)==0);
    CHECK(!pixels && bytes==0 && refused_calls==1);
    puts("PASS mapping-release retained-failure checked-success empty-invalid-shapes");
    return 0;
}
