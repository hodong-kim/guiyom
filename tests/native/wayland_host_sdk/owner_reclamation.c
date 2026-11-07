/* Static-link native regression only. No production hooks or allocator calls. */
#include <pthread.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <errno.h>
void *__real_malloc(size_t);
int __real_pthread_mutex_init(pthread_mutex_t *, const pthread_mutexattr_t *);
int __real_pthread_mutex_destroy(pthread_mutex_t *);
struct ledger {
    int active, failure_at, injected, errors;
    uint64_t allocations, initialized, destroyed, live;
    size_t first_sizes[8];
    pthread_mutex_t *slots[128];
};
static _Thread_local struct ledger current;
void *__wrap_malloc(size_t bytes) {
    if(current.active) {
        current.allocations++;
        if(current.allocations<=8)current.first_sizes[current.allocations-1]=bytes;
        if(current.failure_at>0 && current.allocations==(uint64_t)current.failure_at) {
            current.injected++; errno=ENOMEM; return NULL;
        }
    }
    return __real_malloc(bytes);
}
int __wrap_pthread_mutex_init(pthread_mutex_t *mutex,const pthread_mutexattr_t *attr) {
    int result=__real_pthread_mutex_init(mutex,attr);
    if(current.active) {
        if(result!=0)current.errors++;
        else {
            size_t empty=128;
            for(size_t i=0;i<128;i++) {
                if(current.slots[i]==mutex)current.errors++;
                if(!current.slots[i] && empty==128)empty=i;
            }
            if(empty==128)current.errors++;
            else {current.slots[empty]=mutex;current.live++;}
            current.initialized++;
        }
    }
    return result;
}
int __wrap_pthread_mutex_destroy(pthread_mutex_t *mutex) {
    int result=__real_pthread_mutex_destroy(mutex);
    if(current.active) {
        if(result!=0)current.errors++;
        else {
            size_t found=128;
            for(size_t i=0;i<128;i++)if(current.slots[i]==mutex) {
                if(found!=128)current.errors++;
                found=i;
            }
            if(found==128)current.errors++;
            else {current.slots[found]=NULL;current.live--;}
            current.destroyed++;
        }
    }
    return result;
}
int owner_probe_begin(int failure_at) {
    if(current.active || failure_at<0 || failure_at>5)return -1;
    memset(&current,0,sizeof(current));
    current.failure_at=failure_at;current.active=1;
    return 0;
}
int owner_probe_end(int label) {
    if(!current.active)return -1;
    current.active=0;
    printf("OWNER_RECLAIM CASE %d MALLOC %llu INIT %llu DESTROY %llu LIVE %llu INJECTED %d ERRORS %d SIZES",
      label,(unsigned long long)current.allocations,(unsigned long long)current.initialized,
      (unsigned long long)current.destroyed,(unsigned long long)current.live,
      current.injected,current.errors);
    for(size_t i=0;i<8;i++)printf(" %zu",current.first_sizes[i]);
    putchar('\n');fflush(stdout);
    return current.errors==0 && current.live==0 &&
           current.initialized==current.destroyed &&
           current.injected==(current.failure_at>0 ? 1:0) &&
           (current.failure_at>0 || current.initialized>0) ? 0:-1;
}
