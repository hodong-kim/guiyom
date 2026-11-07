/* Internal construction regression: fixed owner-thread ledgers, no GUI startup. */
#include <pthread.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <errno.h>
#include <limits.h>
void *__real_malloc(size_t);
void __real_free(void *);
int __real_pthread_mutex_init(pthread_mutex_t *,const pthread_mutexattr_t *);
int __real_pthread_mutex_destroy(pthread_mutex_t *);
struct probe {
 int active,fail_alloc,fail_mutex,injected,errors,resumed,armed,baseline_checked;
 int arm_alloc,arm_mutex;
 uint64_t root_allocations,root_attempts;
 uint64_t allocations,ignored_allocations,attempts,initialized,destroyed,heap_live,lock_live;
 size_t first_sizes[16];
 void *heap[512];
 size_t heap_sizes[512],baseline_sizes[512];
 void *baseline_heap[512];
 pthread_mutex_t *baseline_locks[512];
 pthread_mutex_t *locks[512];
};
static _Thread_local struct probe current;
void *__wrap_malloc(size_t size){
 int capture=0;
 if(current.active){
  current.allocations++;
  if(current.allocations<=16)current.first_sizes[current.allocations-1]=size;
  if(!current.injected && current.fail_alloc>0 && current.allocations==(uint64_t)current.fail_alloc){
   current.injected++;errno=ENOMEM;return NULL;
  }
  capture=!current.injected || current.resumed;
 }
 void *p=__real_malloc(size);
 if(current.active && p){
  if(!capture)current.ignored_allocations++;
  else{
   size_t empty=512;
   for(size_t i=0;i<512;i++){if(current.heap[i]==p)current.errors++;if(!current.heap[i] && empty==512)empty=i;}
   if(empty==512)current.errors++;else{current.heap[empty]=p;current.heap_sizes[empty]=size;current.heap_live++;}
  }
 }
 return p;
}
void __wrap_free(void *p){
 if(current.active && p){
  size_t found=512;
  for(size_t i=0;i<512;i++)if(current.heap[i]==p){if(found!=512)current.errors++;found=i;}
  if(found!=512){current.heap[found]=NULL;current.heap_sizes[found]=0;current.heap_live--;}
 }
 __real_free(p);
}
int __wrap_pthread_mutex_init(pthread_mutex_t *m,const pthread_mutexattr_t *a){
 if(current.active){
  current.attempts++;
  if(!current.injected && current.fail_mutex>0 && current.attempts==(uint64_t)current.fail_mutex){
   current.injected++;return ENOMEM;
  }
 }
 int result=__real_pthread_mutex_init(m,a);
 if(current.active){
  if(result)current.errors++;
  else{
   size_t empty=512;
   for(size_t i=0;i<512;i++){if(current.locks[i]==m)current.errors++;if(!current.locks[i] && empty==512)empty=i;}
   if(empty==512)current.errors++;else{current.locks[empty]=m;current.lock_live++;}
   current.initialized++;
  }
 }
 return result;
}
int __wrap_pthread_mutex_destroy(pthread_mutex_t *m){
 int result=__real_pthread_mutex_destroy(m);
 if(current.active){
  if(result)current.errors++;
  else{
   size_t found=512;
   for(size_t i=0;i<512;i++)if(current.locks[i]==m){if(found!=512)current.errors++;found=i;}
   if(found==512)current.errors++;else{current.locks[found]=NULL;current.lock_live--;}
   current.destroyed++;
  }
 }
 return result;
}
int control_probe_begin(int fail_alloc,int fail_mutex){
 if(current.active || fail_alloc<0 || fail_alloc>4 || fail_mutex<0 || fail_mutex>4 ||
    (fail_alloc && fail_mutex))return -1;
 memset(&current,0,sizeof(current));current.fail_alloc=fail_alloc;current.fail_mutex=fail_mutex;current.active=1;return 0;
}
int control_probe_arm(int fail_alloc,int fail_mutex){
 if(!current.active || current.armed || fail_alloc<0 || fail_alloc>8 ||
    fail_mutex<0 || fail_mutex>8 || (fail_alloc && fail_mutex) || current.allocations>INT_MAX-8 ||
    current.attempts>INT_MAX-8)return -1;
 current.armed=1;current.arm_alloc=fail_alloc;current.arm_mutex=fail_mutex;
 current.root_allocations=current.allocations;current.root_attempts=current.attempts;
 current.fail_alloc=fail_alloc?(int)current.allocations+fail_alloc:0;
 current.fail_mutex=fail_mutex?(int)current.attempts+fail_mutex:0;
 memcpy(current.baseline_heap,current.heap,sizeof(current.heap));
 memcpy(current.baseline_sizes,current.heap_sizes,sizeof(current.heap_sizes));
 memcpy(current.baseline_locks,current.locks,sizeof(current.locks));
 return 0;
}
static int same_root_baseline(void){
 if(!current.active || !current.armed)return -1;
 size_t heap_count=0,lock_count=0;
 for(size_t i=0;i<512;i++){
  if(current.baseline_heap[i]){
   size_t matches=0;heap_count++;
   for(size_t j=0;j<512;j++)if(current.heap[j]==current.baseline_heap[i] &&
     current.heap_sizes[j]==current.baseline_sizes[i])matches++;
   if(matches!=1)return -1;
  }
  if(current.baseline_locks[i]){
   size_t matches=0;lock_count++;
   for(size_t j=0;j<512;j++)if(current.locks[j]==current.baseline_locks[i])matches++;
   if(matches!=1)return -1;
  }
 }
 if(heap_count!=current.heap_live || lock_count!=current.lock_live || current.errors)return -1;
 return 0;
}
int control_probe_default(void){
 if(current.injected || current.allocations!=current.root_allocations ||
    current.attempts!=current.root_attempts)return -1;
 return same_root_baseline();
}
int control_probe_baseline(void){
 if(current.injected!=1 || same_root_baseline())return -1;
 current.baseline_checked=1;return 0;
}
int control_probe_resume(void){
 if(!current.active || !current.baseline_checked || current.resumed)return -1;
 current.resumed=1;return 0;
}
int control_probe_end(int label){
 if(!current.active)return -1;
 current.active=0;
 printf("CONTROL_ROOT ARM_ALLOC %d ARM_MUTEX %d MALLOC %llu INIT_ATTEMPTS %llu BASELINE_CHECKED %d RESUMED %d\n",current.arm_alloc,current.arm_mutex,(unsigned long long)current.root_allocations,(unsigned long long)current.root_attempts,current.baseline_checked,current.resumed);
 printf("CONTROL_STORAGE CASE %d ALLOC_FAIL %d MUTEX_FAIL %d MALLOC %llu IGNORED_AFTER_FAULT %llu INIT_ATTEMPTS %llu INIT %llu DESTROY %llu HEAP_LIVE %llu LOCK_LIVE %llu INJECTED %d ERRORS %d SIZES",
 label,current.fail_alloc,current.fail_mutex,(unsigned long long)current.allocations,
 (unsigned long long)current.ignored_allocations,(unsigned long long)current.attempts,
 (unsigned long long)current.initialized,(unsigned long long)current.destroyed,
 (unsigned long long)current.heap_live,(unsigned long long)current.lock_live,current.injected,current.errors);
 for(size_t i=0;i<16;i++){printf(" %zu",current.first_sizes[i]);}
 putchar('\n');fflush(stdout);
 return current.errors==0 && current.heap_live==0 && current.lock_live==0 &&
 current.initialized==current.destroyed &&
 (current.fail_alloc || current.fail_mutex || (current.initialized>0 && current.allocations>0)) &&
 current.armed && current.injected==((current.arm_alloc||current.arm_mutex)?1:0) &&
 (!(current.arm_alloc||current.arm_mutex) || (current.baseline_checked && current.resumed)) ? 0:-1;
}
