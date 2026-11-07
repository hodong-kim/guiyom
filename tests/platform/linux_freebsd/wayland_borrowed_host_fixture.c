/* Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
 * STRICTLY CONFIDENTIAL & PROPRIETARY
 * Synthetic wire peer and host only. All Guiyom owner logic remains production. */
#ifndef __FreeBSD__
#define _DEFAULT_SOURCE 1
#define _POSIX_C_SOURCE 200809L
#endif
#include <wayland-client.h>
#include <wayland-server.h>
#include "xdg-shell-server-protocol.h"
#include "viewporter-server-protocol.h"
#include "fractional-scale-v1-server-protocol.h"
#include "xdg-decoration-unstable-v1-server-protocol.h"
#include "input-method-unstable-v2-client-protocol.h"
#include "input-method-unstable-v2-server-protocol.h"
#include <pthread.h>
#include <errno.h>
#include <fcntl.h>
#include <sys/resource.h>
#include <sys/mman.h>
#include <stdio.h>
#include <poll.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <time.h>
#include <sys/socket.h>
#ifdef __FreeBSD__
#include <sys/param.h>
#include <sys/sysctl.h>
#include <sys/user.h>
#endif

struct host_stats { int pointer_created, pointer_live, pointer_released;
                    int surface_created, keyboard_created;
                    int surface_live, pool_live, buffer_live, callback_created; };
struct fixture;
struct role_client {
    struct fixture *fixture;
    struct zwp_input_popup_surface_v2 *proxy;
    unsigned issued, rectangles;
    uint32_t surface_id, role_id;
    uint64_t epoch, request;
};
struct role_server {
    struct fixture *fixture;
    struct wl_resource *proxy, *surface;
};
struct role_state {
    uint64_t epoch, request, done_count;
    uint32_t active, pending_active, pending_transitions, failed;
    uint32_t role_callbacks, host_surface_callbacks, host_pointer_callbacks, client_roles;
};
/* Bounded exact wire ledger, distinct from local proxy destruction observers.
 * Kind: surface=1, viewport=2, fractional=3, xdg=4, top=5, decoration=6. */
struct surface_entry {
    uint32_t id, kind, created, destroy_requests, gone, commits,
             destroy_order, gone_after_disconnect;
};
struct surface_observation {
    uint32_t signature, payload_bytes;
    uint32_t alive, failed, count, sequence;
    struct surface_entry entries[32];
};
/* Explicit consumption of already verified dead evidence, never native cleanup.
 * Client-qualified epoch/request cross the wire; only server resource identity
 * and ordering are independently verified on the server thread. */
struct aged_request {
    uint64_t cycle, epoch, request;
    uint32_t signature, payload_bytes, host_id, role_id, surface_id, instance;
};
struct aged_observation {
    struct aged_request echoed;
    uint64_t cycles, objects, last_request, last_instance, sequence;
    uint32_t signature, payload_bytes, failed, consumed;
};
_Static_assert(sizeof(struct aged_request)==48,"aged request ABI");
_Static_assert(sizeof(struct aged_observation)==104,"aged observation ABI");
struct surface_record {
    struct wl_listener destroyed;
    struct wl_resource *resource;
    struct fixture *fixture;
    unsigned index;
};
struct held_slot {
    struct wl_resource *buffer;
    struct wl_listener destroyed;
    struct fixture *fixture;
};
struct owned_surface {
    struct fixture *fixture;
    struct wl_resource *surface, *xdg, *toplevel, *pending_buffer;
    struct wl_resource *viewport, *fractional, *decoration;
    struct wl_listener buffer_destroyed;
    uint32_t configure_serial;
    uint32_t surface_id, surface_instance, content_commits, content_detaches, content_releases;
    uint32_t content_width, content_height, content_stride, content_format;
    uint32_t content_pixel, content_pixels_checked, menu_latest_buffer;
    int acknowledged, pending_attached, im_role_assigned;
    struct held_slot held[4];
};
struct foreign_close_observation {
    uint32_t signature,version,payload_bytes,failed,proxy_destroyed,display_disconnected,server_joined,guard_mapped;
};
_Static_assert(sizeof(struct foreign_close_observation)==32,"foreign close ABI");
#define OUTPUT_REQUEST_SIGNATURE 0x4f555451U
#define OUTPUT_OBSERVATION_SIGNATURE 0x4f555452U
#define OUTPUT_VERSION 1U
#define OUTPUT_PAUSE_OPERATION 1U
#define OUTPUT_VERIFY_OPERATION 2U
#define OUTPUT_PAUSED 1U
#define OUTPUT_FILL_BLOCKED 2U
#define OUTPUT_RESUMED 3U
#define OUTPUT_SUBMITTED 4U
#define OUTPUT_VERIFIED 5U
struct output_request {
    uint32_t signature,version,payload_bytes,operation,generation;
    uint32_t filler_id,filler_instance,target_id,target_instance;
};
struct output_observation {
    uint32_t signature,version,payload_bytes,failed;
    uint32_t phase,generation,filler_id,filler_instance,target_id,target_instance;
    uint32_t commits,held,target_surface_live,target_role_live;
    uint32_t damages_before,damages_observed;
    uint32_t emitted,initial_flushes,initial_eagain;
    uint32_t retry_polls,writable_observations,retry_flushes,retry_eagain;
    uint32_t flush_completed,output_interest,last_errno,last_revents;
    uint32_t pause_count,resume_count,final_observation_count;
};
_Static_assert(sizeof(struct output_request)==36,"output request ABI");
_Static_assert(sizeof(struct output_observation)==120,"output observation ABI");

/* One synchronization owner, exactly two mutually exclusive pause modes. */
enum {GATE_MODE_UNUSED,GATE_MODE_NULL_DETACH,GATE_MODE_OUTPUT};
/* Original null-detach wire observation remains unchanged. */
struct burst_observation {
    uint32_t signature,version,payload_bytes,failed,state,surface_id,surface_instance,generation;
    uint32_t entered_count,release_count,flush_count,marker_count,dispatch_count;
    uint32_t commits,detaches,buffer_releases,held,role_live,surface_live,pending_attached,pending_buffer_null;
};
_Static_assert(sizeof(struct burst_observation)==84,"burst observation ABI");
struct burst_arm_request {uint32_t signature,payload_bytes,surface_id,surface_instance;};
_Static_assert(sizeof(struct burst_arm_request)==16,"burst arm ABI");
enum {BURST_UNUSED,BURST_ARMED,BURST_ENTERED,BURST_RELEASE_REQUESTED,BURST_APPLIED,BURST_CANCELLED};
struct burst_gate {
    pthread_mutex_t mutex;
    pthread_cond_t condition;
    int initialized,block_ordinary,mode;
    struct output_observation output;
    uint32_t output_damages;
    struct timespec deadline;
    struct burst_observation observation;
};

struct fixture {
    struct burst_gate burst;
    struct wl_display *server, *display;
    struct wl_client *client;
    struct wl_listener client_destroyed, resource_created;
    struct wl_event_source *source;
    struct wl_protocol_logger *protocol_logger;
    uint64_t wire_requests, last_callback_id;
    struct wl_global *seat_global, *compositor_global;
    struct wl_resource *seat_resource, *surface_resource, *pointers[16];
    struct wl_registry *registry;
    struct wl_compositor *compositor;
    struct wl_shm *shm;
    struct wl_seat *seat;
    struct wl_surface *surface;
    struct wl_pointer *pointer;
    pthread_t thread;
    int control[2], thread_started;
    uint32_t version, offered_capabilities, capabilities, serial;
    struct host_stats stats; /* Server thread only; copied through control fd. */
    int host_events, pointer_ever, failed;
    int owned_mode, slot_mode, role_mode;
    int content_mode, shm_argb8888_observed;
    uint32_t next_surface_instance;
    uint32_t content_expected_width, content_expected_height, content_expected_pixel;
    int menu_raster, menu_pressed;
    uint32_t menu_focus_instance;
    struct wl_global *im_global;
    struct wl_resource *im_resource;
    struct zwp_input_method_manager_v2 *im_manager;
    struct zwp_input_method_v2 *im;
    struct wl_event_queue *role_queue;
    /* Client-thread proxy/guard owner; server identity only crosses F replies. */
    struct wl_surface *foreign_surface;
    void *foreign_guard;
    size_t foreign_guard_bytes;
    struct foreign_close_observation *foreign_close;
    uint32_t foreign_server_id,foreign_server_instance,foreign_batches;
    struct role_client role_clients[8];
    struct role_server role_servers[8];
    struct role_state role_state;
    uint64_t next_request, last_role_create, last_role_destroy;
    int role_order_failed;
    struct surface_observation surface_ledger;
    struct surface_record surface_records[32];
    /* Disjoint owner fields: server control thread versus client host thread. */
    uint64_t aged_server_cycles, aged_server_objects, aged_server_request;
    uint32_t aged_server_instance;
    uint64_t aged_client_cycles, aged_client_objects;
    int slot_commits, slot_detaches, slot_releases, slot_held;
    struct owned_surface owned_surfaces[8];
    void (*hook)(void *, int);
    void *hook_data;
};

static int transfer(int fd, void *buffer, size_t size, int writing) {
    char *p = buffer;
    while (size) {
        struct pollfd f = {fd, writing ? POLLOUT : POLLIN, 0};
        ssize_t n;
        if (poll(&f, 1, 5000) != 1 || !(f.revents & f.events)) return -1;
        n = writing ? send(fd, p, size, MSG_NOSIGNAL) : read(fd, p, size);
        if (n <= 0) return -1;
        p += n; size -= (size_t)n;
    }
    return 0;
}
static void burst_die(const char *why){
    fprintf(stderr,"FAIL burst fixture %s\n",why);fflush(stderr);_Exit(87);
}
static void burst_lock(struct fixture *f){if(pthread_mutex_lock(&f->burst.mutex))burst_die("mutex lock");}
static void burst_unlock(struct fixture *f){if(pthread_mutex_unlock(&f->burst.mutex))burst_die("mutex unlock");}
static void burst_signal(struct fixture *f){if(pthread_cond_broadcast(&f->burst.condition))burst_die("condition signal");}
static void burst_wait(struct fixture *f){
    int status=pthread_cond_timedwait(&f->burst.condition,&f->burst.mutex,&f->burst.deadline);
    if(status)burst_die(status==ETIMEDOUT?"absolute gate deadline":"condition wait");
}
static void burst_init(struct fixture *f){
    pthread_condattr_t attr;
    if(pthread_mutex_init(&f->burst.mutex,NULL))burst_die("mutex initialization");
    if(pthread_condattr_init(&attr))burst_die("condition attribute initialization");
    if(pthread_condattr_setclock(&attr,CLOCK_MONOTONIC))burst_die("monotonic condition clock");
    if(pthread_cond_init(&f->burst.condition,&attr))burst_die("condition initialization");
    if(pthread_condattr_destroy(&attr))burst_die("condition attribute destruction");
    f->burst.initialized=1;
    f->burst.observation=(struct burst_observation){.signature=0x42525354U,.version=1,.payload_bytes=84};
}
static int burst_ordinary_allowed(struct fixture *f){
    if(!f || !f->burst.initialized)return 0;
    burst_lock(f);
    int allowed;
    if(f->burst.mode==GATE_MODE_OUTPUT)
        allowed=f->burst.output.phase==OUTPUT_SUBMITTED || f->burst.output.phase==OUTPUT_VERIFIED;
    else allowed=!f->burst.block_ordinary || f->burst.observation.state==BURST_APPLIED ||
        f->burst.observation.state==BURST_CANCELLED;
    burst_unlock(f);return allowed;
}
static int burst_exact(struct fixture *f,uint32_t id,uint32_t instance,uint32_t generation){
    struct burst_observation *o=&f->burst.observation;
    return f->burst.mode==GATE_MODE_NULL_DETACH && id && instance && generation==1 && o->surface_id==id && o->surface_instance==instance && o->generation==generation;
}
static void burst_capture(struct fixture *f,struct owned_surface *owner){
    struct burst_observation *o=&f->burst.observation;
    o->commits=owner->content_commits;o->detaches=owner->content_detaches;o->buffer_releases=owner->content_releases;
    o->held=0;o->role_live=0;o->surface_live=owner->surface!=NULL;
    o->pending_attached=owner->pending_attached!=0;o->pending_buffer_null=owner->pending_buffer==NULL;
    for(unsigned i=0;i<4;i++)o->held+=owner->held[i].buffer!=NULL;
    for(unsigned i=0;i<8;i++)o->role_live+=f->role_servers[i].proxy && owner->surface &&
        f->role_servers[i].surface==owner->surface;
}
static int burst_park_null_commit(struct fixture *f,struct owned_surface *owner){
    int parked=0;burst_lock(f);struct burst_observation *o=&f->burst.observation;
    if(o->state==BURST_ARMED && burst_exact(f,owner->surface_id,owner->surface_instance,1)){
        if(!owner->pending_attached || owner->pending_buffer)burst_die("wrong null commit boundary");
        burst_capture(f,owner);
        if(!o->surface_live || !o->role_live || !o->held || !o->commits || o->detaches)burst_die("null commit provenance");
        o->state=BURST_ENTERED;o->entered_count=1;burst_signal(f);
        while(o->state==BURST_ENTERED)burst_wait(f);
        if(o->state!=BURST_RELEASE_REQUESTED || o->release_count!=1)burst_die("release ownership");
        parked=1;
    }
    burst_unlock(f);return parked;
}
static void burst_applied(struct fixture *f,struct owned_surface *owner){
    burst_lock(f);struct burst_observation *o=&f->burst.observation;
    if(o->state!=BURST_RELEASE_REQUESTED || !burst_exact(f,owner->surface_id,owner->surface_instance,1))
        burst_die("applied ownership");
    burst_capture(f,owner);o->state=BURST_APPLIED;burst_signal(f);burst_unlock(f);
    /* Not a callback-return witness. A later same-thread RPC is mandatory. */
}
static void burst_arm_server(struct fixture *f,int fd){
    struct burst_arm_request q;struct burst_observation out;
    if(transfer(fd,&q,sizeof(q),0)){wl_display_terminate(f->server);return;}
    struct owned_surface *owner=NULL;
    for(unsigned i=0;i<8;i++)if(f->owned_surfaces[i].surface_id==q.surface_id &&
        f->owned_surfaces[i].surface_instance==q.surface_instance)owner=&f->owned_surfaces[i];
    burst_lock(f);struct burst_observation *o=&f->burst.observation;
    int valid=q.signature==0x42524151U && q.payload_bytes==sizeof(q) && q.surface_id && q.surface_instance &&
        f->burst.mode==GATE_MODE_UNUSED && o->state==BURST_UNUSED && f->content_mode && owner && owner->surface && owner->im_role_assigned &&
        !owner->pending_attached && !owner->pending_buffer && !owner->content_detaches && owner->content_commits;
    if(valid){
        burst_capture(f,owner);valid=o->role_live && o->held;
    }
    if(!valid){out=*o;out.failed=1;f->failed=1;}
    else {
        if(clock_gettime(CLOCK_MONOTONIC,&f->burst.deadline))burst_die("gate deadline clock");
        f->burst.deadline.tv_sec+=10;
        f->burst.mode=GATE_MODE_NULL_DETACH;
        o->surface_id=q.surface_id;o->surface_instance=q.surface_instance;o->generation=1;o->state=BURST_ARMED;
        out=*o;
    }
    burst_unlock(f);
    if(transfer(fd,&out,sizeof(out),1))wl_display_terminate(f->server);
}

/* Fixed second gate mode: stop peer consumption, never a second host reader. */
static void output_die(const char *why) {
    fprintf(stderr,"FAIL output fixture %s\n",why);
    fflush(stderr);
    _Exit(87);
}
static int output_remaining_ms(struct fixture *f) {
    struct timespec now;
    if(clock_gettime(CLOCK_MONOTONIC,&now))output_die("deadline clock");
    int64_t ns=((int64_t)f->burst.deadline.tv_sec-(int64_t)now.tv_sec)*1000000000LL+
        (int64_t)f->burst.deadline.tv_nsec-(int64_t)now.tv_nsec;
    if(ns<=0)output_die("absolute deadline");
    if(ns>10000000000LL)output_die("deadline range");
    return (int)((ns+999999LL)/1000000LL);
}
static int output_request_valid(const struct output_request *q) {
    return q && q->signature==OUTPUT_REQUEST_SIGNATURE && q->version==OUTPUT_VERSION &&
        q->payload_bytes==sizeof(*q) && q->filler_id && q->filler_instance &&
        q->target_id && q->target_instance && q->filler_id!=q->target_id &&
        q->filler_instance!=q->target_instance;
}
static int output_identity(const struct output_request *q,const struct output_observation *o) {
    return q->generation==o->generation && q->filler_id==o->filler_id &&
        q->filler_instance==o->filler_instance && q->target_id==o->target_id &&
        q->target_instance==o->target_instance;
}
static void output_capture(struct fixture *f,struct owned_surface *owner) {
    struct output_observation *o=&f->burst.output;
    o->commits=owner->content_commits;
    o->held=0;
    o->target_surface_live=owner->surface!=NULL;
    o->target_role_live=0;
    for(unsigned i=0;i<4;i++)o->held+=owner->held[i].buffer!=NULL;
    for(unsigned i=0;i<8;i++)
        if(owner->surface && f->role_servers[i].proxy &&
           f->role_servers[i].surface==owner->surface)o->target_role_live++;
    o->damages_observed=f->burst.output_damages;
}
static void output_control(struct fixture *f,int fd) {
    struct output_request q;
    struct output_observation out={.signature=OUTPUT_OBSERVATION_SIGNATURE,
        .version=OUTPUT_VERSION,.payload_bytes=sizeof(out),.failed=1};
    if(transfer(fd,&q,sizeof(q),0))output_die("control request transfer");
    struct owned_surface *filler=NULL,*target=NULL;
    for(unsigned i=0;i<8;i++) {
        struct owned_surface *s=&f->owned_surfaces[i];
        if(s->surface_id==q.filler_id && s->surface_instance==q.filler_instance)filler=s;
        if(s->surface_id==q.target_id && s->surface_instance==q.target_instance)target=s;
    }
    burst_lock(f);
    struct output_observation *o=&f->burst.output;
    int valid=output_request_valid(&q) && filler && filler->surface &&
        filler->surface==f->surface_resource && !filler->im_role_assigned &&
        !filler->xdg && !filler->content_commits && target && target->surface &&
        target->im_role_assigned && f->content_mode && f->menu_raster &&
        !target->pending_attached && !target->pending_buffer &&
        !target->content_detaches && target->content_commits;
    if(q.operation==OUTPUT_PAUSE_OPERATION) {
        valid=valid && !q.generation && f->burst.mode==GATE_MODE_UNUSED &&
            f->burst.observation.state==BURST_UNUSED;
        if(valid) {
            *o=(struct output_observation){.signature=OUTPUT_OBSERVATION_SIGNATURE,
                .version=OUTPUT_VERSION,.payload_bytes=sizeof(*o),.phase=OUTPUT_PAUSED,
                .generation=1,.filler_id=q.filler_id,.filler_instance=q.filler_instance,
                .target_id=q.target_id,.target_instance=q.target_instance};
            output_capture(f,target);
            valid=o->target_role_live==1 && o->held==0;
        }
        if(!valid) {
            f->failed=1;
            burst_unlock(f);
            if(transfer(fd,&out,sizeof(out),1))output_die("refused pause transfer");
            return;
        }
        if(clock_gettime(CLOCK_MONOTONIC,&f->burst.deadline))output_die("pause clock");
        f->burst.deadline.tv_sec+=10;
        f->burst.mode=GATE_MODE_OUTPUT;
        f->burst.observation.state=BURST_ENTERED;
        f->burst.block_ordinary=1;
        o->damages_before=f->burst.output_damages;
        o->pause_count=1;
        out=*o;
        /* Acknowledged inside this same handler, before ANY later socket read. */
        if(transfer(fd,&out,sizeof(out),1))output_die("pause acknowledgment");
        while(f->burst.observation.state==BURST_ENTERED)burst_wait(f);
        if(f->burst.observation.state!=BURST_RELEASE_REQUESTED || o->resume_count!=1)
            output_die("resume ownership");
        f->burst.observation.state=BURST_APPLIED;
        o->phase=OUTPUT_RESUMED;
        burst_signal(f);
        burst_unlock(f);
        return; /* RESUMED alone is not a callback-return receipt. */
    }
    if(q.operation!=OUTPUT_VERIFY_OPERATION || !valid ||
       f->burst.mode!=GATE_MODE_OUTPUT || !output_identity(&q,o) ||
       o->phase!=OUTPUT_SUBMITTED || f->burst.observation.state!=BURST_APPLIED ||
       !o->flush_completed || o->output_interest || o->final_observation_count)
        output_die("final observation ownership");
    output_capture(f,target);
    if(o->damages_observed<o->damages_before ||
       o->damages_observed-o->damages_before!=o->emitted || o->target_role_live!=1)
        output_die("final damage conservation");
    o->phase=OUTPUT_VERIFIED;
    o->final_observation_count=1;
    out=*o;
    burst_unlock(f);
    if(transfer(fd,&out,sizeof(out),1))output_die("final observation transfer");
}

static void resource_destroy(struct wl_client *c, struct wl_resource *r) {
    (void)c; wl_resource_destroy(r);
}
static void pointer_gone(struct wl_resource *r) {
    struct fixture *f = wl_resource_get_user_data(r);
    for (int i=0;i<16;i++) if (f->pointers[i]==r) {
        f->pointers[i]=NULL; f->stats.pointer_live--; return;
    }
}
static void pointer_release(struct wl_client *c, struct wl_resource *r) {
    struct fixture *f = wl_resource_get_user_data(r);
    f->stats.pointer_released++; resource_destroy(c,r);
}
static void pointer_cursor(struct wl_client *c, struct wl_resource *r,
                           uint32_t serial, struct wl_resource *surface,
                           int32_t x, int32_t y) {
    (void)c;(void)r;(void)serial;(void)surface;(void)x;(void)y;
    wl_client_post_implementation_error(c,"unexpected cursor acquisition");
}
static const struct wl_pointer_interface pointer_impl = {
    .set_cursor=pointer_cursor, .release=pointer_release
};
static void seat_pointer(struct wl_client *c, struct wl_resource *r, uint32_t id) {
    struct fixture *f=wl_resource_get_user_data(r);
    if(!f->pointer_ever){
        wl_resource_post_error(r,WL_SEAT_ERROR_MISSING_CAPABILITY,"no pointer capability");
        return;
    }
    for(int i=0;i<16;i++) if(!f->pointers[i]) {
        struct wl_resource *p=wl_resource_create(c,&wl_pointer_interface,
                                                wl_resource_get_version(r),id);
        if(!p){wl_client_post_no_memory(c);return;}
        f->pointers[i]=p;f->stats.pointer_created++;f->stats.pointer_live++;
        wl_resource_set_implementation(p,&pointer_impl,f,pointer_gone);return;
    }
    wl_client_post_implementation_error(c,"fixture pointer capacity");
}
static void seat_keyboard(struct wl_client *c, struct wl_resource *r,uint32_t id) {
    struct fixture *f=wl_resource_get_user_data(r);(void)id;
    f->stats.keyboard_created++;
    wl_client_post_implementation_error(c,"unexpected keyboard acquisition");
}
static void seat_touch(struct wl_client *c,struct wl_resource *r,uint32_t id){
    (void)r;(void)id;wl_client_post_implementation_error(c,"unexpected touch");
}
static const struct wl_seat_interface seat_impl = {
    .get_pointer=seat_pointer,.get_keyboard=seat_keyboard,.get_touch=seat_touch,
    .release=resource_destroy
};
static void seat_gone(struct wl_resource*r){
    struct fixture*f=wl_resource_get_user_data(r);
    if(f->seat_resource==r)f->seat_resource=NULL;
}
static struct owned_surface *owned_surface_for(struct fixture *f,
                                               struct wl_resource *surface) {
    for (unsigned i=0;i<8;i++)
        if(f->owned_surfaces[i].surface==surface)return &f->owned_surfaces[i];
    return NULL;
}
static void pending_buffer_gone(struct wl_listener *listener,void *data){
    struct owned_surface *owner=wl_container_of(listener,owner,buffer_destroyed);
    if(owner->pending_buffer==data){
        owner->pending_buffer=NULL;
        wl_list_remove(&owner->buffer_destroyed.link);
        wl_list_init(&owner->buffer_destroyed.link);
    }
}
static void clear_pending_buffer(struct owned_surface *owner){
    if(owner->pending_buffer){
        wl_list_remove(&owner->buffer_destroyed.link);
        wl_list_init(&owner->buffer_destroyed.link);
        owner->pending_buffer=NULL;
    }
}
static void clear_held_slot(struct held_slot *slot) {
    if (!slot->buffer) return;
    wl_list_remove(&slot->destroyed.link);
    wl_list_init(&slot->destroyed.link);
    slot->buffer=NULL;
    --slot->fixture->slot_held;
}
static void held_slot_gone(struct wl_listener *listener,void *data) {
    struct held_slot *slot=wl_container_of(listener,slot,destroyed);
    if(slot->buffer==data){
        if(slot->fixture->content_mode && slot->fixture->client)
            slot->fixture->failed=1; /* live premature destroy is not release */
        clear_held_slot(slot);
    }
}
static void surface_gone(struct wl_resource*r){
    struct fixture*f=wl_resource_get_user_data(r);
    if(f->surface_resource==r)f->surface_resource=NULL;
    {
        struct owned_surface *owner=owned_surface_for(f,r);
        if(owner){
            if(f->client && (owner->xdg || owner->toplevel || owner->viewport ||
                             owner->fractional || owner->decoration))f->surface_ledger.failed=1;
            clear_pending_buffer(owner);
            /* Content tests intentionally retain server buffer use after the
             * surface is gone; role/common destruction is NOT buffer release. */
            if(!f->content_mode || !f->client)
                for(unsigned i=0;i<4;i++)clear_held_slot(&owner->held[i]);
            if(f->menu_raster && f->menu_focus_instance==owner->surface_instance){
                f->menu_focus_instance=0;f->menu_pressed=0;
            }
            owner->surface=NULL;
        }
    }
}
static void client_gone(struct wl_listener*listener,void*data){
    struct fixture*f=wl_container_of(listener,f,client_destroyed);
    if(f->client==data)f->client=NULL;
}
static void bind_seat(struct wl_client *c,void *data,uint32_t v,uint32_t id){
    struct fixture *f=data;
    f->seat_resource=wl_resource_create(c,&wl_seat_interface,(int)v,id);
    if(!f->seat_resource){wl_client_post_no_memory(c);return;}
    wl_resource_set_implementation(f->seat_resource,&seat_impl,f,seat_gone);
    wl_seat_send_capabilities(f->seat_resource,f->offered_capabilities);
    if(v>=2)wl_seat_send_name(f->seat_resource,"synthetic-host-seat");
}
static void surface_attach(struct wl_client*c,struct wl_resource*r,
                           struct wl_resource*b,int32_t x,int32_t y){
    struct fixture *f=wl_resource_get_user_data(r);
    struct owned_surface *owner=owned_surface_for(f,r);
    (void)x;(void)y;
    if((!f->owned_mode && !f->slot_mode) || !owner){
        wl_client_post_implementation_error(c,"unexpected surface attach");return;
    }
    clear_pending_buffer(owner);
    owner->pending_attached=1;
    if(b){
        owner->pending_buffer=b;
        owner->buffer_destroyed.notify=pending_buffer_gone;
        wl_resource_add_destroy_listener(b,&owner->buffer_destroyed);
    }
}
static void surface_damage(struct wl_client*c,struct wl_resource*r,
                           int32_t x,int32_t y,int32_t w,int32_t h){
    struct fixture *f=wl_resource_get_user_data(r);
    if(f->burst.mode==GATE_MODE_OUTPUT && r==f->surface_resource) {
        struct owned_surface *owner=owned_surface_for(f,r);
        if(!owner || owner->surface_id!=f->burst.output.filler_id ||
           owner->surface_instance!=f->burst.output.filler_instance ||
           x || y || w!=1 || h!=1 || f->burst.output_damages>=65536U)
            output_die("filler damage identity/count");
        f->burst.output_damages++;
    }
    (void)c;
}
static void surface_frame(struct wl_client*c,struct wl_resource*r,uint32_t id){
    (void)r;(void)id;wl_client_post_implementation_error(c,"unexpected frame");
}
static void surface_region(struct wl_client*c,struct wl_resource*r,
                           struct wl_resource*region){(void)c;(void)r;(void)region;}
static void surface_commit(struct wl_client*c,struct wl_resource*r){
    int burst_parked=0;
    struct fixture *f=wl_resource_get_user_data(r);
    struct owned_surface *owner=owned_surface_for(f,r);
    if((!f->owned_mode && !f->slot_mode) || !owner){
        wl_client_post_implementation_error(c,"unexpected content commit");return;
    }
    if(owner->xdg && owner->toplevel && !owner->configure_serial){
        struct wl_array states;
        wl_array_init(&states);
        xdg_toplevel_send_configure(owner->toplevel,64,64,&states);
        owner->configure_serial=++f->serial;
        xdg_surface_send_configure(owner->xdg,owner->configure_serial);
        wl_array_release(&states);
    }
    if(owner->pending_buffer){
        if(owner->xdg && !owner->acknowledged){
            wl_client_post_implementation_error(c,"content before configure ack");return;
        }
        if(f->content_mode){
            struct wl_shm_buffer *buffer=wl_shm_buffer_get(owner->pending_buffer);
            if(!owner->im_role_assigned || owner->xdg || owner->toplevel ||
               owner->viewport || owner->fractional || owner->decoration || !buffer){
                wl_client_post_implementation_error(c,"content lacks exact IM/SHM owner");return;
            }
            int width=wl_shm_buffer_get_width(buffer),height=wl_shm_buffer_get_height(buffer);
            int stride=wl_shm_buffer_get_stride(buffer);
            uint32_t format=wl_shm_buffer_get_format(buffer);
            if(width<=0 || height<=0 || width>256 || height>256 || stride!=width*4 ||
               (uint32_t)width!=f->content_expected_width ||
               (uint32_t)height!=f->content_expected_height || format!=WL_SHM_FORMAT_ARGB8888){
                wl_client_post_implementation_error(c,"content geometry/format mismatch");return;
            }
            wl_shm_buffer_begin_access(buffer);
            const uint32_t *pixels=wl_shm_buffer_get_data(buffer);
            int equal=pixels!=NULL;
            if(pixels)for(int y=0;y<height;y++)for(int x=0;x<width;x++)
                if(f->menu_raster ? (pixels[y*width+x]>>24)!=255 :
                   pixels[y*width+x]!=f->content_expected_pixel)equal=0;
            owner->content_pixel=pixels?pixels[0]:0;
            wl_shm_buffer_end_access(buffer);
            if(!equal){wl_client_post_implementation_error(c,"content pixel mismatch");return;}
            owner->content_width=(uint32_t)width;owner->content_height=(uint32_t)height;
            owner->content_stride=(uint32_t)stride;owner->content_format=format;
            owner->content_pixels_checked=(uint32_t)(width*height);
            owner->content_commits++;
            if(f->menu_raster)owner->menu_latest_buffer=wl_resource_get_id(owner->pending_buffer);
        }
        if(f->slot_mode){
            struct held_slot *free_slot=NULL;
            for(unsigned i=0;i<4;i++){
                if(owner->held[i].buffer==owner->pending_buffer){
                    wl_client_post_implementation_error(c,"busy buffer recommitted");return;
                }
                if(!owner->held[i].buffer && !free_slot)free_slot=&owner->held[i];
            }
            if(!free_slot){
                wl_client_post_implementation_error(c,"held buffer capacity");return;
            }
            free_slot->fixture=f;
            free_slot->buffer=owner->pending_buffer;
            free_slot->destroyed.notify=held_slot_gone;
            wl_resource_add_destroy_listener(free_slot->buffer,&free_slot->destroyed);
            f->slot_held++;f->slot_commits++;
        }else wl_buffer_send_release(owner->pending_buffer);
        clear_pending_buffer(owner);
    }else if(f->slot_mode && owner->pending_attached){
        burst_parked=burst_park_null_commit(f,owner);
        f->slot_detaches++;
        if(f->content_mode)owner->content_detaches++;
    }
    owner->pending_attached=0;
    if(burst_parked)burst_applied(f,owner);
}
static void surface_int(struct wl_client*c,struct wl_resource*r,int32_t value){
    (void)c;(void)r;(void)value;
}
static void surface_destroy_request(struct wl_client*c,struct wl_resource*r){
    struct fixture*f=wl_resource_get_user_data(r);
    if(f->role_mode)for(unsigned i=0;i<8;i++)
        if(f->role_servers[i].proxy && f->role_servers[i].surface==r){
            f->surface_ledger.failed=1;
            wl_client_post_implementation_error(c,"surface destroyed before role request");return;
        }
    resource_destroy(c,r);
}
static const struct wl_surface_interface surface_impl = {
    .destroy=surface_destroy_request,.attach=surface_attach,.damage=surface_damage,
    .frame=surface_frame,.set_opaque_region=surface_region,
    .set_input_region=surface_region,.commit=surface_commit,
    .set_buffer_transform=surface_int,.set_buffer_scale=surface_int,
    .damage_buffer=surface_damage
};
static void compositor_surface(struct wl_client*c,struct wl_resource*r,uint32_t id){
    struct fixture*f=wl_resource_get_user_data(r);
    if(f->next_surface_instance==UINT32_MAX){
        wl_client_post_implementation_error(c,"fixture instance exhausted");return;
    }
    struct wl_resource *surface=wl_resource_create(c,&wl_surface_interface,
        wl_resource_get_version(r),id);
    if(!surface){wl_client_post_no_memory(c);return;}
    {
        struct owned_surface *owner=NULL;
        for(unsigned i=0;i<8;i++){
            struct owned_surface *candidate=&f->owned_surfaces[i];
            int held=0;
            for(unsigned j=0;j<4;j++)held|=candidate->held[j].buffer!=NULL;
            if(!candidate->surface && !candidate->xdg && !candidate->toplevel && !held){
                owner=candidate;break;
            }
        }
        if(!owner){
            wl_resource_destroy(surface);
            wl_client_post_implementation_error(c,"owned fixture surface capacity");return;
        }
        memset(owner,0,sizeof(*owner));owner->fixture=f;owner->surface=surface;
        owner->surface_id=id;owner->surface_instance=++f->next_surface_instance;
        wl_list_init(&owner->buffer_destroyed.link);
        for(unsigned i=0;i<4;i++)wl_list_init(&owner->held[i].destroyed.link);
    }
    if(!f->surface_resource)f->surface_resource=surface;
    f->stats.surface_created++;
    wl_resource_set_implementation(surface,&surface_impl,f,surface_gone);
}
static void region_rectangle(struct wl_client*c,struct wl_resource*r,
                             int32_t x,int32_t y,int32_t w,int32_t h){
    (void)c;(void)r;(void)x;(void)y;(void)w;(void)h;
}
static const struct wl_region_interface region_impl={
    .destroy=resource_destroy,.add=region_rectangle,.subtract=region_rectangle
};
static void compositor_region(struct wl_client*c,struct wl_resource*r,uint32_t id){
    struct fixture *f=wl_resource_get_user_data(r);
    struct wl_resource *region;
    if(!f->owned_mode){wl_client_post_implementation_error(c,"unexpected region");return;}
    region=wl_resource_create(c,&wl_region_interface,1,id);
    if(!region){wl_client_post_no_memory(c);return;}
    wl_resource_set_implementation(region,&region_impl,f,NULL);
}
static const struct wl_compositor_interface compositor_impl={
    .create_surface=compositor_surface,.create_region=compositor_region
};
static void bind_compositor(struct wl_client*c,void*data,uint32_t v,uint32_t id){
    struct wl_resource*r=wl_resource_create(c,&wl_compositor_interface,(int)v,id);
    if(!r){wl_client_post_no_memory(c);return;}
    wl_resource_set_implementation(r,&compositor_impl,data,NULL);
}
/* Minimal owned-startup shell handshake; no compositor rendering model. */
static void toplevel_gone(struct wl_resource *r){
    struct owned_surface *o=wl_resource_get_user_data(r);
    if(o->fixture->client && o->decoration)o->fixture->surface_ledger.failed=1;
    if(o->toplevel==r)o->toplevel=NULL;
}
static void xdg_gone(struct wl_resource *r){
    struct owned_surface *o=wl_resource_get_user_data(r);
    if(o->fixture->client && o->toplevel)o->fixture->surface_ledger.failed=1;
    if(o->xdg==r)o->xdg=NULL;
}
static void top_object(struct wl_client*c,struct wl_resource*r,struct wl_resource*p){
    (void)c;(void)r;(void)p;
}
static void top_string(struct wl_client*c,struct wl_resource*r,const char*v){
    (void)c;(void)r;(void)v;
}
static void top_size(struct wl_client*c,struct wl_resource*r,int32_t w,int32_t h){
    (void)c;(void)r;(void)w;(void)h;
}
static void top_void(struct wl_client*c,struct wl_resource*r){(void)c;(void)r;}
static void top_move(struct wl_client*c,struct wl_resource*r,struct wl_resource*s,uint32_t n){
    (void)c;(void)r;(void)s;(void)n;
}
static void top_resize(struct wl_client*c,struct wl_resource*r,struct wl_resource*s,
                       uint32_t n,uint32_t e){(void)c;(void)r;(void)s;(void)n;(void)e;}
static void top_menu(struct wl_client*c,struct wl_resource*r,struct wl_resource*s,
                     uint32_t n,int32_t x,int32_t y){
    (void)c;(void)r;(void)s;(void)n;(void)x;(void)y;
}
static const struct xdg_toplevel_interface toplevel_impl={
    .destroy=resource_destroy,.set_parent=top_object,.set_title=top_string,
    .set_app_id=top_string,.show_window_menu=top_menu,.move=top_move,
    .resize=top_resize,.set_max_size=top_size,.set_min_size=top_size,
    .set_maximized=top_void,.unset_maximized=top_void,.set_fullscreen=top_object,
    .unset_fullscreen=top_void,.set_minimized=top_void
};
static void xdg_toplevel_create(struct wl_client*c,struct wl_resource*r,uint32_t id){
    struct owned_surface *o=wl_resource_get_user_data(r);
    if(o->toplevel){wl_client_post_implementation_error(c,"duplicate toplevel");return;}
    o->toplevel=wl_resource_create(c,&xdg_toplevel_interface,1,id);
    if(!o->toplevel){wl_client_post_no_memory(c);return;}
    wl_resource_set_implementation(o->toplevel,&toplevel_impl,o,toplevel_gone);
}
static void xdg_popup_refuse(struct wl_client*c,struct wl_resource*r,uint32_t id,
                            struct wl_resource*p,struct wl_resource*positioner){
    (void)r;(void)id;(void)p;(void)positioner;
    wl_client_post_implementation_error(c,"popup outside owned fixture");
}
static void xdg_geometry(struct wl_client*c,struct wl_resource*r,
                         int32_t x,int32_t y,int32_t w,int32_t h){
    (void)c;(void)r;(void)x;(void)y;(void)w;(void)h;
}
static void xdg_ack(struct wl_client*c,struct wl_resource*r,uint32_t serial){
    struct owned_surface *o=wl_resource_get_user_data(r);
    if(!serial || serial!=o->configure_serial){
        wl_client_post_implementation_error(c,"invalid configure ack");return;
    }
    o->acknowledged=1;
}
static const struct xdg_surface_interface xdg_surface_impl={
    .destroy=resource_destroy,.get_toplevel=xdg_toplevel_create,
    .get_popup=xdg_popup_refuse,.set_window_geometry=xdg_geometry,.ack_configure=xdg_ack
};
static void wm_positioner_refuse(struct wl_client*c,struct wl_resource*r,uint32_t id){
    (void)r;(void)id;wl_client_post_implementation_error(c,"positioner outside fixture");
}
static void wm_surface(struct wl_client*c,struct wl_resource*r,uint32_t id,
                        struct wl_resource*surface){
    struct fixture *f=wl_resource_get_user_data(r);
    struct owned_surface *o=owned_surface_for(f,surface);
    if(!o || o->xdg){wl_client_post_implementation_error(c,"unqualified xdg surface");return;}
    o->xdg=wl_resource_create(c,&xdg_surface_interface,1,id);
    if(!o->xdg){wl_client_post_no_memory(c);return;}
    wl_resource_set_implementation(o->xdg,&xdg_surface_impl,o,xdg_gone);
}
static void wm_pong(struct wl_client*c,struct wl_resource*r,uint32_t serial){
    (void)c;(void)r;(void)serial;
}
static const struct xdg_wm_base_interface wm_impl={
    .destroy=resource_destroy,.create_positioner=wm_positioner_refuse,
    .get_xdg_surface=wm_surface,.pong=wm_pong
};
static void bind_wm(struct wl_client*c,void*data,uint32_t version,uint32_t id){
    struct wl_resource *r=wl_resource_create(c,&xdg_wm_base_interface,(int)version,id);
    if(!r){wl_client_post_no_memory(c);return;}
    wl_resource_set_implementation(r,&wm_impl,data,NULL);
}

/* Real optional protocol objects; only the operations production uses. */
static void optional_gone(struct wl_resource*r){
    struct owned_surface*owner=wl_resource_get_user_data(r);
    if(owner->viewport==r)owner->viewport=NULL;
    else if(owner->fractional==r)owner->fractional=NULL;
    else if(owner->decoration==r)owner->decoration=NULL;
    else owner->fixture->surface_ledger.failed=1;
}

static void viewport_source(struct wl_client*c,struct wl_resource*r,
    wl_fixed_t x,wl_fixed_t y,wl_fixed_t w,wl_fixed_t h){
    (void)c;(void)r;(void)x;(void)y;(void)w;(void)h;
}
static void viewport_destination(struct wl_client*c,struct wl_resource*r,int32_t w,int32_t h){
    (void)c;(void)r;(void)w;(void)h;
}
static const struct wp_viewport_interface viewport_impl={
    .destroy=resource_destroy,.set_source=viewport_source,.set_destination=viewport_destination
};
static void viewport_create(struct wl_client*c,struct wl_resource*r,uint32_t id,
                            struct wl_resource*surface){
    struct fixture*f=wl_resource_get_user_data(r);
    struct owned_surface*owner=owned_surface_for(f,surface);
    if(!owner || owner->viewport){
        wl_client_post_implementation_error(c,"foreign or duplicate viewport surface");return;
    }
    struct wl_resource*child=wl_resource_create(c,&wp_viewport_interface,1,id);
    if(!child){wl_client_post_no_memory(c);return;}
    owner->viewport=child;
    wl_resource_set_implementation(child,&viewport_impl,owner,optional_gone);
}
static const struct wp_viewporter_interface viewporter_impl={
    .destroy=resource_destroy,.get_viewport=viewport_create
};
static void bind_viewporter(struct wl_client*c,void*data,uint32_t version,uint32_t id){
    struct wl_resource*r=wl_resource_create(c,&wp_viewporter_interface,(int)version,id);
    if(!r){wl_client_post_no_memory(c);return;}
    wl_resource_set_implementation(r,&viewporter_impl,data,NULL);
}
static const struct wp_fractional_scale_v1_interface fractional_impl={.destroy=resource_destroy};
static void fractional_create(struct wl_client*c,struct wl_resource*r,uint32_t id,
                              struct wl_resource*surface){
    struct fixture*f=wl_resource_get_user_data(r);
    struct owned_surface*owner=owned_surface_for(f,surface);
    if(!owner || owner->fractional){
        wl_client_post_implementation_error(c,"foreign or duplicate fractional surface");return;
    }
    struct wl_resource*child=wl_resource_create(c,&wp_fractional_scale_v1_interface,1,id);
    if(!child){wl_client_post_no_memory(c);return;}
    owner->fractional=child;
    wl_resource_set_implementation(child,&fractional_impl,owner,optional_gone);
    wp_fractional_scale_v1_send_preferred_scale(child,120);
}
static const struct wp_fractional_scale_manager_v1_interface fractional_manager_impl={
    .destroy=resource_destroy,.get_fractional_scale=fractional_create
};
static void bind_fractional(struct wl_client*c,void*data,uint32_t version,uint32_t id){
    struct wl_resource*r=wl_resource_create(c,&wp_fractional_scale_manager_v1_interface,(int)version,id);
    if(!r){wl_client_post_no_memory(c);return;}
    wl_resource_set_implementation(r,&fractional_manager_impl,data,NULL);
}
static void decoration_mode(struct wl_client*c,struct wl_resource*r,uint32_t mode){
    (void)c;(void)mode;
    zxdg_toplevel_decoration_v1_send_configure(r,ZXDG_TOPLEVEL_DECORATION_V1_MODE_SERVER_SIDE);
}
static void decoration_unset(struct wl_client*c,struct wl_resource*r){decoration_mode(c,r,0);}
static const struct zxdg_toplevel_decoration_v1_interface decoration_impl={
    .destroy=resource_destroy,.set_mode=decoration_mode,.unset_mode=decoration_unset
};
static void decoration_create(struct wl_client*c,struct wl_resource*r,uint32_t id,
                              struct wl_resource*toplevel){
    struct fixture*f=wl_resource_get_user_data(r);
    struct owned_surface*owner=wl_resource_get_user_data(toplevel);
    if(!owner || owner->fixture!=f || owner->toplevel!=toplevel || owner->decoration){
        wl_client_post_implementation_error(c,"foreign decoration toplevel");return;
    }
    struct wl_resource*child=wl_resource_create(c,&zxdg_toplevel_decoration_v1_interface,1,id);
    if(!child){wl_client_post_no_memory(c);return;}
    owner->decoration=child;
    wl_resource_set_implementation(child,&decoration_impl,owner,optional_gone);
}
static const struct zxdg_decoration_manager_v1_interface decoration_manager_impl={
    .destroy=resource_destroy,.get_toplevel_decoration=decoration_create
};
static void bind_decoration(struct wl_client*c,void*data,uint32_t version,uint32_t id){
    struct wl_resource*r=wl_resource_create(c,&zxdg_decoration_manager_v1_interface,(int)version,id);
    if(!r){wl_client_post_no_memory(c);return;}
    wl_resource_set_implementation(r,&decoration_manager_impl,data,NULL);
}
/* Role-only protocol peer. Client semantic authority below is independently
 * committed at done; the server ledger observes actual native request order. */
static void role_server_gone(struct wl_resource*r){
    struct role_server*role=wl_resource_get_user_data(r);
    role->proxy=NULL;role->surface=NULL;
}
static const struct zwp_input_popup_surface_v2_interface role_server_impl={
    .destroy=resource_destroy
};
static void im_popup(struct wl_client*c,struct wl_resource*r,uint32_t id,
                     struct wl_resource*surface){
    struct fixture*f=wl_resource_get_user_data(r);
    if(!surface || wl_resource_get_client(surface)!=c ||
       strcmp(wl_resource_get_class(surface),"wl_surface")){
        wl_client_post_implementation_error(c,"foreign role surface");return;
    }
    if(f->last_role_create && f->last_role_destroy<=f->last_role_create)
        f->role_order_failed=1; /* observation only, not a protocol restriction */
    f->last_role_create=f->wire_requests;
    struct owned_surface*owner=owned_surface_for(f,surface);
    if(!owner || owner->im_role_assigned){
        wl_client_post_implementation_error(c,"permanent surface role");return;
    }
    for(unsigned i=0;i<8;i++)if(!f->role_servers[i].proxy){
        struct role_server*role=&f->role_servers[i];
        role->fixture=f;role->surface=surface;
        role->proxy=wl_resource_create(c,&zwp_input_popup_surface_v2_interface,1,id);
        if(!role->proxy){wl_client_post_no_memory(c);return;}
        owner->im_role_assigned=1;
        wl_resource_set_implementation(role->proxy,&role_server_impl,role,role_server_gone);
        zwp_input_popup_surface_v2_send_text_input_rectangle(role->proxy,1,2,3,4);
        return;
    }
    wl_client_post_implementation_error(c,"role fixture bound");
}
static void im_string(struct wl_client*c,struct wl_resource*r,const char*t){
    (void)r;(void)t;wl_client_post_implementation_error(c,"unexpected IM content");
}
static void im_preedit(struct wl_client*c,struct wl_resource*r,const char*t,int32_t b,int32_t e){
    (void)b;(void)e;im_string(c,r,t);
}
static void im_delete(struct wl_client*c,struct wl_resource*r,uint32_t b,uint32_t a){
    (void)r;(void)b;(void)a;wl_client_post_implementation_error(c,"unexpected IM delete");
}
static void im_commit(struct wl_client*c,struct wl_resource*r,uint32_t serial){
    (void)r;(void)serial;wl_client_post_implementation_error(c,"unexpected IM commit");
}
static void im_grab(struct wl_client*c,struct wl_resource*r,uint32_t id){
    (void)r;(void)id;wl_client_post_implementation_error(c,"unexpected IM keyboard grab");
}
static void im_gone(struct wl_resource*r){
    struct fixture*f=wl_resource_get_user_data(r);if(f->im_resource==r)f->im_resource=NULL;
}
static void im_destroy_request(struct wl_client*c,struct wl_resource*r){
    struct fixture*f=wl_resource_get_user_data(r);
    /* The pinned protocol destroys associated popup objects with the parent.
     * This is resource consumption, not a child destructor request: the wire
     * ledger must retain that distinction for the host ordering oracle. */
    for(unsigned i=0;i<8;i++)if(f->role_servers[i].proxy)
        wl_resource_destroy(f->role_servers[i].proxy);
    resource_destroy(c,r);
}
static const struct zwp_input_method_v2_interface im_impl={
    .commit_string=im_string,.set_preedit_string=im_preedit,
    .delete_surrounding_text=im_delete,.commit=im_commit,
    .get_input_popup_surface=im_popup,.grab_keyboard=im_grab,.destroy=im_destroy_request
};
static void manager_method(struct wl_client*c,struct wl_resource*r,
                           struct wl_resource*seat,uint32_t id){
    struct fixture*f=wl_resource_get_user_data(r);
    if(seat!=f->seat_resource || f->im_resource){
        wl_client_post_implementation_error(c,"wrong IM seat");return;
    }
    f->im_resource=wl_resource_create(c,&zwp_input_method_v2_interface,1,id);
    if(!f->im_resource){wl_client_post_no_memory(c);return;}
    wl_resource_set_implementation(f->im_resource,&im_impl,f,im_gone);
}
static const struct zwp_input_method_manager_v2_interface im_manager_impl={
    .get_input_method=manager_method,.destroy=resource_destroy
};
static void bind_im(struct wl_client*c,void*data,uint32_t v,uint32_t id){
    struct wl_resource*r=wl_resource_create(c,&zwp_input_method_manager_v2_interface,(int)v,id);
    if(!r){wl_client_post_no_memory(c);return;}
    wl_resource_set_implementation(r,&im_manager_impl,data,NULL);
}
static uint32_t surface_kind(const char*name){
    const char*names[]={"wl_surface","wp_viewport","wp_fractional_scale_v1",
        "xdg_surface","xdg_toplevel","zxdg_toplevel_decoration_v1",
        "zwp_input_popup_surface_v2"};
    for(unsigned i=0;i<7;i++)if(!strcmp(name,names[i]))return i+1;
    return 0;
}
static void ledger_gone(struct wl_listener*listener,void*data){
    struct surface_record*record=wl_container_of(listener,record,destroyed);
    struct fixture*f=record->fixture;
    struct surface_entry*entry=&f->surface_ledger.entries[record->index];
    if(record->resource!=data || entry->gone)f->surface_ledger.failed=1;
    entry->gone++;
    entry->gone_after_disconnect=f->client==NULL;
    record->resource=NULL;
    wl_list_remove(&record->destroyed.link);
    wl_list_init(&record->destroyed.link);
}

static enum wl_iterator_result count_resource(struct wl_resource *r,void *data){
    struct host_stats *s=data;const char *name=wl_resource_get_class(r);
    if(!strcmp(name,"wl_surface"))s->surface_live++;
    else if(!strcmp(name,"wl_shm_pool"))s->pool_live++;
    else if(!strcmp(name,"wl_buffer"))s->buffer_live++;
    return WL_ITERATOR_CONTINUE;
}
static void resource_created(struct wl_listener *listener,void *data){
    struct fixture *f=wl_container_of(listener,f,resource_created);
    uint32_t kind=surface_kind(wl_resource_get_class(data));
    if((f->owned_mode==2 || f->role_mode) && kind){
        struct surface_observation*ledger=&f->surface_ledger;
        if(ledger->count==32){
            ledger->failed=1;wl_client_post_implementation_error(f->client,"surface ledger capacity");return;
        }
        unsigned i=ledger->count++;
        ledger->entries[i]=(struct surface_entry){.id=wl_resource_get_id(data),.kind=kind,.created=1};
        struct surface_record*record=&f->surface_records[i];
        record->fixture=f;record->resource=data;record->index=i;
        record->destroyed.notify=ledger_gone;
        wl_resource_add_destroy_listener(data,&record->destroyed);
    }
    if(!strcmp(wl_resource_get_class(data),"wl_callback")){
        f->stats.callback_created++;
        f->last_callback_id=wl_resource_get_id(data);
    }
}
static void log_protocol(void *data,enum wl_protocol_logger_type direction,
                         const struct wl_protocol_logger_message *message){
    struct fixture *f=data;
    if(direction==WL_PROTOCOL_LOGGER_REQUEST && message->resource &&
       wl_resource_get_client(message->resource)==f->client){
        if((f->owned_mode==2 || f->role_mode) && surface_kind(wl_resource_get_class(message->resource))){
            int found=0;
            for(unsigned i=0;i<f->surface_ledger.count;i++){
                if(f->surface_records[i].resource!=message->resource)continue;
                found=1;
                struct surface_entry*entry=&f->surface_ledger.entries[i];
                if(!strcmp(message->message->name,"destroy")){
                    entry->destroy_requests++;
                    if(f->role_mode && entry->kind==7)f->last_role_destroy=f->wire_requests+1;
                    if(f->surface_ledger.sequence==UINT32_MAX)f->surface_ledger.failed=1;
                    else entry->destroy_order=++f->surface_ledger.sequence;
                }else if(entry->kind==1 && !strcmp(message->message->name,"commit"))entry->commits++;
            }
            if(!found)f->surface_ledger.failed=1;
        }
        if(f->wire_requests!=UINT64_MAX)++f->wire_requests;
        else f->failed=1;
    }
}
struct owned_wire_observation {uint64_t requests,callbacks,client_alive,last_callback_id;};
struct slot_observation {int enabled,held,commits,detaches,releases,failed;};
struct slot_request {int operation;uint32_t buffer_id;};

/* Content-only typed request/reply. All server observations cross this
 * existing out-of-band channel; the client never reads server-thread fields. */
struct content_request { uint32_t signature,payload_bytes,operation,surface_id,surface_instance,width,height,pixel; };
struct content_observation {
    uint32_t signature,payload_bytes,failed,enabled,surface_id,surface_instance,surface_live,role_live;
    uint32_t commits,detaches,releases,held,width,height,stride,format,pixel,pixels_checked;
    uint32_t buffers[4];
};
static void content_control(struct fixture *f,int fd) {
    struct content_request request;
    struct content_observation out={.signature=0x434f4e54U,.payload_bytes=sizeof(out)};
    struct owned_surface *owner=NULL;
    if(transfer(fd,&request,sizeof(request),0)!=0){wl_display_terminate(f->server);return;}
    if(request.signature!=0x434e5451U || request.payload_bytes!=sizeof(request)) {
        f->failed=1;out.failed=1;
        if(transfer(fd,&out,sizeof(out),1)!=0)wl_display_terminate(f->server);
        return;
    }
    if(request.operation==0){
        if(!f->role_mode || f->content_mode || request.surface_id || request.surface_instance ||
           !request.width || !request.height || request.width>256 || request.height>256)
            f->failed=1;
        else {
            f->content_mode=1;f->slot_mode=1;
            f->content_expected_width=request.width;f->content_expected_height=request.height;
            f->content_expected_pixel=request.pixel;
        }
    }else {
        if(!f->content_mode || !request.surface_id || request.width || request.height || request.pixel)f->failed=1;
        for(unsigned i=0;i<8;i++)if(f->owned_surfaces[i].surface_id==request.surface_id &&
            (request.surface_instance?f->owned_surfaces[i].surface_instance==request.surface_instance:
             (request.operation==1 && f->owned_surfaces[i].surface!=NULL))){
            owner=&f->owned_surfaces[i];break;
        }
        if(!owner)f->failed=1;
    }
    if(owner && !f->failed){
        unsigned role_live=0;
        for(unsigned i=0;i<8;i++)if(f->role_servers[i].proxy &&
           f->role_servers[i].surface==owner->surface && owner->surface)role_live++;
        if(request.operation==2){
            /* Emit BEFORE retirement, read without selected-queue dispatch,
             * then retire and create a successor before dispatching old input. */
            if(!owner->surface || !role_live || !owner->content_commits || !f->client ||
               f->serial>UINT32_MAX-16U)f->failed=1;
            else for(unsigned i=0;i<16;i++)if(f->pointers[i]){
                struct wl_resource *p=f->pointers[i];uint32_t serial=++f->serial;
                wl_pointer_send_enter(p,serial,owner->surface,wl_fixed_from_int(7),wl_fixed_from_int(9));
                wl_pointer_send_motion(p,11,wl_fixed_from_int(13),wl_fixed_from_int(17));
                wl_pointer_send_button(p,serial,11,0x110,WL_POINTER_BUTTON_STATE_PRESSED);
                wl_pointer_send_axis(p,11,WL_POINTER_AXIS_VERTICAL_SCROLL,wl_fixed_from_int(1));
                if(wl_resource_get_version(p)>=5)wl_pointer_send_frame(p);
                wl_pointer_send_button(p,serial,12,0x110,WL_POINTER_BUTTON_STATE_RELEASED);
                wl_pointer_send_leave(p,serial,owner->surface);
                if(wl_resource_get_version(p)>=5)wl_pointer_send_frame(p);
            }
        }else if(request.operation==3){
            /* Strictly later than BOTH role and surface consumption. */
            if(owner->surface || role_live || !owner->content_detaches || !f->client)f->failed=1;
            else for(unsigned i=0;i<4;i++)if(owner->held[i].buffer){
                wl_buffer_send_release(owner->held[i].buffer);
                clear_held_slot(&owner->held[i]);
                owner->content_releases++;f->slot_releases++;
            }
        }else if(request.operation!=1)f->failed=1;
        out.surface_id=owner->surface_id;out.surface_instance=owner->surface_instance;out.surface_live=owner->surface!=NULL;out.role_live=role_live;
        out.commits=owner->content_commits;out.detaches=owner->content_detaches;
        out.releases=owner->content_releases;out.width=owner->content_width;
        out.height=owner->content_height;out.stride=owner->content_stride;
        out.format=owner->content_format;out.pixel=owner->content_pixel;
        out.pixels_checked=owner->content_pixels_checked;
        for(unsigned i=0;i<4;i++)if(owner->held[i].buffer){
            out.buffers[i]=wl_resource_get_id(owner->held[i].buffer);out.held++;
        }
    }
    out.enabled=f->content_mode;out.failed=f->failed||f->surface_ledger.failed;
    wl_display_flush_clients(f->server);
    if(transfer(fd,&out,sizeof(out),1)!=0)wl_display_terminate(f->server);
}

/* Repository-private bounded fixture ABI; not a Guiyom production API. */
struct menu_roi { uint32_t x,y,width,height; };
struct menu_pixels { uint32_t pixels,opaque,nonbackground,digest; };
struct menu_request {
    uint32_t signature,version,payload_bytes,operation,surface_id,surface_instance;
    uint32_t width,height,background;
    int32_t x,y;
    uint32_t roi_count;
    struct menu_roi rois[4];
};
struct menu_observation {
    uint32_t signature,version,payload_bytes,failed,enabled,surface_id,surface_instance;
    uint32_t commits,width,height,stride,format,pixels,opaque,nonbackground,digest,roi_count;
    struct menu_pixels rois[4];
};
_Static_assert(sizeof(struct menu_request)==112,"menu request ABI");
_Static_assert(sizeof(struct menu_observation)==132,"menu observation ABI");
static struct menu_pixels menu_scan(const uint32_t *pixels,uint32_t stride,
                                    struct menu_roi roi,uint32_t background) {
    struct menu_pixels out={.digest=2166136261U};
    for(uint32_t y=roi.y;y<roi.y+roi.height;y++)
        for(uint32_t x=roi.x;x<roi.x+roi.width;x++){
            uint32_t pixel=pixels[y*stride+x];
            out.pixels++;out.opaque+=(pixel>>24)==255;out.nonbackground+=pixel!=background;
            /* Defined channel-byte order, not a font-dependent golden hash. */
            for(unsigned shift=0;shift<32;shift+=8){out.digest^=(pixel>>shift)&255U;out.digest*=16777619U;}
        }
    return out;
}
static void menu_control(struct fixture *f,int fd) {
    struct menu_request q;
    struct menu_observation out={.signature=0x4d4e5552U,.version=1,.payload_bytes=sizeof(out)};
    struct owned_surface *owner=NULL;
    if(transfer(fd,&q,sizeof(q),0)!=0){wl_display_terminate(f->server);return;}
    if(q.signature!=0x4d4e5551U || q.version!=1 || q.payload_bytes!=sizeof(q) || q.operation>7 || q.roi_count>4)
        f->failed=1;
    if(!f->failed && q.operation==0){
        if(!f->role_mode || f->content_mode || q.surface_id || q.surface_instance ||
           !q.width || !q.height || q.width>256 || q.height>256 || (q.background>>24)!=255 ||
           q.x || q.y || q.roi_count)f->failed=1;
        else {
            f->content_mode=1;f->slot_mode=1;f->menu_raster=1;
            f->content_expected_width=q.width;f->content_expected_height=q.height;
            f->content_expected_pixel=q.background;
        }
    }else if(!f->failed){
        if(!f->menu_raster || !q.surface_id || !q.surface_instance || q.width || q.height || q.background)
            f->failed=1;
        for(unsigned i=0;i<8;i++)if(f->owned_surfaces[i].surface_id==q.surface_id &&
            f->owned_surfaces[i].surface_instance==q.surface_instance){owner=&f->owned_surfaces[i];break;}
        if(!owner || !owner->surface || !owner->content_commits)f->failed=1;
        if(q.operation==1){
            if(q.x || q.y)f->failed=1;
        }else if(q.roi_count || q.x<0 || q.y<0 ||
                 (uint32_t)q.x>=f->content_expected_width || (uint32_t)q.y>=f->content_expected_height)f->failed=1;
    }
    /* Reject nonzero unused ROI data as malformed framing, no hidden options. */
    for(unsigned i=0;i<4;i++){
        struct menu_roi roi=q.rois[i];
        if(i>=q.roi_count){if(roi.x || roi.y || roi.width || roi.height)f->failed=1;}
        else if(q.operation!=1 || !roi.width || !roi.height || roi.x>=f->content_expected_width ||
                roi.y>=f->content_expected_height || roi.width>f->content_expected_width-roi.x ||
                roi.height>f->content_expected_height-roi.y)f->failed=1;
    }
    if(owner && !f->failed){
        unsigned role_live=0;
        for(unsigned i=0;i<8;i++)if(f->role_servers[i].proxy &&
            f->role_servers[i].surface==owner->surface)role_live++;
        if(!role_live || !f->client)f->failed=1;
        else if(q.operation==1){
            struct wl_resource *native=NULL;
            for(unsigned i=0;i<4;i++)if(owner->held[i].buffer &&
               wl_resource_get_id(owner->held[i].buffer)==owner->menu_latest_buffer)native=owner->held[i].buffer;
            struct wl_shm_buffer *buffer=native?wl_shm_buffer_get(native):NULL;
            if(!buffer)f->failed=1;
            else {
                int width=wl_shm_buffer_get_width(buffer),height=wl_shm_buffer_get_height(buffer);
                int stride=wl_shm_buffer_get_stride(buffer);
                if(width!=(int)f->content_expected_width || height!=(int)f->content_expected_height ||
                   stride!=width*4 || wl_shm_buffer_get_format(buffer)!=WL_SHM_FORMAT_ARGB8888)f->failed=1;
                else {
                    wl_shm_buffer_begin_access(buffer);
                    const uint32_t *pixels=wl_shm_buffer_get_data(buffer);
                    if(!pixels)f->failed=1;
                    else {
                        struct menu_pixels stats=menu_scan(pixels,(uint32_t)width,
                            (struct menu_roi){0,0,(uint32_t)width,(uint32_t)height},f->content_expected_pixel);
                        out.pixels=stats.pixels;out.opaque=stats.opaque;
                        out.nonbackground=stats.nonbackground;out.digest=stats.digest;
                        out.roi_count=q.roi_count;
                        for(unsigned i=0;i<q.roi_count;i++)out.rois[i]=menu_scan(pixels,(uint32_t)width,q.rois[i],f->content_expected_pixel);
                    }
                    wl_shm_buffer_end_access(buffer);
                }
            }
        }else {
            if(f->serial>UINT32_MAX-32U)f->failed=1;
            if(q.operation==2 && f->menu_pressed)f->failed=1;
            if(q.operation>=3 && f->menu_focus_instance!=owner->surface_instance)f->failed=1;
            if((q.operation==3 && f->menu_pressed) || (q.operation==4 && !f->menu_pressed))f->failed=1;
            if(q.operation==6 || q.operation==7){
                unsigned live_pointers=0;
                for(unsigned i=0;i<16;i++)if(f->pointers[i])live_pointers++;
                if(f->menu_pressed || !live_pointers)f->failed=1;
            }
            if(!f->failed){
                struct wl_resource *previous=NULL;
                for(unsigned i=0;i<8;i++)if(f->owned_surfaces[i].surface_instance==f->menu_focus_instance)
                    previous=f->owned_surfaces[i].surface;
                for(unsigned i=0;i<16;i++)if(f->pointers[i]){
                    struct wl_resource *p=f->pointers[i];uint32_t serial=++f->serial;
                    if(q.operation==2){
                        if(previous!=owner->surface){
                            if(previous)wl_pointer_send_leave(p,serial,previous);
                            wl_pointer_send_enter(p,serial,owner->surface,wl_fixed_from_int(q.x),wl_fixed_from_int(q.y));
                        }
                        wl_pointer_send_motion(p,serial,wl_fixed_from_int(q.x),wl_fixed_from_int(q.y));
                    }else if(q.operation==3 || q.operation==4){
                        wl_pointer_send_motion(p,serial,wl_fixed_from_int(q.x),wl_fixed_from_int(q.y));
                        wl_pointer_send_button(p,serial,serial,0x110,
                            q.operation==3?WL_POINTER_BUTTON_STATE_PRESSED:WL_POINTER_BUTTON_STATE_RELEASED);
                    }else if(q.operation==5){
                        wl_pointer_send_leave(p,serial,owner->surface);
                    }else if(q.operation==6 || q.operation==7){
                        wl_pointer_send_motion(p,serial,wl_fixed_from_int(q.x),wl_fixed_from_int(q.y));
                        wl_pointer_send_axis(p,serial,WL_POINTER_AXIS_VERTICAL_SCROLL,
                            wl_fixed_from_int(q.operation==6?1:-1));
                    }
                    if(wl_resource_get_version(p)>=5)wl_pointer_send_frame(p);
                }
                if(q.operation==2)f->menu_focus_instance=owner->surface_instance;
                if(q.operation==3)f->menu_pressed=1;
                if(q.operation==4 || q.operation==5)f->menu_pressed=0;
                if(q.operation==5)f->menu_focus_instance=0;
            }
        }
        out.surface_id=owner->surface_id;out.surface_instance=owner->surface_instance;
        out.commits=owner->content_commits;out.width=owner->content_width;out.height=owner->content_height;
        out.stride=owner->content_stride;out.format=owner->content_format;
    }
    out.enabled=f->menu_raster;out.failed=f->failed || f->surface_ledger.failed;
    wl_display_flush_clients(f->server);
    if(transfer(fd,&out,sizeof(out),1)!=0)wl_display_terminate(f->server);
}

/* Exact host-owned foreign ingress, never a Guiyom target or mapped role. */
struct foreign_request {uint32_t signature,version,payload_bytes,operation,surface_id,surface_instance;};
struct foreign_observation {uint32_t signature,version,payload_bytes,failed,surface_id,surface_instance,surface_live,batches;};
_Static_assert(sizeof(struct foreign_request)==24,"foreign request ABI");
_Static_assert(sizeof(struct foreign_observation)==32,"foreign observation ABI");
static void foreign_control(struct fixture *f,int fd){
    struct foreign_request q;
    struct foreign_observation out={.signature=0x46524752U,.version=1,.payload_bytes=sizeof(out)};
    struct owned_surface *owner=NULL;
    if(transfer(fd,&q,sizeof(q),0)!=0){wl_display_terminate(f->server);return;}
    if(q.signature!=0x46524751U || q.version!=1 || q.payload_bytes!=sizeof(q) ||
       q.operation>2 || !f->menu_raster || !q.surface_id)f->failed=1;
    if(!f->failed){
        for(unsigned i=0;i<8;i++)if(f->owned_surfaces[i].surface_id==q.surface_id && f->owned_surfaces[i].surface &&
           (!q.operation || f->owned_surfaces[i].surface_instance==q.surface_instance)){
            owner=&f->owned_surfaces[i];break;
        }
        if(!owner || owner->im_role_assigned || owner->xdg || owner->toplevel || owner->viewport ||
           owner->fractional || owner->decoration || owner->content_commits || owner->pending_attached)
            f->failed=1;
        if(q.operation==0){
            if(q.surface_instance || f->foreign_server_id)f->failed=1;
            else if(!f->failed){f->foreign_server_id=q.surface_id;f->foreign_server_instance=owner->surface_instance;}
        }else if(!q.surface_instance || q.surface_id!=f->foreign_server_id ||
                 q.surface_instance!=f->foreign_server_instance)f->failed=1;
    }
    if(owner && !f->failed && q.operation==2){
        unsigned pointers=0;
        for(unsigned i=0;i<16;i++)pointers+=f->pointers[i]!=NULL;
        if(!f->client || !pointers || !f->menu_focus_instance || !f->menu_pressed ||
           f->serial>UINT32_MAX-16U || f->foreign_batches==UINT32_MAX)f->failed=1;
        else {
            for(unsigned i=0;i<16;i++)if(f->pointers[i]){
                struct wl_resource *p=f->pointers[i];uint32_t serial=++f->serial;
                wl_pointer_send_enter(p,serial,owner->surface,wl_fixed_from_int(7),wl_fixed_from_int(9));
                wl_pointer_send_motion(p,serial,wl_fixed_from_int(13),wl_fixed_from_int(17));
                wl_pointer_send_button(p,serial,serial,0x110,WL_POINTER_BUTTON_STATE_PRESSED);
                wl_pointer_send_axis(p,serial,WL_POINTER_AXIS_VERTICAL_SCROLL,wl_fixed_from_int(1));
                if(wl_resource_get_version(p)>=5)wl_pointer_send_frame(p);
                wl_pointer_send_button(p,serial,serial,0x110,WL_POINTER_BUTTON_STATE_RELEASED);
                wl_pointer_send_leave(p,serial,owner->surface);
                if(wl_resource_get_version(p)>=5)wl_pointer_send_frame(p);
            }
            f->foreign_batches++;f->menu_focus_instance=0;f->menu_pressed=0;
        }
    }
    if(owner){out.surface_id=owner->surface_id;out.surface_instance=owner->surface_instance;out.surface_live=owner->surface!=NULL;}
    out.batches=f->foreign_batches;out.failed=f->failed || f->surface_ledger.failed;
    wl_display_flush_clients(f->server);
    if(transfer(fd,&out,sizeof(out),1)!=0)wl_display_terminate(f->server);
}

static void aged_checkpoint_server(struct fixture*f,const struct aged_request*q,
                                    struct aged_observation*out){
    memset(out,0,sizeof(*out));out->echoed=*q;
    out->signature=0x41474552U;out->payload_bytes=sizeof(*out);out->failed=1;
    struct surface_observation*l=&f->surface_ledger;
    struct owned_surface*target=NULL;
    unsigned role_count=0,surface_count=0,viewport_count=0,fractional_count=0;
    uint32_t surface_order=0;
    if(q->signature!=0x41474551U || q->payload_bytes!=sizeof(*q) ||
       !f->client || !f->role_mode || !f->content_mode || f->failed || l->failed ||
       f->role_order_failed || f->aged_server_cycles==UINT64_MAX ||
       q->cycle!=f->aged_server_cycles+1 || !q->epoch ||
       q->request<=f->aged_server_request || q->instance<=f->aged_server_instance ||
       !q->host_id || !q->role_id || !q->surface_id || q->host_id==q->surface_id ||
       l->count<3 || l->count>32 ||
       UINT64_MAX-f->aged_server_objects<l->count-1)goto done;
    /* The persistent host entry/listener is not moved or reset. */
    struct surface_entry*h=&l->entries[0];
    if(h->kind!=1 || h->id!=q->host_id || h->created!=1 || h->gone ||
       h->destroy_requests || h->gone_after_disconnect ||
       f->surface_records[0].resource!=f->surface_resource || !f->surface_resource ||
       wl_resource_get_id(f->surface_resource)!=q->host_id)goto done;
    for(unsigned i=0;i<8;i++){
        struct owned_surface*o=&f->owned_surfaces[i];
        if(o->surface_id==q->surface_id && o->surface_instance==q->instance)target=o;
        if(f->role_servers[i].proxy || f->role_servers[i].surface)goto done;
        for(unsigned j=0;j<4;j++)if(o->held[j].buffer)goto done;
        if(o->surface && o->surface!=f->surface_resource)goto done;
        if(o->xdg || o->toplevel || o->viewport || o->fractional || o->decoration)goto done;
    }
    if(!target || target->surface || !target->im_role_assigned ||
       !target->content_commits || !target->content_releases)goto done;
    for(unsigned i=1;i<l->count;i++){
        struct surface_entry*e=&l->entries[i];
        struct surface_record*r=&f->surface_records[i];
        if(e->created!=1 || e->destroy_requests!=1 || e->gone!=1 ||
           e->gone_after_disconnect || !e->destroy_order || r->resource ||
           r->destroyed.link.next!=&r->destroyed.link ||
           r->destroyed.link.prev!=&r->destroyed.link)goto done;
        if(e->kind==1){if(e->id!=q->surface_id || !e->commits)goto done;
            surface_count++;surface_order=e->destroy_order;}
        else if(e->kind==7){if(e->id!=q->role_id || e->commits)goto done;role_count++;}
        else if(e->kind==2){if(e->commits)goto done;viewport_count++;}
        else if(e->kind==3){if(e->commits)goto done;fractional_count++;}
        else goto done;
    }
    if(surface_count!=1 || role_count!=1 || viewport_count>1 || fractional_count>1 ||
       (uint64_t)l->sequence!=f->aged_server_objects+l->count-1)goto done;
    for(unsigned i=1;i<l->count;i++)if(l->entries[i].kind!=1 &&
       l->entries[i].destroy_order>=surface_order)goto done;
    struct host_stats live={0};wl_client_for_each_resource(f->client,count_resource,&live);
    if(live.surface_live!=1 || live.pool_live || live.buffer_live)goto done;
    /* All checks precede evidence consumption. No live listener is reclaimed. */
    f->aged_server_cycles=q->cycle;f->aged_server_objects+=l->count-1;
    f->aged_server_request=q->request;f->aged_server_instance=q->instance;
    for(unsigned i=1;i<l->count;i++){
        memset(&l->entries[i],0,sizeof(l->entries[i]));
        /* Detached listener record storage is reused by resource_created. */
        memset(&f->surface_records[i],0,sizeof(f->surface_records[i]));
    }
    l->count=1;out->failed=0;out->consumed=1;
 done:
    out->cycles=f->aged_server_cycles;out->objects=f->aged_server_objects;
    out->last_request=f->aged_server_request;out->last_instance=f->aged_server_instance;
    out->sequence=l->sequence;
}
static int server_control(int fd,uint32_t mask,void*data){
    struct fixture*f=data;char command;(void)mask;
    if(read(fd,&command,1)!=1){wl_display_terminate(f->server);return 0;}
    if(command=='O'){output_control(f,fd);return 0;}
    if(command=='P'){burst_arm_server(f,fd);return 0;}
    if(command=='C'){content_control(f,fd);return 0;}
    if(command=='M'){menu_control(f,fd);return 0;}
    if(command=='F'){foreign_control(f,fd);return 0;}
    if(command=='I'){
        int operation;
        if(transfer(fd,&operation,sizeof(operation),0)!=0){wl_display_terminate(f->server);return 0;}
        if(!f->role_mode || !f->im_resource)f->failed=1;
        else if(operation==1)zwp_input_method_v2_send_activate(f->im_resource);
        else if(operation==2)zwp_input_method_v2_send_done(f->im_resource);
        else if(operation==3){
            zwp_input_method_v2_send_deactivate(f->im_resource);
            zwp_input_method_v2_send_activate(f->im_resource);
            zwp_input_method_v2_send_done(f->im_resource);
        }else if(operation==4){
            zwp_input_method_v2_send_deactivate(f->im_resource);
            zwp_input_method_v2_send_done(f->im_resource);
            zwp_input_method_v2_send_activate(f->im_resource);
            zwp_input_method_v2_send_done(f->im_resource);
        }else if(operation==5){
            zwp_input_method_v2_send_deactivate(f->im_resource);
            zwp_input_method_v2_send_done(f->im_resource);
        }else if(operation==6){
            for(unsigned i=0;i<8;i++)if(f->role_servers[i].proxy)
                zwp_input_popup_surface_v2_send_text_input_rectangle(f->role_servers[i].proxy,5,6,7,8);
        }else if(operation==7){
            for(unsigned i=0;i<8;i++)if(f->owned_surfaces[i].surface &&
               wl_resource_get_version(f->owned_surfaces[i].surface)>=6)
                wl_surface_send_preferred_buffer_scale(f->owned_surfaces[i].surface,2);
        }else if(operation==8){
            if(f->role_order_failed)f->failed=1;
        }else if(operation!=0)f->failed=1;
        wl_display_flush_clients(f->server);
        int result=f->failed?-1:0;
        if(transfer(fd,&result,sizeof(result),1)!=0)wl_display_terminate(f->server);
        return 0;
    }
    if(command=='B'){
        struct slot_request request;
        if(transfer(fd,&request,sizeof(request),0)!=0){wl_display_terminate(f->server);return 0;}
        if(request.operation==0)f->slot_mode=1;
        else if(request.operation==1){
            struct held_slot *selected=NULL;
            for(unsigned i=0;i<8;i++)for(unsigned j=0;j<4;j++){
                struct held_slot *slot=&f->owned_surfaces[i].held[j];
                if(slot->buffer && wl_resource_get_id(slot->buffer)==request.buffer_id)
                    selected=slot;
            }
            if(!selected || !f->client)f->failed=1;
            else {
                wl_buffer_send_release(selected->buffer);
                clear_held_slot(selected);f->slot_releases++;
            }
        }else if(request.operation!=2)f->failed=1;
        wl_display_flush_clients(f->server);
        struct slot_observation result={f->slot_mode,f->slot_held,f->slot_commits,
            f->slot_detaches,f->slot_releases,f->failed};
        if(transfer(fd,&result,sizeof(result),1)!=0)wl_display_terminate(f->server);
        return 0;
    }
    /* Typed operations: G=surface ledger, W=wire, B=slots. S/E/N/L/Q
     * retain their original host_stats reply. Never reuse S for a new shape. */
    if(command=='J'){
        struct aged_request q;struct aged_observation out;
        if(transfer(fd,&q,sizeof(q),0)!=0){wl_display_terminate(f->server);return 0;}
        aged_checkpoint_server(f,&q,&out);
        if(transfer(fd,&out,sizeof(out),1)!=0)wl_display_terminate(f->server);
        return 0;
    }
    if(command=='G'){
        if(f->aged_server_cycles){
            struct surface_observation rejected=f->surface_ledger;
            rejected.signature=0x53555246U;rejected.payload_bytes=sizeof(rejected);
            rejected.alive=f->client!=NULL;rejected.failed=1;
            if(transfer(fd,&rejected,sizeof(rejected),1)!=0)wl_display_terminate(f->server);
            return 0;
        }
        f->surface_ledger.signature=0x53555246U;
        f->surface_ledger.payload_bytes=sizeof(f->surface_ledger);
        f->surface_ledger.alive=f->client!=NULL;
        if(f->failed)f->surface_ledger.failed=1;
        if(transfer(fd,&f->surface_ledger,sizeof(f->surface_ledger),1)!=0)wl_display_terminate(f->server);
        return 0;
    }
    if(command=='W'){
        struct owned_wire_observation observation={
            f->wire_requests,(uint64_t)f->stats.callback_created,f->client!=NULL,f->last_callback_id};
        if(transfer(fd,&observation,sizeof(observation),1)!=0)wl_display_terminate(f->server);
        return 0;
    }
    if(command=='E' && f->client && f->surface_resource &&
       (f->offered_capabilities & WL_SEAT_CAPABILITY_POINTER)){
        for(int i=0;i<16;i++)if(f->pointers[i]){
            struct wl_resource*p=f->pointers[i];uint32_t serial=++f->serial;
            wl_pointer_send_enter(p,serial,f->surface_resource,
                                  wl_fixed_from_int(7),wl_fixed_from_int(9));
            wl_pointer_send_motion(p,1,wl_fixed_from_int(11),wl_fixed_from_int(13));
            wl_pointer_send_button(p,serial,1,0x110,WL_POINTER_BUTTON_STATE_PRESSED);
            wl_pointer_send_axis(p,1,WL_POINTER_AXIS_VERTICAL_SCROLL,wl_fixed_from_int(1));
            if(wl_resource_get_version(p)>=5)wl_pointer_send_frame(p);
            wl_pointer_send_leave(p,serial,f->surface_resource);
        }
    }else if(command=='N' && f->client && f->seat_resource){
        f->offered_capabilities=0;
        wl_seat_send_capabilities(f->seat_resource,0);
    }else if(command=='L' && f->client){
        wl_client_destroy(f->client); /* destroy listener clears the exact slot */
    }else if(command=='Q')wl_display_terminate(f->server);
    wl_display_flush_clients(f->server);
    f->stats.surface_live=f->stats.pool_live=f->stats.buffer_live=0;
    if(f->client)wl_client_for_each_resource(f->client,count_resource,&f->stats);
    if(transfer(fd,&f->stats,sizeof(f->stats),1)!=0)wl_display_terminate(f->server);
    return 0;
}
static void*server_run(void*data){struct fixture*f=data;wl_display_run(f->server);return NULL;}
static int control(struct fixture*f,char command,struct host_stats*out){
    struct host_stats s;
    if(!f || !strchr("SENLQ",command) || !burst_ordinary_allowed(f))return -1;
    if(transfer(f->control[0],&command,1,1)||
       transfer(f->control[0],&s,sizeof(s),0))return -1;
    if(out)*out=s;
    return 0;
}
static void seat_caps(void*data,struct wl_seat*seat,uint32_t caps){
    struct fixture*f=data;(void)seat;f->capabilities=caps;
    if(f->hook)f->hook(f->hook_data,2);
}
static void seat_name(void*d,struct wl_seat*s,const char*n){(void)d;(void)s;(void)n;}
static const struct wl_seat_listener seat_listener={seat_caps,seat_name};
static void shm_format(void *data,struct wl_shm *shm,uint32_t format){
    struct fixture *f=data;(void)shm;
    if(format==WL_SHM_FORMAT_ARGB8888)f->shm_argb8888_observed=1;
}
static const struct wl_shm_listener shm_listener={shm_format};
static void im_activate_client(void*data,struct zwp_input_method_v2*im){
    struct fixture*f=data;(void)im;
    if(f->role_state.pending_transitions==UINT32_MAX){f->role_state.failed=1;return;}
    f->role_state.pending_active=1;f->role_state.pending_transitions++;
}
static void im_deactivate_client(void*data,struct zwp_input_method_v2*im){
    struct fixture*f=data;(void)im;
    if(f->role_state.pending_transitions==UINT32_MAX){f->role_state.failed=1;return;}
    f->role_state.pending_active=0;f->role_state.pending_transitions++;
}
static void im_done_client(void*data,struct zwp_input_method_v2*im){
    struct fixture*f=data;(void)im;
    struct role_state*s=&f->role_state;
    if(s->done_count==UINT64_MAX ||
       UINT64_MAX-s->epoch<s->pending_transitions){s->failed=1;return;}
    s->done_count++;
    if(s->pending_transitions){
        s->epoch+=s->pending_transitions;s->active=s->pending_active;
        s->request=0;s->pending_transitions=0;
    }
    if(f->hook)f->hook(f->hook_data,3);
}
static void im_surrounding_client(void*d,struct zwp_input_method_v2*i,const char*t,uint32_t c,uint32_t a){
    (void)d;(void)i;(void)t;(void)c;(void)a;
}
static void im_cause_client(void*d,struct zwp_input_method_v2*i,uint32_t c){(void)d;(void)i;(void)c;}
static void im_type_client(void*d,struct zwp_input_method_v2*i,uint32_t h,uint32_t p){(void)d;(void)i;(void)h;(void)p;}
static void im_unavailable_client(void*d,struct zwp_input_method_v2*i){
    struct fixture*f=d;(void)i;f->role_state.active=0;f->role_state.request=0;
}
static const struct zwp_input_method_v2_listener im_client_listener={
    .activate=im_activate_client,.deactivate=im_deactivate_client,
    .surrounding_text=im_surrounding_client,.text_change_cause=im_cause_client,
    .content_type=im_type_client,.done=im_done_client,.unavailable=im_unavailable_client
};
static void role_rectangle(void*data,struct zwp_input_popup_surface_v2*role,
                           int32_t x,int32_t y,int32_t w,int32_t h){
    struct role_client*slot=data;(void)x;(void)y;(void)w;(void)h;
    if(slot->proxy!=role){slot->fixture->role_state.failed=1;return;}
    slot->rectangles++;slot->fixture->role_state.role_callbacks++;
}
static const struct zwp_input_popup_surface_v2_listener role_client_listener={
    .text_input_rectangle=role_rectangle
};
static void host_surface_enter(void*d,struct wl_surface*s,struct wl_output*o){(void)d;(void)s;(void)o;}
static void host_surface_leave(void*d,struct wl_surface*s,struct wl_output*o){(void)d;(void)s;(void)o;}
static void host_surface_scale(void*d,struct wl_surface*s,int32_t scale){
    struct fixture*f=d;(void)s;(void)scale;f->role_state.host_surface_callbacks++;
}
static void host_surface_transform(void*d,struct wl_surface*s,uint32_t transform){(void)d;(void)s;(void)transform;}
static const struct wl_surface_listener host_surface_listener={
    .enter=host_surface_enter,.leave=host_surface_leave,
    .preferred_buffer_scale=host_surface_scale,.preferred_buffer_transform=host_surface_transform
};
static void registry_global(void*data,struct wl_registry*r,uint32_t id,
                            const char*name,uint32_t version){
    struct fixture*f=data;
    if(!strcmp(name,"wl_compositor")) {
        f->compositor=wl_registry_bind(r,id,&wl_compositor_interface,f->role_mode?6:4);
        if(!f->compositor)f->failed=1;
    } else if(!strcmp(name,"zwp_input_method_manager_v2")){
        f->im_manager=wl_registry_bind(r,id,&zwp_input_method_manager_v2_interface,1);
        if(!f->im_manager)f->failed=1;
    } else if(!strcmp(name,"wl_shm")){
        f->shm=wl_registry_bind(r,id,&wl_shm_interface,1);
        if(!f->shm || wl_shm_add_listener(f->shm,&shm_listener,f)!=0)f->failed=1;
    } else if(!strcmp(name,"wl_seat")){
        f->seat=wl_registry_bind(r,id,&wl_seat_interface,
                                 f->version<version?f->version:version);
        if(!f->seat || wl_seat_add_listener(f->seat,&seat_listener,f)!=0)f->failed=1;
    }
}
static void registry_remove(void*d,struct wl_registry*r,uint32_t id){(void)d;(void)r;(void)id;}
static const struct wl_registry_listener registry_listener={registry_global,registry_remove};
static void host_enter(void*d,struct wl_pointer*p,uint32_t serial,struct wl_surface*s,
                       wl_fixed_t x,wl_fixed_t y){
    struct fixture*f=d;(void)p;(void)serial;(void)s;(void)x;(void)y;
    f->host_events++;f->role_state.host_pointer_callbacks++;if(f->hook)f->hook(f->hook_data,1);
}
static void host_leave(void*d,struct wl_pointer*p,uint32_t serial,struct wl_surface*s){
    (void)d;(void)p;(void)serial;(void)s;
}
static void host_motion(void*d,struct wl_pointer*p,uint32_t t,wl_fixed_t x,wl_fixed_t y){
    (void)d;(void)p;(void)t;(void)x;(void)y;
}
static void host_button(void*d,struct wl_pointer*p,uint32_t s,uint32_t t,uint32_t b,uint32_t state){
    (void)d;(void)p;(void)s;(void)t;(void)b;(void)state;
}
static void host_axis(void*d,struct wl_pointer*p,uint32_t t,uint32_t a,wl_fixed_t v){
    (void)d;(void)p;(void)t;(void)a;(void)v;
}
static void host_frame(void*d,struct wl_pointer*p){(void)d;(void)p;}
static void host_source(void*d,struct wl_pointer*p,uint32_t s){(void)d;(void)p;(void)s;}
static void host_stop(void*d,struct wl_pointer*p,uint32_t t,uint32_t a){(void)d;(void)p;(void)t;(void)a;}
static void host_discrete(void*d,struct wl_pointer*p,uint32_t a,int32_t v){(void)d;(void)p;(void)a;(void)v;}
static const struct wl_pointer_listener host_pointer_listener={
    .enter=host_enter,.leave=host_leave,.motion=host_motion,.button=host_button,
    .axis=host_axis,.frame=host_frame,.axis_source=host_source,.axis_stop=host_stop,
    .axis_discrete=host_discrete
};
static void burst_settle_before_close(struct fixture *f){
    if(!f->burst.initialized)return;
    burst_lock(f);struct burst_observation *o=&f->burst.observation;
    /* No ordinary RPC, join or teardown may hide unresolved output failure. */
    if(f->burst.mode==GATE_MODE_OUTPUT) {
        if(f->burst.output.phase!=OUTPUT_VERIFIED)output_die("close before verified output");
        burst_unlock(f);
        return;
    }
    if(o->state==BURST_ARMED){o->state=BURST_CANCELLED;burst_signal(f);}
    if(o->state==BURST_ENTERED){
        if(o->release_count)burst_die("cleanup duplicate release");
        o->release_count=1;o->state=BURST_RELEASE_REQUESTED;burst_signal(f);
    }
    while(o->state==BURST_RELEASE_REQUESTED)burst_wait(f);
    int barrier=o->state==BURST_APPLIED;
    if(o->state!=BURST_UNUSED && o->state!=BURST_CANCELLED && !barrier)burst_die("cleanup gate state");
    burst_unlock(f);
    /* The later control response, not APPLIED, proves callback actual return. */
    if(barrier && control(f,'S',NULL))burst_die("cleanup callback-return barrier");
}

void guiyom_wayland_host_fixture_close(void*ptr){
    struct fixture*f=ptr;if(!f)return;
    burst_settle_before_close(f);
    /* Local destroy is valid both before and after transport loss. The fixture
     * never leaves host client proxies allocated across repeated cases. */
    for(unsigned i=0;i<8;i++)if(f->role_clients[i].proxy)
        wl_proxy_destroy((struct wl_proxy*)f->role_clients[i].proxy);
    if(f->im)wl_proxy_destroy((struct wl_proxy*)f->im);
    if(f->im_manager)wl_proxy_destroy((struct wl_proxy*)f->im_manager);
    if(f->foreign_surface){
        wl_proxy_destroy((struct wl_proxy*)f->foreign_surface);f->foreign_surface=NULL;
        if(f->foreign_close)f->foreign_close->proxy_destroyed=1;
    }
    if(f->pointer)wl_proxy_destroy((struct wl_proxy*)f->pointer);
    if(f->surface)wl_proxy_destroy((struct wl_proxy*)f->surface);
    if(f->seat)wl_proxy_destroy((struct wl_proxy*)f->seat);
    if(f->compositor)wl_proxy_destroy((struct wl_proxy*)f->compositor);
    if(f->shm)wl_proxy_destroy((struct wl_proxy*)f->shm);
    if(f->registry)wl_proxy_destroy((struct wl_proxy*)f->registry);
    if(f->role_queue)wl_event_queue_destroy(f->role_queue);
    if(f->display){
        wl_display_disconnect(f->display);
        if(f->foreign_close && f->foreign_close->proxy_destroyed)f->foreign_close->display_disconnected=1;
    }
    if(f->thread_started){
        if(control(f,'Q',NULL)!=0)shutdown(f->control[0],SHUT_RDWR);
        /* Endpoint shutdown makes the server's source terminate on EOF.
         * The supervising process still owns the final fail-stop deadline. */
        int joined=pthread_join(f->thread,NULL);
        if(joined!=0){
            /* The server may still own every shared object. Never free or retry
             * through an unproven join boundary, including checked close. */
            fputs("FAIL host fixture server thread join\n",stderr);fflush(stderr);
            _Exit(87);
        }
        if(f->foreign_close && f->foreign_close->display_disconnected)f->foreign_close->server_joined=1;
    }
    /* Our custom source is not display-owned. Remove it after dispatch returns,
     * including source-created/thread-create-failed partial initialization. */
    if(f->source){wl_event_source_remove(f->source);f->source=NULL;}
    if(f->protocol_logger){wl_protocol_logger_destroy(f->protocol_logger);f->protocol_logger=NULL;}
    if(f->server){wl_display_destroy_clients(f->server);wl_display_destroy(f->server);}
    if(f->control[0]>=0)close(f->control[0]);
    if(f->control[1]>=0)close(f->control[1]);
    if(f->burst.initialized){
        if(pthread_cond_destroy(&f->burst.condition))burst_die("condition destruction after join");
        if(pthread_mutex_destroy(&f->burst.mutex))burst_die("mutex destruction after join");
        f->burst.initialized=0;
    }
    free(f);
}
static void*host_fixture_open(int version,int pointer_capability,int role_mode,int selected_queue){
    struct fixture*f=calloc(1,sizeof(*f));int wire[2]={-1,-1};
    if(!f)return NULL;
    burst_init(f);
    f->control[0]=f->control[1]=-1;f->version=(uint32_t)version;f->role_mode=role_mode;
    f->offered_capabilities=pointer_capability?WL_SEAT_CAPABILITY_POINTER:0;
    f->pointer_ever=pointer_capability!=0;
    f->server=wl_display_create();if(!f->server)goto fail;
    if(wl_display_init_shm(f->server)!=0)goto fail;
    if(role_mode){
        f->im_global=wl_global_create(f->server,&zwp_input_method_manager_v2_interface,1,f,bind_im);
        f->protocol_logger=wl_display_add_protocol_logger(f->server,log_protocol,f);
        if(!f->im_global || !f->protocol_logger)goto fail;
    }
    f->seat_global=wl_global_create(f->server,&wl_seat_interface,
        wl_seat_interface.version<10?wl_seat_interface.version:10,f,bind_seat);
    f->compositor_global=wl_global_create(f->server,&wl_compositor_interface,role_mode?6:4,f,bind_compositor);
    if(!f->seat_global||!f->compositor_global||socketpair(AF_UNIX,SOCK_STREAM,0,wire)||
       socketpair(AF_UNIX,SOCK_STREAM,0,f->control))goto fail;
    f->client=wl_client_create(f->server,wire[0]);if(!f->client)goto fail;wire[0]=-1;
    f->client_destroyed.notify=client_gone;
    wl_client_add_destroy_listener(f->client,&f->client_destroyed);
    f->resource_created.notify=resource_created;
    wl_client_add_resource_created_listener(f->client,&f->resource_created);
    f->source=wl_event_loop_add_fd(wl_display_get_event_loop(f->server),
        f->control[1],WL_EVENT_READABLE,server_control,f);if(!f->source)goto fail;
    if(pthread_create(&f->thread,NULL,server_run,f))goto fail;
    f->thread_started=1;
    {
        int fd=wire[1];wire[1]=-1; /* connect_to_fd consumes even on failure */
        f->display=wl_display_connect_to_fd(fd);
    }
    if(!f->display)goto fail;
    if(selected_queue){f->role_queue=wl_display_create_queue(f->display);if(!f->role_queue)goto fail;}
    f->registry=wl_display_get_registry(f->display);
    if(!f->registry || wl_registry_add_listener(f->registry,&registry_listener,f)!=0)goto fail;
    if(wl_display_roundtrip(f->display)<0||wl_display_roundtrip(f->display)<0||
       f->failed||!f->seat||!f->compositor||!f->shm)goto fail;
    f->surface=wl_compositor_create_surface(f->compositor);
    if(!f->surface)goto fail;
    wl_surface_set_user_data(f->surface,(void*)(uintptr_t)1);
    if(role_mode){
        if(!f->im_manager || wl_surface_add_listener(f->surface,&host_surface_listener,f)!=0)goto fail;
        f->im=zwp_input_method_manager_v2_get_input_method(f->im_manager,f->seat);
        if(!f->im || zwp_input_method_v2_add_listener(f->im,&im_client_listener,f)!=0)goto fail;
    }
    if(pointer_capability){
        f->pointer=wl_seat_get_pointer(f->seat);
        if(!f->pointer)goto fail;
        if(wl_pointer_add_listener(f->pointer,&host_pointer_listener,f)!=0)goto fail;
    }
    if(wl_display_roundtrip(f->display)<0)goto fail;
    return f;
fail:
    if(wire[0]>=0)close(wire[0]);
    if(wire[1]>=0)close(wire[1]);
    guiyom_wayland_host_fixture_close(f);return NULL;
}
void*guiyom_wayland_host_fixture_open(int version,int pointer_capability){
    return host_fixture_open(version,pointer_capability,0,0);
}
void*guiyom_wayland_role_fixture_open(int selected_queue){
    return host_fixture_open(7,1,1,selected_queue);
}
void*guiyom_wayland_content_fixture_shm(void*data){
    struct fixture *f=data;return f?f->shm:NULL;
}
int guiyom_wayland_content_fixture_format_observed(void*data){
    struct fixture *f=data;return f?f->shm_argb8888_observed:0;
}
int guiyom_wayland_content_fixture_control(void*data,const struct content_request *request,
                                          struct content_observation *out){
    if(!burst_ordinary_allowed((struct fixture*)data))return -1;
    struct fixture *f=data;char command='C';
    if(!f || !request || !out)return -1;
    memset(out,0,sizeof(*out));
    if(transfer(f->control[0],&command,1,1) ||
       transfer(f->control[0],(void*)request,sizeof(*request),1) ||
       transfer(f->control[0],out,sizeof(*out),0))return -1;
    return out->signature==0x434f4e54U && out->payload_bytes==sizeof(*out) && !out->failed?0:-1;
}
uint32_t guiyom_wayland_content_fixture_surface_id(void*surface){
    return surface?wl_proxy_get_id(surface):0;
}
void*guiyom_wayland_role_fixture_compositor(void*data){return ((struct fixture*)data)->compositor;}
void*guiyom_wayland_role_fixture_queue(void*data){return ((struct fixture*)data)->role_queue;}
int guiyom_wayland_role_fixture_control(void*data,int operation){
    if(!burst_ordinary_allowed((struct fixture*)data))return -1;
    struct fixture*f=data;char command='I';int result=-1;
    if(!f || transfer(f->control[0],&command,1,1) ||
       transfer(f->control[0],&operation,sizeof(operation),1) ||
       transfer(f->control[0],&result,sizeof(result),0))return -1;
    return result;
}
int guiyom_wayland_role_fixture_snapshot(void*data,struct role_state*out){
    struct fixture*f=data;if(!f || !out)return -1;*out=f->role_state;return 0;
}
int guiyom_wayland_role_fixture_request(void*data){
    struct fixture*f=data;
    if(!f || !f->role_state.active || f->next_request==UINT64_MAX)return -1;
    f->role_state.request=++f->next_request;return 0;
}
int guiyom_wayland_role_fixture_current(void*data,uint64_t epoch,uint64_t request){
    struct fixture*f=data;
    if(!f || f->role_state.failed)return 2;
    if(!f->role_state.active || f->role_state.epoch!=epoch ||
       !request || f->role_state.request!=request)return 1;
    return f->role_state.client_roles?2:0;
}
int guiyom_wayland_content_fixture_current(void*data,uint64_t epoch,uint64_t request,void*surface){
    struct fixture*f=data;
    if(!f || f->role_state.failed)return 2;
    if(!f->role_state.active || f->role_state.epoch!=epoch || !request ||
       f->role_state.request!=request)return 1;
    if(!f->role_state.client_roles)return 0;
    if(!surface || f->role_state.client_roles!=1)return 2;
    uint32_t id=wl_proxy_get_id(surface);
    for(unsigned i=0;i<8;i++)if(f->role_clients[i].proxy &&
        f->role_clients[i].surface_id==id && f->role_clients[i].epoch==epoch &&
        f->role_clients[i].request==request)return 0;
    return 2;
}
int guiyom_wayland_role_fixture_dispatch_selected(void*data,int pending_only){
    if(!burst_ordinary_allowed((struct fixture*)data))return -1;
    struct fixture*f=data;
    if(!f || !f->display)return -1;
    if(!f->role_queue)return pending_only?wl_display_dispatch_pending(f->display):
        wl_display_roundtrip(f->display);
    return pending_only?wl_display_dispatch_queue_pending(f->display,f->role_queue):
        wl_display_roundtrip_queue(f->display,f->role_queue);
}
int guiyom_wayland_role_fixture_assign(void*data,void*surface,void*queue,
                                      uint64_t epoch,uint64_t request,
                                      void**cookie,int fault){
    struct fixture*f=data;
    if(!cookie)return 1;
    *cookie=NULL;
    if(guiyom_wayland_role_fixture_current(f,epoch,request)!=0 ||
       !surface || queue!=f->role_queue)return 1;
    if(fault==1)return 3;
    for(unsigned i=0;i<8;i++)if(!f->role_clients[i].issued){
        struct role_client*slot=&f->role_clients[i];
        struct zwp_input_method_v2*wrapper=wl_proxy_create_wrapper(f->im);
        if(!wrapper)return 3;
        wl_proxy_set_queue((struct wl_proxy*)wrapper,queue);
        slot->proxy=zwp_input_method_v2_get_input_popup_surface(wrapper,surface);
        wl_proxy_wrapper_destroy(wrapper);
        if(!slot->proxy)return 3;
        slot->fixture=f;slot->issued=1;*cookie=slot;f->role_state.client_roles++;
        slot->surface_id=wl_proxy_get_id(surface);slot->epoch=epoch;slot->request=request;
        slot->role_id=wl_proxy_get_id((struct wl_proxy*)slot->proxy);
        if(fault==2 || zwp_input_popup_surface_v2_add_listener(slot->proxy,&role_client_listener,slot)!=0)return 2;
        return fault==3?2:0;
    }
    return 3;
}
int guiyom_wayland_role_fixture_retire(void*cookie,int terminal){
    struct role_client*slot=cookie;
    if(!slot || !slot->proxy || !slot->fixture->role_state.client_roles)return -1;
    if(terminal)wl_proxy_destroy((struct wl_proxy*)slot->proxy);
    else zwp_input_popup_surface_v2_destroy(slot->proxy);
    slot->proxy=NULL;slot->fixture->role_state.client_roles--;return 0;
}
/* Return 1 is an exact known rejection with history unchanged; -1 is ambiguous
 * transport/receipt failure and the fixture caller must contain, never retry. */
int guiyom_wayland_aged_checkpoint(void*data,uint64_t epoch,uint64_t request,
    uint32_t id,uint32_t instance,uint64_t cycle,struct aged_observation*out){
    struct fixture*f=data;struct role_client*slot=NULL;unsigned issued=0;
    if(!f || !out)return -1;
    memset(out,0,sizeof(*out));
    if(f->role_state.failed || !f->role_state.active || f->role_state.epoch!=epoch ||
       f->role_state.request!=request || f->role_state.client_roles ||
       f->aged_client_cycles==UINT64_MAX || cycle!=f->aged_client_cycles+1)return 1;
    for(unsigned i=0;i<8;i++)if(f->role_clients[i].issued){
        issued++;slot=&f->role_clients[i];
    }
    if(issued!=1 || slot->proxy || slot->epoch!=epoch || slot->request!=request ||
       slot->surface_id!=id)return 1;
    struct aged_request q={.cycle=cycle,.epoch=epoch,.request=request,
        .signature=0x41474551U,.payload_bytes=sizeof(q),
        .host_id=wl_proxy_get_id((struct wl_proxy*)f->surface),.role_id=slot->role_id,
        .surface_id=id,.instance=instance};
    char command='J';
    if(transfer(f->control[0],&command,1,1) || transfer(f->control[0],&q,sizeof(q),1) ||
       transfer(f->control[0],out,sizeof(*out),0))return -1;
    if(out->signature!=0x41474552U || out->payload_bytes!=sizeof(*out) ||
       memcmp(&out->echoed,&q,sizeof(q)))return -1;
    if(out->failed){
        if(out->consumed || out->cycles!=f->aged_client_cycles ||
           out->objects!=f->aged_client_objects)return -1;
        return 1;
    }
    if(out->consumed!=1 || out->cycles!=cycle || out->last_request!=request ||
       out->last_instance!=instance || out->objects<=f->aged_client_objects ||
       out->objects-f->aged_client_objects<2 || out->objects-f->aged_client_objects>4)return -1;
    f->aged_client_cycles=out->cycles;f->aged_client_objects=out->objects;
    /* Exact proxy destroy and caller target/Action return have already ended
     * listener/cookie use. This frees only verified test history, no proxy. */
    memset(slot,0,sizeof(*slot));return 0;
}
/* Exact server request evidence, never infer a destructor from disconnect. */
int guiyom_wayland_role_fixture_verify(void*data,int expected_surfaces,int expected_roles){
    if(!burst_ordinary_allowed((struct fixture*)data))return -1;
    struct fixture*f=data;struct surface_observation out;char command='G';
    if(!f || f->aged_client_cycles)return -1;
    unsigned surfaces=0,roles=0;
    if(transfer(f->control[0],&command,1,1) || transfer(f->control[0],&out,sizeof(out),0) ||
       out.signature!=0x53555246U || out.payload_bytes!=sizeof(out) ||
       !out.alive || out.failed || out.count>32)return -1;
    for(unsigned i=0;i<out.count;i++){
        struct surface_entry*e=&out.entries[i];
        if(e->commits || e->gone_after_disconnect)return -1;
        if(e->kind==1 && e->id==wl_proxy_get_id((struct wl_proxy*)f->surface)){
            if(e->destroy_requests || e->gone)return -1;
        }else if(e->kind==1 || e->kind==7){
            if(e->destroy_requests!=1 || e->gone!=1 || !e->destroy_order)return -1;
            if(e->kind==1)surfaces++;else roles++;
        }else return -1;
    }
    unsigned matched[32]={0};
    for(unsigned i=0;i<8;i++)if(f->role_clients[i].issued){
        uint32_t role_order=0,surface_order=0;
        for(unsigned j=0;j<out.count;j++){
            if(!matched[j] && !role_order && out.entries[j].kind==7 &&
               out.entries[j].id==f->role_clients[i].role_id){
                role_order=out.entries[j].destroy_order;matched[j]=1;
            }
            if(!matched[j] && !surface_order && out.entries[j].kind==1 &&
               out.entries[j].id==f->role_clients[i].surface_id){
                surface_order=out.entries[j].destroy_order;matched[j]=1;
            }
        }
        if(!role_order || role_order>=surface_order)return -1;
    }
    return surfaces==(unsigned)expected_surfaces && roles==(unsigned)expected_roles?0:-1;
}
void*guiyom_wayland_role_fixture_proxy(void*cookie){
    struct role_client*slot=cookie;return slot?slot->proxy:NULL;
}
int guiyom_wayland_role_fixture_terminal_verify(void*data){
    if(!burst_ordinary_allowed((struct fixture*)data))return -1;
    struct fixture*f=data;struct surface_observation out;char command='G';
    unsigned surfaces=0,roles=0;
    if(transfer(f->control[0],&command,1,1) || transfer(f->control[0],&out,sizeof(out),0) ||
       out.signature!=0x53555246U || out.payload_bytes!=sizeof(out) ||
       !out.alive || out.failed || out.count>32)return -1;
    for(unsigned i=0;i<out.count;i++){
        struct surface_entry*e=&out.entries[i];
        if(e->commits || e->destroy_requests || e->gone)return -1;
        if(e->kind==1)surfaces++;else if(e->kind==7)roles++;else return -1;
    }
    return surfaces==2 && roles==1?0:-1;
}
/* Host issuer boundary probe, separate from Guiyom Resource lifecycle proof. */
int guiyom_wayland_role_fixture_exhaustion(void){
    for(int scenario=0;scenario<3;scenario++){
        struct fixture*f=guiyom_wayland_role_fixture_open(0);
        if(!f)return -1;
        if(guiyom_wayland_role_fixture_control(f,1) ||
           guiyom_wayland_role_fixture_control(f,2) ||
           wl_display_roundtrip(f->display)<0 ||
           guiyom_wayland_role_fixture_request(f))return -1;
        uint64_t request=f->role_state.request;
        if(scenario==0){
            f->next_request=UINT64_MAX;
            if(guiyom_wayland_role_fixture_request(f)!=-1 ||
               f->role_state.request!=request || f->next_request!=UINT64_MAX)return -1;
        }else{
            if(scenario==1)f->role_state.epoch=UINT64_MAX;
            else f->role_state.done_count=UINT64_MAX;
            uint64_t epoch=f->role_state.epoch,done=f->role_state.done_count;
            if(guiyom_wayland_role_fixture_control(f,5) ||
               wl_display_roundtrip(f->display)<0 || !f->role_state.failed ||
               f->role_state.epoch!=epoch || f->role_state.done_count!=done ||
               f->role_state.request!=request ||
               guiyom_wayland_role_fixture_current(f,epoch,request)!=2)return -1;
        }
        guiyom_wayland_host_fixture_close(f);
    }
    return 0;
}
/* Fresh server-only connection for an isolated owned-backend probe.
 * On success the caller exclusively owns fd and transfers it once through
 * WAYLAND_SOCKET. This fixture never connects or closes that transferred fd. */
void *guiyom_wayland_owned_fixture_open(int shell_available,int *fd){
    struct fixture *f;
    int wire[2]={-1,-1};
    if(!fd)return NULL;
    *fd=-1;
    f=calloc(1,sizeof(*f));if(!f)return NULL;
    burst_init(f);
    f->control[0]=f->control[1]=-1;
    f->owned_mode=shell_available==2?2:1;f->version=7;
    f->offered_capabilities=WL_SEAT_CAPABILITY_POINTER;f->pointer_ever=1;
    f->server=wl_display_create();if(!f->server)goto fail;
    f->protocol_logger=wl_display_add_protocol_logger(f->server,log_protocol,f);
    if(!f->protocol_logger)goto fail;
    if(wl_display_init_shm(f->server)!=0)goto fail;
    f->seat_global=wl_global_create(f->server,&wl_seat_interface,7,f,bind_seat);
    f->compositor_global=wl_global_create(f->server,&wl_compositor_interface,4,f,bind_compositor);
    if(!f->seat_global || !f->compositor_global)goto fail;
    if(shell_available && !wl_global_create(f->server,&xdg_wm_base_interface,1,f,bind_wm))
        goto fail;
    if(shell_available==2 &&
       (!wl_global_create(f->server,&wp_viewporter_interface,1,f,bind_viewporter) ||
        !wl_global_create(f->server,&wp_fractional_scale_manager_v1_interface,1,f,bind_fractional) ||
        !wl_global_create(f->server,&zxdg_decoration_manager_v1_interface,1,f,bind_decoration)))goto fail;
    if(socketpair(AF_UNIX,SOCK_STREAM,0,wire) ||
       socketpair(AF_UNIX,SOCK_STREAM,0,f->control))goto fail;
    f->client=wl_client_create(f->server,wire[0]);if(!f->client)goto fail;
    wire[0]=-1; /* wl_client_create consumes only on success */
    f->client_destroyed.notify=client_gone;
    wl_client_add_destroy_listener(f->client,&f->client_destroyed);
    f->resource_created.notify=resource_created;
    wl_client_add_resource_created_listener(f->client,&f->resource_created);
    f->source=wl_event_loop_add_fd(wl_display_get_event_loop(f->server),
        f->control[1],WL_EVENT_READABLE,server_control,f);
    if(!f->source)goto fail;
    if(pthread_create(&f->thread,NULL,server_run,f))goto fail;
    f->thread_started=1;
    *fd=wire[1];wire[1]=-1;
    return f;
fail:
    if(wire[0]>=0)close(wire[0]);
    if(wire[1]>=0)close(wire[1]);
    guiyom_wayland_host_fixture_close(f);
    return NULL;
}
int guiyom_wayland_owned_surface_ledger(void*data,struct surface_observation*out){
    if(!burst_ordinary_allowed((struct fixture*)data))return -1;
    struct fixture*f=data;char command='G';
    if(!f || !out)return -1;
    return transfer(f->control[0],&command,1,1) ||
        transfer(f->control[0],out,sizeof(*out),0) ? -1:0;
}
int guiyom_wayland_owned_fixture_wire(void *data,struct owned_wire_observation *out){
    if(!burst_ordinary_allowed((struct fixture*)data))return -1;
    struct fixture *f=data;char command='W';
    if(!f || !out)return -1;
    return transfer(f->control[0],&command,1,1) ||
           transfer(f->control[0],out,sizeof(*out),0) ? -1:0;
}
/* Server FIFO barrier after owned task/source quiescence, without dispatching
 * any client callback. Test-only sync traffic precedes the wire watermark. */
int guiyom_wayland_owned_fixture_barrier(void *data,void *display_ptr,
                                        struct owned_wire_observation *out){
    if(!burst_ordinary_allowed((struct fixture*)data))return -1;
    struct fixture *f=data;
    struct wl_display *display=display_ptr;
    struct wl_callback *callback;
    struct owned_wire_observation before;
    int result=-1;
    if(!f || !display || guiyom_wayland_owned_fixture_wire(f,&before)!=0 ||
       !before.client_alive)return -1;
    callback=wl_display_sync(display);if(!callback)return -1;
    if(wl_display_flush(display)<0)goto done;
    for(unsigned i=0;i<1000;i++){
        if(guiyom_wayland_owned_fixture_wire(f,out)!=0)goto done;
        if(out->callbacks>before.callbacks &&
           out->last_callback_id==wl_proxy_get_id((struct wl_proxy*)callback)){result=0;break;}
        struct timespec pause={0,1000000};nanosleep(&pause,NULL);
    }
done:
    wl_proxy_destroy((struct wl_proxy*)callback);
    return result;
}
void*guiyom_wayland_host_fixture_display(void*p){return ((struct fixture*)p)->display;}
void*guiyom_wayland_host_fixture_seat(void*p){return ((struct fixture*)p)->seat;}
void*guiyom_wayland_host_fixture_surface(void*p){return ((struct fixture*)p)->surface;}
int guiyom_wayland_host_fixture_capability(void*p){
    return (((struct fixture*)p)->capabilities&WL_SEAT_CAPABILITY_POINTER)!=0;
}
int guiyom_wayland_host_fixture_sync(void*p){if(!burst_ordinary_allowed(p))return -1;return wl_display_roundtrip(((struct fixture*)p)->display);}
int guiyom_wayland_host_fixture_command(void*p,int command,struct host_stats*s){
    return control(p,(char)command,s);
}
int guiyom_wayland_host_fixture_events(void*p){return ((struct fixture*)p)->host_events;}
void guiyom_wayland_host_fixture_hook(void*p,void(*hook)(void*,int),void*data){
    struct fixture*f=p;f->hook=hook;f->hook_data=data;
}
int guiyom_wayland_host_fixture_ready(int fd,int timeout_ms){
    struct pollfd p={fd,POLLIN,0};
    int result=poll(&p,1,timeout_ms);
    return result>0 && (p.revents&POLLIN)?1:result<0?-1:0;
}


/* Test-only support discriminator, not a production capability API. A refusal
 * on a supported ABI remains a failure; do not infer support from bad proxies. */
int guiyom_wayland_host_fixture_abi_supported(void) {
#if WAYLAND_VERSION_MAJOR > 1 || \
    (WAYLAND_VERSION_MAJOR == 1 && WAYLAND_VERSION_MINOR >= 23)
    return 1;
#else
    return 0;
#endif
}


/* Fixture-only process observation, taken after warm-up and after repetition.
 * No /dev/fd assumption (FreeBSD may expose only standard descriptors there).
 * Refuse unbounded/inordinate limits rather than truncate the observation. */
int guiyom_wayland_host_fixture_fd_count(void) {
    struct rlimit limit;
    int count=0;
    if(getrlimit(RLIMIT_NOFILE,&limit)!=0 || limit.rlim_cur>4194304) return -1;
    for(int fd=0;fd<(int)limit.rlim_cur;fd++) {
        if(fcntl(fd,F_GETFD)>=0) count++;
        else if(errno!=EBADF) return -1;
    }
    return count;
}


/* Ownership transfers to the Ada disposal oracle only on success. No content
 * is attached/committed; production disposal owns the transferred fields. */
struct disposal_objects {
    void *surface,*pool,*buffer,*address;
    int fd,size;
};
int guiyom_wayland_host_fixture_allocate_disposal(void *data,struct disposal_objects *out,
                                                  int minimum_fd){
    struct fixture *f=data;char path[4096];const char *tmp=getenv("TMPDIR");
    memset(out,0,sizeof(*out));out->fd=-1;out->size=64;
    if(!tmp || snprintf(path,sizeof(path),"%s/disposal-XXXXXX",tmp)>=(int)sizeof(path))return -1;
    out->fd=mkstemp(path);if(out->fd<0)return -1;
    if(unlink(path)!=0)goto fail;
    if(minimum_fd>0){
        int old=out->fd,replacement=fcntl(old,F_DUPFD_CLOEXEC,minimum_fd);
        if(replacement<0)goto fail;
        out->fd=replacement;
        if(close(old)!=0)return -1; /* fixture fail-stop, not claimed reclamation */
    }
    if(ftruncate(out->fd,out->size)!=0)goto fail;
    out->address=mmap(NULL,(size_t)out->size,PROT_READ|PROT_WRITE,MAP_SHARED,out->fd,0);
    if(out->address==MAP_FAILED){out->address=NULL;goto fail;}
    memset(out->address,0x5a,(size_t)out->size);
    out->surface=wl_compositor_create_surface(f->compositor);
    if(!out->surface)goto fail;
    out->pool=wl_shm_create_pool(f->shm,out->fd,out->size);
    if(!out->pool)goto fail;
    out->buffer=wl_shm_pool_create_buffer(out->pool,0,4,4,16,WL_SHM_FORMAT_ARGB8888);
    if(!out->buffer)goto fail;
    return 0;
fail:
    if(out->buffer)wl_buffer_destroy(out->buffer);
    if(out->pool)wl_shm_pool_destroy(out->pool);
    if(out->surface)wl_surface_destroy(out->surface);
    if(out->address && munmap(out->address,(size_t)out->size)!=0)return -1;
    if(out->fd>=0 && close(out->fd)!=0)return -1;
    memset(out,0,sizeof(*out));out->fd=-1;return -1;
}
int guiyom_wayland_owned_fixture_allocate_disposal(void *compositor,void *shm,
                                                    struct disposal_objects *out){
    struct fixture owner;
    memset(&owner,0,sizeof(owner));
    owner.compositor=compositor;owner.shm=shm;
    return guiyom_wayland_host_fixture_allocate_disposal(&owner,out,0);
}
/* Server-side FIFO barrier without resuming the stopped client dispatcher.
 * A newly-created sync callback proves all preceding requests were processed.
 * The host owns and locally retires this probe callback; no listener is called. */
int guiyom_wayland_host_fixture_flush_barrier(void *data,struct host_stats *out){
    if(!burst_ordinary_allowed((struct fixture*)data))return -1;
    struct fixture *f=data;struct host_stats before,now;struct wl_callback *sync;
    if(control(f,'S',&before)!=0)return -1;
    sync=wl_display_sync(f->display);if(!sync)return -1;
    if(wl_display_flush(f->display)<0){wl_proxy_destroy((struct wl_proxy*)sync);return -1;}
    for(int i=0;i<1024;i++){
        if(control(f,'S',&now)!=0){wl_proxy_destroy((struct wl_proxy*)sync);return -1;}
        if(now.callback_created>before.callback_created){
            wl_proxy_destroy((struct wl_proxy*)sync);*out=now;return 0;
        }
    }
    wl_proxy_destroy((struct wl_proxy*)sync);return -1;
}
int guiyom_wayland_host_fixture_invalidate_fd(int fd){
    return close(fd);
}
int guiyom_wayland_host_fixture_sentinel(int expected){
    int fd=open("/dev/null",O_RDONLY|O_CLOEXEC),reused;
    if(fd<0)return -1;
    if(fd==expected)return fd;
    /* Cleanup may have freed a lower fd. Duplicate without replacing anything;
     * an occupied expected number refuses instead of overwriting its owner. */
    reused=fcntl(fd,F_DUPFD_CLOEXEC,expected);
    if(close(fd)!=0){if(reused>=0)close(reused);return -1;}
    if(reused!=expected){
        fprintf(stderr,"fixture sentinel mismatch expected=%d opened=%d duplicated=%d\n",
                expected,fd,reused);
        if(reused>=0)close(reused);
        return -1;
    }
    return reused;
}
int guiyom_wayland_host_fixture_fd_alive(int fd){
    return fcntl(fd,F_GETFD)>=0;
}
/* Owned-disconnected oracle only. libwayland requires local proxy allocations
 * destroyed BEFORE disconnect. Keep stale values solely in the adopted test
 * record; later production abandonment must not dereference/free them again. */
void guiyom_wayland_host_fixture_disconnect(void *data,const struct disposal_objects *owned){
    struct fixture *f=data;
    wl_proxy_destroy(owned->buffer);wl_proxy_destroy(owned->pool);
    wl_proxy_destroy(owned->surface);
    if(f->pointer)wl_proxy_destroy((struct wl_proxy*)f->pointer);
    if(f->surface)wl_proxy_destroy((struct wl_proxy*)f->surface);
    if(f->seat)wl_proxy_destroy((struct wl_proxy*)f->seat);
    if(f->compositor)wl_proxy_destroy((struct wl_proxy*)f->compositor);
    if(f->shm)wl_proxy_destroy((struct wl_proxy*)f->shm);
    if(f->registry)wl_proxy_destroy((struct wl_proxy*)f->registry);
    wl_display_disconnect(f->display);f->display=NULL;
    f->pointer=NULL;f->surface=NULL;f->seat=NULL;f->compositor=NULL;
    f->shm=NULL;f->registry=NULL;
}

int guiyom_wayland_host_fixture_mapping_alive(void *address,int size){
#ifdef __FreeBSD__
    char state;
#else
    unsigned char state;
#endif
    long page=sysconf(_SC_PAGESIZE);
    size_t pages;
    int mapped=0,unmapped=0;
    uintptr_t base=(uintptr_t)address;
    if(size<=0 || page<=0 || base%(uintptr_t)page!=0)return -1;
    pages=((size_t)size-1)/(size_t)page+1;
    /* Fixture-only bounded observation. mincore writes one byte PER PAGE;
     * a one-byte result is safe only for these single-page calls. */
    if(pages>4096 || base>UINTPTR_MAX-(pages-1)*(size_t)page)return -1;
    for(size_t i=0;i<pages;i++){
        if(mincore((void*)(base+i*(size_t)page),1,&state)==0)mapped=1;
        else if(errno==ENOMEM)unmapped=1;
        else return -1;
    }
    /* Partial unmapping is not successful complete reclamation. */
    if(mapped && unmapped)return -1;
    return mapped?1:0;
}

/* Isolated regression for the observation helper, not Guiyom mapping ownership. */
int guiyom_wayland_host_fixture_mapping_probe(void){
    long page=sysconf(_SC_PAGESIZE);
    char *base;
    if(page<=0 || page>1048576)return -1;
    base=mmap(NULL,(size_t)page*3,PROT_READ|PROT_WRITE,
              MAP_PRIVATE|MAP_ANON,-1,0);
    if(base==MAP_FAILED)return -1;
    if(guiyom_wayland_host_fixture_mapping_alive(base,(int)page*3)!=1)return -1;
    if(guiyom_wayland_host_fixture_mapping_alive(base+1,(int)page)!=-1)return -1;
    if(guiyom_wayland_host_fixture_mapping_alive(base,0)!=-1)return -1;
    if(munmap(base+page,(size_t)page)!=0)return -1;
    if(guiyom_wayland_host_fixture_mapping_alive(base,(int)page*3)!=-1)return -1;
    if(munmap(base,(size_t)page)!=0)return -1;
    if(munmap(base+page*2,(size_t)page)!=0)return -1;
    return guiyom_wayland_host_fixture_mapping_alive(base,(int)page*3)==0?0:-1;
}

int guiyom_wayland_host_fixture_bad_fd_errno(void){return EBADF;}


int guiyom_wayland_slot_fixture_control(void *ptr,int operation,
                                       uint32_t buffer_id,
                                       struct slot_observation *result) {
    if(!burst_ordinary_allowed((struct fixture*)ptr))return -1;
    struct fixture *f=ptr;
    struct slot_request request={operation,buffer_id};
    char command='B';
    if(!f || !result)return -1;
    return transfer(f->control[0],&command,1,1) ||
           transfer(f->control[0],&request,sizeof(request),1) ||
           transfer(f->control[0],result,sizeof(*result),0) ? -1 : 0;
}
uint32_t guiyom_wayland_slot_fixture_proxy_id(void *proxy) {
    return proxy ? wl_proxy_get_id(proxy) : 0;
}
int guiyom_wayland_slot_fixture_dispatch(void *ptr) {
    if(!burst_ordinary_allowed((struct fixture*)ptr))return -1;
    struct fixture *f=ptr;
    if(!f || !f->display)return -1;
    return wl_display_dispatch(f->display);
}
int guiyom_wayland_slot_fixture_display_fd(void *ptr) {
    struct fixture *f=ptr;
    return f && f->display ? wl_display_get_fd(f->display) : -1;
}

int guiyom_wayland_slot_fixture_allocate(void *ptr,void *surface,
                                       struct disposal_objects *out) {
    int result=guiyom_wayland_host_fixture_allocate_disposal(ptr,out,0);
    if(result!=0)return result;
    if(surface){
        wl_surface_destroy(out->surface);
        out->surface=surface; /* Borrowed alias; only first allocation owns it. */
    }
    return 0;
}

int guiyom_wayland_menu_fixture_control(void *ptr,const struct menu_request *request,
                                      struct menu_observation *result) {
    if(!burst_ordinary_allowed((struct fixture*)ptr))return -1;
    struct fixture *f=ptr;char command='M';
    if(!f || !request || !result)return -1;
    memset(result,0,sizeof(*result));
    if(transfer(f->control[0],&command,1,1) ||
       transfer(f->control[0],(void*)request,sizeof(*request),1) ||
       transfer(f->control[0],result,sizeof(*result),0))return -1;
    return result->signature==0x4d4e5552U && result->version==1 &&
           result->payload_bytes==sizeof(*result) && !result->failed ? 0 : -1;
}

/* Guard ownership stays with the test caller, beyond fixture disconnect/join. */
static int foreign_guard_valid(void *address,size_t bytes){
    long page=sysconf(_SC_PAGESIZE);unsigned char residency=0;
    if(page<=0 || !address || bytes!=(size_t)page || (uintptr_t)address%(size_t)page)return 0;
    return mincore(address,bytes,(void*)&residency)==0;
}
int guiyom_wayland_foreign_guard_create(void **address,size_t *bytes){
    if(!address || !bytes)return -1;
    *address=NULL;*bytes=0;long page=sysconf(_SC_PAGESIZE);
    if(page<=0)return -1;
    void *mapped=mmap(NULL,(size_t)page,PROT_NONE,MAP_PRIVATE|MAP_ANON,-1,0);
    if(mapped==MAP_FAILED)return -1;
    *address=mapped;*bytes=(size_t)page;return 0;
}
int guiyom_wayland_foreign_guard_dispose(void *address,size_t bytes){
    if(!foreign_guard_valid(address,bytes))return -1;
    return munmap(address,bytes);
}
int guiyom_wayland_foreign_fixture_create(void *data,void *guard,size_t bytes,uint32_t *surface_id){
    struct fixture *f=data;void *wrapper;
    if(surface_id)*surface_id=0;
    if(!f || !surface_id || !f->role_mode || !f->display || !f->compositor ||
       f->foreign_surface || !foreign_guard_valid(guard,bytes))return -1;
    wrapper=wl_proxy_create_wrapper(f->compositor);if(!wrapper)return -1;
    wl_proxy_set_queue(wrapper,f->role_queue);
    struct wl_surface *surface=wl_compositor_create_surface(wrapper);
    wl_proxy_wrapper_destroy(wrapper);
    if(!surface)return -1;
    wl_surface_set_user_data(surface,guard);
    f->foreign_surface=surface;f->foreign_guard=guard;f->foreign_guard_bytes=bytes;
    *surface_id=wl_proxy_get_id((struct wl_proxy*)surface);
    return *surface_id?0:-1;
}
int guiyom_wayland_foreign_fixture_control(void *data,const struct foreign_request *request,
                                         struct foreign_observation *out){
    if(!burst_ordinary_allowed((struct fixture*)data))return -1;
    struct fixture *f=data;char command='F';
    if(!f || !request || !out || !f->foreign_surface ||
       wl_surface_get_user_data(f->foreign_surface)!=f->foreign_guard ||
       !foreign_guard_valid(f->foreign_guard,f->foreign_guard_bytes) ||
       request->surface_id!=wl_proxy_get_id((struct wl_proxy*)f->foreign_surface))return -1;
    memset(out,0,sizeof(*out));
    if(transfer(f->control[0],&command,1,1) || transfer(f->control[0],(void*)request,sizeof(*request),1) ||
       transfer(f->control[0],out,sizeof(*out),0))return -1;
    return out->signature==0x46524752U && out->version==1 && out->payload_bytes==sizeof(*out) && !out->failed?0:-1;
}
int guiyom_wayland_foreign_fixture_close(void *data,void *guard,size_t bytes,
                                       struct foreign_close_observation *out){
    struct fixture *f=data;
    if(!f || !out || f->foreign_close || !f->foreign_surface || f->foreign_guard!=guard ||
       f->foreign_guard_bytes!=bytes || wl_surface_get_user_data(f->foreign_surface)!=guard ||
       !foreign_guard_valid(guard,bytes))return -1;
    memset(out,0,sizeof(*out));out->signature=0x4652434cU;out->version=1;out->payload_bytes=sizeof(*out);
    f->foreign_close=out;
    guiyom_wayland_host_fixture_close(f); /* f no longer exists after return. */
    out->guard_mapped=foreign_guard_valid(guard,bytes);
    out->failed=!(out->proxy_destroyed && out->display_disconnected && out->server_joined && out->guard_mapped);
    return out->failed?-1:0;
}

int guiyom_wayland_burst_gate_arm(void *data,uint32_t id,uint32_t instance,struct burst_observation *out){
    struct fixture *f=data;char command='P';
    struct burst_arm_request q={0x42524151U,sizeof(q),id,instance};
    if(!f || !out || !burst_ordinary_allowed(f))return -1;
    memset(out,0,sizeof(*out));
    if(transfer(f->control[0],&command,1,1) || transfer(f->control[0],&q,sizeof(q),1) ||
       transfer(f->control[0],out,sizeof(*out),0))return -1;
    return out->signature==0x42525354U && out->version==1 && out->payload_bytes==sizeof(*out) &&
        !out->failed && out->state==BURST_ARMED && out->surface_id==id && out->surface_instance==instance && out->generation==1?0:-1;
}
int guiyom_wayland_burst_marker_barrier(void *data){
    struct fixture *f=data;if(!f || !f->display)return -1;
    burst_lock(f);struct burst_observation *o=&f->burst.observation;
    int valid=f->burst.mode==GATE_MODE_NULL_DETACH && o->state==BURST_ARMED && !o->marker_count && !f->burst.block_ordinary;
    burst_unlock(f);if(!valid)return -1;
    uint64_t before=f->role_state.done_count;
    struct wl_event_queue *queue=wl_display_create_queue(f->display);if(!queue)return -1;
    /* Only this empty queue's sync callback runs; original proxy queues stay. */
    int result=wl_display_roundtrip_queue(f->display,queue);
    wl_event_queue_destroy(queue); /* synchronous callback has settled on either return */
    if(result<0 || f->role_state.done_count!=before)return -1;
    burst_lock(f);
    if(o->state!=BURST_ARMED || f->burst.block_ordinary)burst_die("marker boundary changed");
    o->marker_count=1;burst_unlock(f);return 0;
}
int guiyom_wayland_burst_dispatch_pending(void *data){
    struct fixture *f=data;if(!f || !f->display || f->role_state.done_count>UINT64_MAX-2)return -1;
    burst_lock(f);struct burst_observation *o=&f->burst.observation;
    int valid=f->burst.mode==GATE_MODE_NULL_DETACH && o->state==BURST_ARMED && o->marker_count==1 && !o->dispatch_count && !f->burst.block_ordinary;
    if(valid){o->dispatch_count=1;f->burst.block_ordinary=1;}
    burst_unlock(f);if(!valid)return -1;
    uint64_t before=f->role_state.done_count;
    int result=wl_display_dispatch_pending(f->display);
    return result>=0 && !f->role_state.failed && f->role_state.done_count==before+2?0:-1;
}
int guiyom_wayland_burst_flush_once(void *data,uint32_t id,uint32_t instance,uint32_t generation){
    struct fixture *f=data;if(!f || !f->display)return -1;
    burst_lock(f);struct burst_observation *o=&f->burst.observation;
    int valid=burst_exact(f,id,instance,generation) && o->dispatch_count==1 && !o->flush_count &&
        (o->state==BURST_ARMED || o->state==BURST_ENTERED);
    if(valid)o->flush_count=1;
    burst_unlock(f);
    if(!valid)return -1;
    /* Exactly one flush, no retry, read, dispatch or synchronous peer query. */
    return wl_display_flush(f->display)<0?-1:0;
}
int guiyom_wayland_burst_gate_wait(void *data,uint32_t id,uint32_t instance,uint32_t generation,
                                  struct burst_observation *out){
    struct fixture *f=data;if(!f || !out)return -1;
    burst_lock(f);struct burst_observation *o=&f->burst.observation;
    if(!burst_exact(f,id,instance,generation) || !o->flush_count ||
       (o->state!=BURST_ARMED && o->state!=BURST_ENTERED)){burst_unlock(f);return -1;}
    while(o->state==BURST_ARMED)burst_wait(f);
    if(o->state!=BURST_ENTERED)burst_die("entry wait ownership");
    *out=*o;burst_unlock(f);return 0;
}
int guiyom_wayland_burst_gate_release(void *data,uint32_t id,uint32_t instance,uint32_t generation,
                                     struct burst_observation *out){
    struct fixture *f=data;if(!f || !out)return -1;
    burst_lock(f);struct burst_observation *o=&f->burst.observation;
    if(!burst_exact(f,id,instance,generation) || o->state!=BURST_ENTERED || o->release_count){burst_unlock(f);return -1;}
    o->release_count=1;o->state=BURST_RELEASE_REQUESTED;burst_signal(f);
    while(o->state==BURST_RELEASE_REQUESTED)burst_wait(f);
    if(o->state!=BURST_APPLIED)burst_die("release wait ownership");
    *out=*o;burst_unlock(f);return 0;
}

/* All helpers run on the one existing host owner; no read/dispatch is added. */
static int output_client_admit(struct fixture *f,uint32_t generation,
                               uint32_t phase,struct output_observation *out) {
    if(!f || !out)return 0;
    burst_lock(f);
    int valid=f->burst.mode==GATE_MODE_OUTPUT && generation==1 &&
        f->burst.output.generation==generation && f->burst.output.phase==phase;
    if(!valid && f->burst.mode==GATE_MODE_OUTPUT &&
       f->burst.output.phase!=OUTPUT_VERIFIED)output_die("client phase admission");
    burst_unlock(f);
    return valid;
}
int guiyom_wayland_output_pause(void *data,const struct output_request *q,
                                struct output_observation *out) {
    struct fixture *f=data;
    char command='O';
    if(!f || !out || !output_request_valid(q) || q->operation!=OUTPUT_PAUSE_OPERATION ||
       q->generation || !f->surface || wl_proxy_get_id((struct wl_proxy*)f->surface)!=q->filler_id ||
       !burst_ordinary_allowed(f))return -1;
    burst_lock(f);
    int unused=f->burst.mode==GATE_MODE_UNUSED;
    burst_unlock(f);
    if(!unused)return -1;
    memset(out,0,sizeof(*out));
    /* Once sent, an uncertain response cannot authorize ordinary teardown. */
    if(transfer(f->control[0],&command,1,1) || transfer(f->control[0],(void*)q,sizeof(*q),1) ||
       transfer(f->control[0],out,sizeof(*out),0))output_die("pause client transfer");
    if(out->signature!=OUTPUT_OBSERVATION_SIGNATURE || out->version!=OUTPUT_VERSION ||
       out->payload_bytes!=sizeof(*out) || out->failed || out->phase!=OUTPUT_PAUSED ||
       out->generation!=1 || out->filler_id!=q->filler_id || out->filler_instance!=q->filler_instance ||
       out->target_id!=q->target_id || out->target_instance!=q->target_instance)
        output_die("pause client acknowledgment");
    return 0;
}
int guiyom_wayland_output_fill_until_blocked(void *data,uint32_t generation,
                                             struct output_observation *out) {
    struct fixture *f=data;
    if(!output_client_admit(f,generation,OUTPUT_PAUSED,out))return -1;
    burst_lock(f);
    if(f->burst.output.emitted || f->burst.output.initial_flushes)output_die("duplicate fill");
    burst_unlock(f);
    for(unsigned batch=0;batch<4096;batch++) {
        (void)output_remaining_ms(f);
        for(unsigned i=0;i<16;i++)wl_surface_damage(f->surface,0,0,1,1);
        if(wl_display_get_error(f->display))output_die("fill marshal error");
        int result=wl_display_flush(f->display);
        int saved_errno=result<0?errno:0;
        burst_lock(f);
        struct output_observation *o=&f->burst.output;
        o->emitted+=16;
        o->initial_flushes++;
        o->last_errno=(uint32_t)saved_errno;
        if(result<0) {
            if(saved_errno!=EAGAIN)output_die("fill flush error");
            o->initial_eagain=1;
            o->output_interest=1;
            o->phase=OUTPUT_FILL_BLOCKED;
            *out=*o;
            burst_unlock(f);
            return 0;
        }
        burst_unlock(f);
    }
    output_die("EAGAIN not exercised within finite fill bound");
    return -1;
}
int guiyom_wayland_output_snapshot(void *data,uint32_t generation,
                                   struct output_observation *out) {
    struct fixture *f=data;
    if(!f || !out)return -1;
    burst_lock(f);
    if(f->burst.mode!=GATE_MODE_OUTPUT || generation!=1 ||
       f->burst.output.generation!=generation) {
        burst_unlock(f);
        return -1;
    }
    *out=f->burst.output; /* copied baseline, not live peer-resource reads */
    burst_unlock(f);
    return 0;
}
int guiyom_wayland_output_resume(void *data,uint32_t generation,
                                 struct output_observation *out) {
    struct fixture *f=data;
    if(!output_client_admit(f,generation,OUTPUT_FILL_BLOCKED,out))return -1;
    burst_lock(f);
    if(f->burst.observation.state!=BURST_ENTERED || f->burst.output.resume_count)
        output_die("resume phase");
    f->burst.output.resume_count=1;
    f->burst.observation.state=BURST_RELEASE_REQUESTED;
    burst_signal(f);
    while(f->burst.observation.state==BURST_RELEASE_REQUESTED)burst_wait(f);
    if(f->burst.observation.state!=BURST_APPLIED || f->burst.output.phase!=OUTPUT_RESUMED)
        output_die("resume acknowledgment");
    *out=f->burst.output;
    burst_unlock(f);
    return 0;
}
int guiyom_wayland_output_retry_writable(void *data,uint32_t generation,
                                         struct output_observation *out) {
    struct fixture *f=data;
    if(!output_client_admit(f,generation,OUTPUT_RESUMED,out))return -1;
    for(unsigned attempt=0;attempt<65536;attempt++) {
        struct pollfd p={.fd=wl_display_get_fd(f->display),.events=POLLOUT};
        int timeout=output_remaining_ms(f);
        int result=poll(&p,1,timeout);
        int saved_errno=result<0?errno:0;
        burst_lock(f);
        struct output_observation *o=&f->burst.output;
        o->retry_polls++;
        o->last_revents=(uint32_t)(unsigned short)p.revents;
        if(result<0 && saved_errno==EINTR) {
            burst_unlock(f);
            continue;
        }
        if(result<=0 || (p.revents & (POLLERR|POLLHUP|POLLNVAL)) ||
           !(p.revents & POLLOUT) || (p.revents & ~POLLOUT))output_die("writable poll failed");
        o->writable_observations++;
        burst_unlock(f);
        /* Each explicit retry has this fresh readiness witness; no direct retry. */
        result=wl_display_flush(f->display);
        saved_errno=result<0?errno:0;
        burst_lock(f);
        o->retry_flushes++;
        o->last_errno=(uint32_t)saved_errno;
        if(result<0) {
            if(saved_errno!=EAGAIN)output_die("retry flush error");
            o->retry_eagain++;
            burst_unlock(f);
            continue;
        }
        if(wl_display_get_error(f->display))output_die("display error after retry");
        o->flush_completed=1;
        o->output_interest=0;
        o->phase=OUTPUT_SUBMITTED;
        *out=*o;
        burst_unlock(f);
        return 0;
    }
    output_die("writable retry bound");
    return -1;
}
int guiyom_wayland_output_verify(void *data,const struct output_request *q,
                                 struct output_observation *out) {
    struct fixture *f=data;
    char command='O';
    if(!f || !out || !output_request_valid(q) || q->operation!=OUTPUT_VERIFY_OPERATION)return -1;
    if(!output_client_admit(f,q->generation,OUTPUT_SUBMITTED,out))return -1;
    burst_lock(f);
    int valid=output_identity(q,&f->burst.output);
    burst_unlock(f);
    if(!valid)output_die("verify identity");
    /* Caller MUST have completed a real DISPLAY sync roundtrip first. */
    if(transfer(f->control[0],&command,1,1) || transfer(f->control[0],(void*)q,sizeof(*q),1) ||
       transfer(f->control[0],out,sizeof(*out),0))output_die("verify client transfer");
    if(out->signature!=OUTPUT_OBSERVATION_SIGNATURE || out->version!=OUTPUT_VERSION ||
       out->payload_bytes!=sizeof(*out) || out->failed || out->phase!=OUTPUT_VERIFIED ||
       !output_identity(q,out) || out->final_observation_count!=1)
        output_die("verify client acknowledgment");
    return 0;
}


/* One bounded readiness observation for the external Ada host's existing pump.
 * No registration owner, callback dispatch, descriptor read, or loop is added. */
int guiyom_wayland_host_fixture_poll_pair(int command_fd, int session_fd) {
    if (command_fd < 0 || session_fd < 0 || command_fd == session_fd) return -1;
    struct pollfd fds[2] = {
        { .fd = command_fd, .events = POLLIN },
        { .fd = session_fd, .events = POLLIN }
    };
    int result = poll(fds, 2, 0);
    if (result < 0) return errno == EINTR ? 0 : -1;
    if ((fds[0].revents | fds[1].revents) & POLLNVAL) return -1;
    int mask = 0;
    if (fds[0].revents & (POLLIN | POLLERR | POLLHUP)) mask |= 1;
    if (fds[1].revents & (POLLIN | POLLERR | POLLHUP)) mask |= 2;
    return mask;
}

/* Self-only quiescent process observations for bounded lifecycle qualification.
 * RSS is current resident bytes; peak is lifetime high-water, not retained heap.
 * Failure is explicit; callers must not accept zero-filled fallback samples. */
struct facade_resources {
    uint64_t rss_bytes, virtual_bytes, peak_rss_bytes, user_us, system_us;
};
int guiyom_wayland_host_fixture_resources(struct facade_resources *out) {
    struct rusage usage;
    uint64_t pages=0, resident=0;
    long page_size=sysconf(_SC_PAGESIZE);
    if(!out) return -1;
    memset(out,0,sizeof(*out));
    if(page_size<=0) return -1;
#ifdef __FreeBSD__
    struct kinfo_proc info;
    size_t size=sizeof(info);
    int mib[4]={CTL_KERN,KERN_PROC,KERN_PROC_PID,getpid()};
    memset(&info,0,sizeof(info));
    if(sysctl(mib,4,&info,&size,NULL,0)!=0 || size!=sizeof(info) ||
       info.ki_rssize<0) return -1;
    resident=(uint64_t)info.ki_rssize;
    out->virtual_bytes=(uint64_t)info.ki_size;
#else
    unsigned long long virtual_pages, resident_pages;
    FILE *file=fopen("/proc/self/statm","r");
    if(!file) return -1;
    int parsed=fscanf(file,"%llu %llu",&virtual_pages,&resident_pages);
    int closed=fclose(file);
    if(parsed!=2 || closed!=0) return -1;
    pages=(uint64_t)virtual_pages;
    resident=(uint64_t)resident_pages;
#endif
    /* Observe the lifetime high-water after the current RSS sample. */
    if(getrusage(RUSAGE_SELF,&usage)!=0 ||
       usage.ru_maxrss<0 || usage.ru_utime.tv_sec<0 || usage.ru_stime.tv_sec<0 ||
       usage.ru_utime.tv_usec<0 || usage.ru_stime.tv_usec<0 ||
       usage.ru_utime.tv_usec>=1000000 || usage.ru_stime.tv_usec>=1000000) return -1;
    if(pages>UINT64_MAX/(uint64_t)page_size ||
       resident>UINT64_MAX/(uint64_t)page_size ||
       (uint64_t)usage.ru_maxrss>UINT64_MAX/1024 ||
       (uint64_t)usage.ru_utime.tv_sec>(UINT64_MAX-(uint64_t)usage.ru_utime.tv_usec)/1000000 ||
       (uint64_t)usage.ru_stime.tv_sec>(UINT64_MAX-(uint64_t)usage.ru_stime.tv_usec)/1000000) return -1;
    out->rss_bytes=resident*(uint64_t)page_size;
#ifndef __FreeBSD__
    out->virtual_bytes=pages*(uint64_t)page_size;
#endif
    out->peak_rss_bytes=(uint64_t)usage.ru_maxrss*1024;
    out->user_us=(uint64_t)usage.ru_utime.tv_sec*1000000+(uint64_t)usage.ru_utime.tv_usec;
    out->system_us=(uint64_t)usage.ru_stime.tv_sec*1000000+(uint64_t)usage.ru_stime.tv_usec;
    return 0;
}
