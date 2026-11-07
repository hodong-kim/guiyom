/* Test-only real-compositor adapter. No Guiyom private imports or product loop.
 * The Ada caller is the sole serialized executor. Native callbacks never dispatch.
 */
#define _POSIX_C_SOURCE 200809L
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>
#include "xdg-shell-client-protocol.h"
#include "text-input-unstable-v3-client-protocol.h"
#include "input-method-unstable-v2-client-protocol.h"
#include "wlr-virtual-pointer-unstable-v1-client-protocol.h"
#include "virtual-keyboard-unstable-v1-client-protocol.h"
#include "wlr-screencopy-unstable-v1-client-protocol.h"
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <poll.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>
#include "mapping_release.h"
#include "capture_cue.h"
#include "capture_wheel.h"

enum { HOST, APP, CONTROL, CLIENTS };
struct fixture;
struct client {
    struct fixture *f;
    int kind, registry_done, argb;
    uint32_t capabilities;
    struct wl_display *display;
    struct wl_event_queue *queue;
    struct wl_callback *bootstrap;
    struct wl_registry *registry;
    struct wl_compositor *compositor;
    struct wl_shm *shm;
    struct wl_seat *seat;
};
struct image {
    struct fixture *f;
    struct wl_buffer *buffer;
    void *pixels;
    size_t bytes;
    uint32_t width, height, stride, format, flags;
    int done, released;
    struct zwlr_screencopy_frame_v1 *frame;
};
struct fixture {
    struct client c[CLIENTS];
    int failed, devices, app_created, configured, keyboard_enter, text_enter;
    int enabled, active, pending_active, pending_transition, unavailable, request_valid;
    uint64_t epoch, request;
    unsigned enters, leaves, focus_enters, focus_leaves;
    unsigned key_phase, key_events;
    uint32_t expected_key;
    int focus_guard, click_sent, constrained_output;
    uint32_t output_width, output_height;
    int queue_hold, barrier_admitted, barrier_started, barrier_done, held_mode;
    struct wl_event_queue *barrier_queue;
    struct wl_callback *control_sync, *host_sync;
    struct wl_callback *buffer_fence;
    int buffer_fence_done, foreign_buffers_frozen, foreign_queue_tags;
    uint32_t foreign_buffer_ids[4];
    uint32_t popup_surface_id;
    int loss_armed, dispatch_stopped, loss_error;
    unsigned prepared_reads, dispatch_depth, post_stop_native, terminal_roles;
    char artifacts[PATH_MAX];
    struct zwp_input_method_manager_v2 *im_manager;
    struct zwp_input_method_v2 *im;
    struct zwp_input_popup_surface_v2 *popup;
    struct zwp_text_input_manager_v3 *text_manager;
    struct zwp_text_input_v3 *text;
    struct xdg_wm_base *wm;
    struct wl_surface *surface;
    struct xdg_surface *xdg_surface;
    struct xdg_toplevel *toplevel;
    struct wl_keyboard *keyboard;
    struct zwlr_virtual_pointer_manager_v1 *pointer_manager;
    struct zwlr_virtual_pointer_v1 *pointer;
    struct zwp_virtual_keyboard_manager_v1 *keyboard_manager;
    struct zwp_virtual_keyboard_v1 *virtual_keyboard;
    struct zwlr_screencopy_manager_v1 *capture_manager;
    struct wl_output *output;
    struct image app_image, captures[3], diagnostic;
    struct wl_callback *wheel_control, *wheel_host, *press_app_sync;
    struct wl_pointer *app_pointer;
    unsigned app_pointer_enters, app_pointer_leaves, app_pointer_buttons;
    int press_host_done, press_app_done;
    struct guiyom_sway_cue press_cue,clip_cue;
    int wheel_stage, wheel_fence, wheel_shift, scroll_input_kind;
    uint32_t *wheel_baseline;
    struct guiyom_sway_wheel_motif wheel_motif;
    struct guiyom_sway_clip_reference clip_reference;
};

static void fail(struct fixture *f, const char *why) {
    if (!f->failed) fprintf(stderr, "SWAY_NATIVE_FAIL %s\n", why);
    f->failed = 1;
}
static int stopped_call(struct fixture *f) {
    if(!f->dispatch_stopped)return 0;
    ++f->post_stop_native;fail(f,"native work attempted after irreversible dispatch stop");return 1;
}
static int dispatch_client(struct fixture *f,int kind) {
    if(stopped_call(f))return -1;
    ++f->dispatch_depth;
    struct client *c=&f->c[kind];
    int result=c->queue?wl_display_dispatch_queue_pending(c->display,c->queue)
                       :wl_display_dispatch_pending(c->display);
    --f->dispatch_depth;
    return result;
}
static int expected_loss(struct fixture *f) {
    if(!f->loss_armed || f->failed || f->prepared_reads || f->dispatch_depth)return 0;
    int error=wl_display_get_error(f->c[HOST].display);
    if(error!=EPIPE && error!=ECONNRESET)return 0;
    f->loss_error=error;f->dispatch_stopped=1;
    printf("SWAY_DISPATCH_STOP error=%d prepared=0 depth=0 displays_live=3\n",error);
    fflush(stdout);return 1;
}
int guiyom_sway_loss_state(void *data) {
    struct fixture *f=data;
    if(f->failed || f->prepared_reads || f->dispatch_depth || f->post_stop_native)return -1;
    if(!f->dispatch_stopped)return 0;
    if(!f->loss_armed || !f->loss_error || !f->c[HOST].display ||
       !f->c[APP].display || !f->c[CONTROL].display ||
       wl_display_get_error(f->c[HOST].display)!=f->loss_error)return -1;
    return f->loss_error;
}
static int local_wait(struct fixture *f,int command_fd,int session_fd,int timeout_ms) {
    struct pollfd p[2]={{.fd=command_fd,.events=POLLIN},{.fd=session_fd,.events=POLLIN}};
    int rc=poll(p,2,timeout_ms);
    if(rc<0) {if(errno==EINTR)return 0;fail(f,"local retirement poll");return -1;}
    for(int n=0;n<2;++n)if(p[n].revents&(POLLERR|POLLHUP|POLLNVAL)) {
        fail(f,"local retirement source terminal");return -1;
    }
    return ((p[0].revents&POLLIN)?2:0)|((p[1].revents&POLLIN)?4:0);
}
static int temporary(struct fixture *f, size_t size) {
    char path[PATH_MAX];
    if (!size || size > 16u * 1024u * 1024u ||
        snprintf(path, sizeof path, "%s/shm-XXXXXX", f->artifacts) >= (int)sizeof path) return -1;
    int fd = mkstemp(path);
    if (fd < 0) return -1;
    if (unlink(path) || ftruncate(fd, (off_t)size)) { close(fd); return -1; }
    return fd;
}
static void released(void *data, struct wl_buffer *buffer) {
    struct image *i = data; (void)buffer; i->released = 1;
}
static const struct wl_buffer_listener buffer_listener = { .release = released };
static int image_create(struct fixture *f, struct image *i, struct wl_shm *shm,
                        uint32_t w, uint32_t h, uint32_t stride, uint32_t format) {
    if(f->foreign_buffers_frozen) {fail(f,"foreign buffer allocation during audit");return -1;}
    if (i->pixels || i->bytes || !w || !h || w > 1280 || h > 720 || stride < w * 4 ||
        stride > 1280 * 4 || stride % 4 != 0 || (format != WL_SHM_FORMAT_ARGB8888 && format != WL_SHM_FORMAT_XRGB8888)) return -1;
    size_t bytes = (size_t)stride * h;
    int fd = temporary(f, bytes);
    if (fd < 0) return -1;
    void *pixels = mmap(NULL, bytes, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    if (pixels == MAP_FAILED) { close(fd); return -1; }
    /* Publish local mapping ownership before fallible protocol acquisition. */
    i->f = f; i->pixels = pixels; i->bytes = bytes;
    i->width = w; i->height = h; i->stride = stride; i->format = format;
    if(!pixels) {close(fd);fail(f,"unsupported zero-address mapping retained");return -1;}
    struct wl_shm_pool *pool = wl_shm_create_pool(shm, fd, (int)bytes);
    close(fd);
    if (!pool) {
        if(guiyom_sway_release_mapping(&i->pixels,&i->bytes,munmap))fail(f,"pool rollback mapping retained");
        return -1;
    }
    i->buffer = wl_shm_pool_create_buffer(pool, 0, (int)w, (int)h, (int)stride, format);
    wl_shm_pool_destroy(pool);
    if (!i->buffer) {
        if(guiyom_sway_release_mapping(&i->pixels,&i->bytes,munmap))fail(f,"buffer rollback mapping retained");
        return -1;
    }
    if(f->foreign_queue_tags) {
        struct wl_event_queue *expected=shm==f->c[APP].shm?f->c[APP].queue:
            shm==f->c[CONTROL].shm?f->c[CONTROL].queue:NULL;
        if(!expected||wl_proxy_get_queue((struct wl_proxy*)i->buffer)!=expected) {
            fail(f,"foreign buffer lost exact named queue");return -1;
        }
    }
    wl_buffer_add_listener(i->buffer, &buffer_listener, i);
    return 0;
}
static void shm_format(void *data, struct wl_shm *shm, uint32_t format) {
    struct client *c = data; (void)shm;
    if (format == WL_SHM_FORMAT_ARGB8888) c->argb = 1;
}
static const struct wl_shm_listener shm_listener = { .format = shm_format };
static void keyboard_keymap(void *data, struct wl_keyboard *k, uint32_t format, int fd, uint32_t size) {
    (void)data; (void)k; (void)format; (void)size; close(fd);
}
static void keyboard_enter(void *data, struct wl_keyboard *k, uint32_t serial,
                           struct wl_surface *surface, struct wl_array *keys) {
    struct fixture *f = data; (void)k; (void)serial; (void)keys;
    if (surface != f->surface) fail(f, "foreign keyboard surface");
    else {
        if (f->enters == UINT_MAX || f->focus_guard) { fail(f, "unexpected keyboard enter"); return; }
        ++f->enters; f->keyboard_enter = 1;
    }
}
static void keyboard_leave(void *data, struct wl_keyboard *k, uint32_t serial, struct wl_surface *surface) {
    struct fixture *f = data; (void)k; (void)serial;
    if (surface != f->surface || f->leaves == UINT_MAX || f->focus_guard) fail(f, "keyboard focus left witness app");
    else ++f->leaves;
    f->keyboard_enter = 0;
}
static void keyboard_key(void *data, struct wl_keyboard *k, uint32_t s, uint32_t t, uint32_t key, uint32_t state) {
    struct fixture *f = data; (void)k; (void)s; (void)t;
    if (!f->focus_guard || !f->keyboard_enter || f->key_phase < 1 || f->key_phase > 3 ||
        f->key_events >= 2 || key != f->expected_key ||
        state != (f->key_events == 0 ? WL_KEYBOARD_KEY_STATE_PRESSED : WL_KEYBOARD_KEY_STATE_RELEASED)) {
        fail(f, "unexpected app key witness"); return;
    }
    ++f->key_events;
    printf("SWAY_APP_KEY phase=%u key=%u state=%u enters=%u leaves=%u\n",
           f->key_phase,key,state,f->enters,f->leaves); fflush(stdout);
}
static void keyboard_modifiers(void *data, struct wl_keyboard *k, uint32_t s, uint32_t d, uint32_t l, uint32_t locked, uint32_t group) {
    (void)data; (void)k; (void)s; (void)d; (void)l; (void)locked; (void)group;
}
static void keyboard_repeat(void *data, struct wl_keyboard *k, int32_t rate, int32_t delay) {
    (void)data; (void)k; (void)rate; (void)delay;
}
static const struct wl_keyboard_listener keyboard_listener = {
    .keymap=keyboard_keymap, .enter=keyboard_enter, .leave=keyboard_leave,
    .key=keyboard_key, .modifiers=keyboard_modifiers, .repeat_info=keyboard_repeat
};
static void seat_capabilities(void *data, struct wl_seat *seat, uint32_t caps) {
    struct client *c = data; c->capabilities = caps;
    if (c->kind == APP && (caps & WL_SEAT_CAPABILITY_KEYBOARD) && !c->f->keyboard) {
        c->f->keyboard = wl_seat_get_keyboard(seat);
        wl_keyboard_add_listener(c->f->keyboard, &keyboard_listener, c->f);
    }
}
static void seat_name(void *data, struct wl_seat *seat, const char *name) { (void)data; (void)seat; (void)name; }
static const struct wl_seat_listener seat_listener = { .capabilities=seat_capabilities, .name=seat_name };
static void ping(void *data, struct xdg_wm_base *wm, uint32_t serial) { (void)data; xdg_wm_base_pong(wm, serial); }
static const struct xdg_wm_base_listener wm_listener = { .ping=ping };
static void registry_global(void *data, struct wl_registry *r, uint32_t name, const char *interface, uint32_t version) {
    struct client *c = data; struct fixture *f = c->f;
#define BIND(field, iface, max) do { if (field) { fail(f,"duplicate required global"); return; } field=wl_registry_bind(r,name,&iface##_interface,version<(max)?version:(max)); } while(0)
    if (!strcmp(interface,"wl_compositor")) { BIND(c->compositor,wl_compositor,4); }
    else if (!strcmp(interface,"wl_shm")) { BIND(c->shm,wl_shm,1); wl_shm_add_listener(c->shm,&shm_listener,c); }
    else if (!strcmp(interface,"wl_seat")) { if(version<3) { fail(f,"seat too old"); return; } BIND(c->seat,wl_seat,7); wl_seat_add_listener(c->seat,&seat_listener,c); }
    else if(c->kind==HOST && !strcmp(interface,"zwp_input_method_manager_v2")) { BIND(f->im_manager,zwp_input_method_manager_v2,1); }
    else if(c->kind==APP && !strcmp(interface,"zwp_text_input_manager_v3")) { BIND(f->text_manager,zwp_text_input_manager_v3,1); }
    else if(c->kind==APP && !strcmp(interface,"xdg_wm_base")) { BIND(f->wm,xdg_wm_base,1); xdg_wm_base_add_listener(f->wm,&wm_listener,f); }
    else if(c->kind==CONTROL && !strcmp(interface,"zwlr_virtual_pointer_manager_v1")) { BIND(f->pointer_manager,zwlr_virtual_pointer_manager_v1,1); }
    else if(c->kind==CONTROL && !strcmp(interface,"zwp_virtual_keyboard_manager_v1")) { BIND(f->keyboard_manager,zwp_virtual_keyboard_manager_v1,1); }
    else if(c->kind==CONTROL && !strcmp(interface,"zwlr_screencopy_manager_v1")) { BIND(f->capture_manager,zwlr_screencopy_manager_v1,1); }
    else if(c->kind==CONTROL && !strcmp(interface,"wl_output")) { BIND(f->output,wl_output,1); }
#undef BIND
}
static void registry_remove(void *data, struct wl_registry *r, uint32_t name) {
    struct client *c=data; (void)r; (void)name; fail(c->f,"global removed during bounded test");
}
static const struct wl_registry_listener registry_listener = { .global=registry_global, .global_remove=registry_remove };
static void registry_done(void *data, struct wl_callback *cb, uint32_t serial) {
    struct client *c=data; (void)serial;
    if(cb!=c->bootstrap) {fail(c->f,"unexpected bootstrap callback");return;}
    c->registry_done=1;wl_callback_destroy(cb);c->bootstrap=NULL;
}
static const struct wl_callback_listener sync_listener = { .done=registry_done };
static void im_activate(void *data, struct zwp_input_method_v2 *im) {
    struct fixture *f=data; (void)im; f->pending_active=1; f->pending_transition=1;
}
static void im_deactivate(void *data, struct zwp_input_method_v2 *im) {
    struct fixture *f=data; (void)im; f->pending_active=0; f->pending_transition=1;
}
static void im_surrounding(void *data, struct zwp_input_method_v2 *im, const char *text, uint32_t cursor, uint32_t anchor) {
    (void)data;(void)im;(void)text;(void)cursor;(void)anchor;
}
static void im_cause(void *data, struct zwp_input_method_v2 *im, uint32_t cause) { (void)data;(void)im;(void)cause; }
static void im_content(void *data, struct zwp_input_method_v2 *im, uint32_t hint, uint32_t purpose) { (void)data;(void)im;(void)hint;(void)purpose; }
static void im_done(void *data, struct zwp_input_method_v2 *im) {
    struct fixture *f=data; (void)im;
    if(f->pending_transition) { if(f->epoch==UINT64_MAX) { fail(f,"epoch exhausted"); return; } ++f->epoch; f->active=f->pending_active; f->pending_transition=0; }
    printf("SWAY_IME_DONE epoch=%llu active=%d\n",(unsigned long long)f->epoch,f->active); fflush(stdout);
}
static void im_unavailable(void *data, struct zwp_input_method_v2 *im) {
    struct fixture *f=data; (void)im; f->unavailable=1; fail(f,"IME unavailable");
}
static const struct zwp_input_method_v2_listener im_listener = {
    .activate=im_activate,.deactivate=im_deactivate,.surrounding_text=im_surrounding,
    .text_change_cause=im_cause,.content_type=im_content,.done=im_done,.unavailable=im_unavailable
};
static void text_enter(void *data, struct zwp_text_input_v3 *text, struct wl_surface *surface) {
    struct fixture *f=data; (void)text; if(surface!=f->surface) fail(f,"foreign text surface"); else f->text_enter=1;
}
static void text_leave(void *data, struct zwp_text_input_v3 *text, struct wl_surface *surface) {
    struct fixture *f=data; (void)text;(void)surface; f->text_enter=0;
}
static void text_preedit(void *data, struct zwp_text_input_v3 *text, const char *s, int32_t begin, int32_t end) { (void)data;(void)text;(void)s;(void)begin;(void)end; }
static void text_commit(void *data, struct zwp_text_input_v3 *text, const char *s) { (void)data;(void)text;(void)s; }
static void text_delete(void *data, struct zwp_text_input_v3 *text, uint32_t before, uint32_t after) { (void)data;(void)text;(void)before;(void)after; }
static void text_done(void *data, struct zwp_text_input_v3 *text, uint32_t serial) { (void)data;(void)text;(void)serial; }
static const struct zwp_text_input_v3_listener text_listener = {
    .enter=text_enter,.leave=text_leave,.preedit_string=text_preedit,.commit_string=text_commit,.delete_surrounding_text=text_delete,.done=text_done
};
static void surface_configure(void *data, struct xdg_surface *surface, uint32_t serial) {
    struct fixture *f=data; xdg_surface_ack_configure(surface,serial);
    if(!f->configured) {
        if(image_create(f,&f->app_image,f->c[APP].shm,f->output_width,f->output_height,f->output_width*4,WL_SHM_FORMAT_ARGB8888)) { fail(f,"app image");return; }
        uint32_t *p=f->app_image.pixels;
        for(size_t n=0;n<(size_t)f->output_width*f->output_height;++n) p[n]=0xff203040u;
        wl_surface_attach(f->surface,f->app_image.buffer,0,0);
        wl_surface_damage(f->surface,0,0,(int32_t)f->output_width,(int32_t)f->output_height); wl_surface_commit(f->surface); f->configured=1;
    }
}
static const struct xdg_surface_listener surface_listener = { .configure=surface_configure };
static void toplevel_configure(void *data, struct xdg_toplevel *t, int32_t w, int32_t h, struct wl_array *states) { (void)data;(void)t;(void)w;(void)h;(void)states; }
static void toplevel_close(void *data, struct xdg_toplevel *t) { (void)t; fail(data,"unexpected app close"); }
static const struct xdg_toplevel_listener toplevel_listener = { .configure=toplevel_configure,.close=toplevel_close };
static int create_devices(struct fixture *f) {
    struct xkb_context *context=xkb_context_new(XKB_CONTEXT_NO_FLAGS);
    if(!context) return -1;
    struct xkb_keymap *map=xkb_keymap_new_from_names(context,NULL,XKB_KEYMAP_COMPILE_NO_FLAGS);
    char *text=map?xkb_keymap_get_as_string(map,XKB_KEYMAP_FORMAT_TEXT_V1):NULL;
    int result=-1;
    if(text) {
        size_t size=strlen(text)+1; int fd=temporary(f,size);
        if(fd>=0) {
            size_t offset=0;
            while(offset<size) { ssize_t n=pwrite(fd,text+offset,size-offset,(off_t)offset); if(n<0 && errno==EINTR)continue; if(n<=0)break; offset+=(size_t)n; }
            if(offset==size) {
                f->pointer=zwlr_virtual_pointer_manager_v1_create_virtual_pointer(f->pointer_manager,f->c[CONTROL].seat);
                f->virtual_keyboard=zwp_virtual_keyboard_manager_v1_create_virtual_keyboard(f->keyboard_manager,f->c[CONTROL].seat);
                if(f->pointer && f->virtual_keyboard) { zwp_virtual_keyboard_v1_keymap(f->virtual_keyboard,WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1,fd,(uint32_t)size); result=0; }
            }
            close(fd);
        }
    }
    free(text); if(map)xkb_keymap_unref(map); xkb_context_unref(context); return result;
}
static void advance(struct fixture *f) {
    if(f->failed)return;
    if(f->c[CONTROL].registry_done && !f->devices) {
        if(!f->pointer_manager||!f->keyboard_manager||!f->capture_manager||!f->output||!f->c[CONTROL].seat||!f->c[CONTROL].shm) {fail(f,"control globals missing");return;}
        if(create_devices(f)) {fail(f,"virtual device setup");return;} f->devices=1;
    }
    if(f->c[HOST].registry_done && !f->im) {
        if(!f->im_manager||!f->c[HOST].seat||!f->c[HOST].compositor||!f->c[HOST].shm) {fail(f,"host globals missing");return;}
        f->im=zwp_input_method_manager_v2_get_input_method(f->im_manager,f->c[HOST].seat);
        zwp_input_method_v2_add_listener(f->im,&im_listener,f);
    }
    if(f->im && f->devices && f->c[APP].registry_done && f->keyboard && !f->app_created) {
        if(!f->wm||!f->text_manager||!f->c[APP].compositor||!f->c[APP].shm) {fail(f,"app globals missing");return;}
        f->text=zwp_text_input_manager_v3_get_text_input(f->text_manager,f->c[APP].seat);
        zwp_text_input_v3_add_listener(f->text,&text_listener,f);
        f->surface=wl_compositor_create_surface(f->c[APP].compositor);
        f->xdg_surface=xdg_wm_base_get_xdg_surface(f->wm,f->surface);
        xdg_surface_add_listener(f->xdg_surface,&surface_listener,f);
        f->toplevel=xdg_surface_get_toplevel(f->xdg_surface);
        xdg_toplevel_add_listener(f->toplevel,&toplevel_listener,f);
        xdg_toplevel_set_title(f->toplevel,"Guiyom isolated text-input witness");
        xdg_toplevel_set_app_id(f->toplevel,"guiyom-sway-test");
        wl_surface_commit(f->surface); f->app_created=1;
    }
    if(f->configured && f->keyboard_enter && f->text_enter && !f->enabled) {
        zwp_text_input_v3_enable(f->text);
        zwp_text_input_v3_set_cursor_rectangle(f->text,f->constrained_output?20:100,f->constrained_output?20:100,2,20);
        zwp_text_input_v3_commit(f->text); f->enabled=1;
    }
}

/* No dispatch occurs during open, so only these exact constructor owners can
 * exist on failure. Consume children, then owned queues, then connections. */
static void *open_failed(struct fixture *f) {
    for(int n=0;n<CLIENTS;++n) {
        if(f->c[n].bootstrap)wl_callback_destroy(f->c[n].bootstrap);
        if(f->c[n].registry)wl_registry_destroy(f->c[n].registry);
        if(f->c[n].queue)wl_event_queue_destroy(f->c[n].queue);
        if(f->c[n].display)wl_display_disconnect(f->c[n].display);
    }
    free(f);return NULL;
}
void *guiyom_sway_open(const char *socket,const char *artifacts,int foreign_queue_tags,int constrained_output) {
    if(!socket||socket[0]!='/'||!artifacts||artifacts[0]!='/'||strlen(artifacts)>=PATH_MAX||
       (foreign_queue_tags!=0&&foreign_queue_tags!=1)||
       (constrained_output!=0&&constrained_output!=1))return NULL;
    struct fixture *f=calloc(1,sizeof *f); if(!f)return NULL;
    strcpy(f->artifacts,artifacts);f->foreign_queue_tags=foreign_queue_tags;
    f->constrained_output=constrained_output;
    f->output_width=constrained_output?320:1280;f->output_height=constrained_output?240:720;
    for(int n=0;n<CLIENTS;++n) {
        struct client *c=&f->c[n];c->f=f;c->kind=n;
        c->display=wl_display_connect(socket);
        if(!c->display)return open_failed(f);
        struct wl_display *factory=c->display;void *wrapper=NULL;
        if(foreign_queue_tags&&n!=HOST) {
            c->queue=wl_display_create_queue_with_name(c->display,n==APP?"Sway App":"Sway Control");
            if(!c->queue)return open_failed(f);
            wrapper=wl_proxy_create_wrapper(c->display);
            if(!wrapper)return open_failed(f);
            wl_proxy_set_queue(wrapper,c->queue);factory=wrapper;
        }
        c->registry=wl_display_get_registry(factory);
        c->bootstrap=wl_display_sync(factory);
        if(wrapper)wl_proxy_wrapper_destroy(wrapper);
        if(!c->registry||!c->bootstrap)return open_failed(f);
        if(c->queue&&(wl_proxy_get_queue((struct wl_proxy*)c->registry)!=c->queue||
           wl_proxy_get_queue((struct wl_proxy*)c->bootstrap)!=c->queue))return open_failed(f);
        if(wl_registry_add_listener(c->registry,&registry_listener,c)||
           wl_callback_add_listener(c->bootstrap,&sync_listener,c))return open_failed(f);
    }
    return f;
}

/* One test-owned barrier queue; the default Guiyom queue stays undispatched.
 * All callbacks and reads still run on the same Ada serialized executor. */
static void late_control_done(void *data,struct wl_callback *cb,uint32_t serial) {
    struct fixture *f=data;(void)serial;
    if(!f->queue_hold || cb!=f->control_sync || f->barrier_admitted) {
        fail(f,"unexpected control barrier callback");return;
    }
    wl_callback_destroy(cb);f->control_sync=NULL;f->barrier_admitted=1;
    printf("SWAY_LATE_CONTROL_DONE\n");fflush(stdout);
}
static void late_host_done(void *data,struct wl_callback *cb,uint32_t serial) {
    struct fixture *f=data;(void)serial;
    if(!f->queue_hold || cb!=f->host_sync || !f->barrier_admitted || f->barrier_done) {
        fail(f,"unexpected host barrier callback");return;
    }
    wl_callback_destroy(cb);f->host_sync=NULL;f->barrier_done=1;
}
static const struct wl_callback_listener late_control_listener={.done=late_control_done};
static const struct wl_callback_listener late_host_listener={.done=late_host_done};
static int dispatch_held_barrier(struct fixture *f) {
    if(!f->barrier_queue || f->prepared_reads || f->dispatch_depth)return -1;
    if(f->barrier_admitted && !f->barrier_started) {
        f->host_sync=wl_display_sync(f->c[HOST].display);
        if(!f->host_sync)return -1;
        f->barrier_started=1;
        wl_proxy_set_queue((struct wl_proxy*)f->host_sync,f->barrier_queue);
        if(wl_callback_add_listener(f->host_sync,&late_host_listener,f))return -1;
    }
    ++f->dispatch_depth;
    int result=wl_display_dispatch_queue_pending(f->c[HOST].display,f->barrier_queue);
    --f->dispatch_depth;
    return result<0?-1:0;
}

/* Returns host/command/session readiness. Every successful prepare is balanced
 * before return. No host callback is dispatched here, including error paths. */
int guiyom_sway_wait(void *data,int command_fd,int session_fd,int timeout_ms) {
    struct fixture *f=data;struct pollfd p[5];int prepared[3]={0},host_pending=0,result=0;
    const char *error=NULL;int transport_failure=0;
    if(f->failed||timeout_ms<0||timeout_ms>100)return -1;
    if(f->dispatch_stopped)return local_wait(f,command_fd,session_fd,timeout_ms);
    if(!f->loss_armed) {
        for(int n=APP;n<CLIENTS;++n)if(dispatch_client(f,n)<0) {
            fail(f,"nonhost dispatch");return -1;
        }
        advance(f);if(f->failed)return -1;
    }
    for(int n=0;n<CLIENTS;++n) {
        p[n]=(struct pollfd){.fd=-1,.events=POLLIN};
        if(f->loss_armed && n!=HOST)continue;
        p[n].fd=wl_display_get_fd(f->c[n].display);
        struct wl_event_queue *queue=n==HOST&&f->queue_hold?f->barrier_queue:f->c[n].queue;
        if((queue?wl_display_prepare_read_queue(f->c[n].display,queue)
                 :wl_display_prepare_read(f->c[n].display))==0) {
            prepared[n]=1;++f->prepared_reads;
        } else if(n==HOST) {
            if(wl_display_get_error(f->c[n].display)) {error="host prepare error";transport_failure=1;goto cancel;}
            host_pending=1;
        } else {error="unexpected nonhost pending queue";goto cancel;}
        if(wl_display_flush(f->c[n].display)<0) {
            if(errno==EAGAIN)p[n].events|=POLLOUT;
            else {error="flush failure";transport_failure=(n==HOST);goto cancel;}
        }
    }
    p[3]=(struct pollfd){.fd=f->queue_hold?-1:command_fd,.events=POLLIN};
    p[4]=(struct pollfd){.fd=f->queue_hold?-1:session_fd,.events=POLLIN};
    if(f->queue_hold && f->barrier_admitted && !f->barrier_started)host_pending=1;
    int rc=poll(p,5,host_pending?0:timeout_ms);
    if(rc<0) {if(errno!=EINTR)error="poll failure";goto cancel;}
    for(int n=0;n<CLIENTS;++n) {
        if(p[n].revents&(POLLERR|POLLHUP|POLLNVAL)) {
            /* Obtain libwayland's actual transport error, not HUP as authority.
               Every other prepared read is still cancelled below. */
            if(f->loss_armed && n==HOST && prepared[n] &&
               (p[n].revents&(POLLIN|POLLHUP|POLLERR))) {
                prepared[n]=0;--f->prepared_reads;
                (void)wl_display_read_events(f->c[n].display);
            }
            error="display terminal poll event";transport_failure=(n==HOST && !(p[n].revents&POLLNVAL));goto cancel;
        }
        if(prepared[n]) {
            prepared[n]=0;--f->prepared_reads;
            if(p[n].revents&POLLIN) {
                if(wl_display_read_events(f->c[n].display)<0) {error="read failure";transport_failure=(n==HOST);goto cancel;}
                if(n==HOST)host_pending=1;
            } else wl_display_cancel_read(f->c[n].display);
        }
    }
    for(int n=3;n<5;++n)if(p[n].revents&(POLLERR|POLLHUP|POLLNVAL)) {
        error="registered source terminal event";goto cancel;
    }
    result=(host_pending?1:0)|((p[3].revents&POLLIN)?2:0)|((p[4].revents&POLLIN)?4:0);
cancel:
    for(int n=0;n<CLIENTS;++n)if(prepared[n]) {
        wl_display_cancel_read(f->c[n].display);--f->prepared_reads;
    }
    if(error) {
        if(transport_failure && expected_loss(f))return -2;
        fail(f,error);return -1;
    }
    return f->failed?-1:result;
}
int guiyom_sway_dispatch_host(void *data) {
    struct fixture *f=data;
    if(stopped_call(f)||f->failed)return -1;
    if(f->queue_hold)return dispatch_held_barrier(f);
    if(dispatch_client(f,HOST)<0) {
        if(expected_loss(f))return -2;
        fail(f,"host dispatch");return -1;
    }
    return 0;
}
int guiyom_sway_ready(void *data) {struct fixture *f=data;return f->failed||f->dispatch_stopped?-1:(f->active&&f->epoch&&f->keyboard_enter&&f->text_enter&&f->c[HOST].argb&&(f->c[HOST].capabilities&WL_SEAT_CAPABILITY_POINTER)?1:0);}
void *guiyom_sway_display(void *data) {return ((struct fixture*)data)->c[HOST].display;}
void *guiyom_sway_seat(void *data) {return ((struct fixture*)data)->c[HOST].seat;}
void *guiyom_sway_compositor(void *data) {return ((struct fixture*)data)->c[HOST].compositor;}
void *guiyom_sway_shm(void *data) {return ((struct fixture*)data)->c[HOST].shm;}
int guiyom_sway_pointer(void *data) {return !!(((struct fixture*)data)->c[HOST].capabilities&WL_SEAT_CAPABILITY_POINTER);}
int guiyom_sway_argb(void *data) {return ((struct fixture*)data)->c[HOST].argb;}
uint64_t guiyom_sway_epoch(void *data) {return ((struct fixture*)data)->epoch;}
uint64_t guiyom_sway_request(void *data) {struct fixture *f=data;if(guiyom_sway_ready(f)!=1||f->request==UINT64_MAX)return 0;f->request_valid=1;return ++f->request;}
int guiyom_sway_current(void *data,uint64_t epoch,uint64_t request) {struct fixture *f=data;if(f->failed||f->dispatch_stopped||f->unavailable||!(f->c[HOST].capabilities&WL_SEAT_CAPABILITY_POINTER))return 2;return f->request_valid&&f->active&&f->text_enter&&f->keyboard_enter&&f->enabled==1&&!f->pending_transition&&epoch==f->epoch&&request!=0&&request==f->request?0:1;}
static void popup_rectangle(void *data,struct zwp_input_popup_surface_v2 *popup,int32_t x,int32_t y,int32_t w,int32_t h) {(void)data;(void)popup;printf("SWAY_POPUP_RECT %d %d %d %d\n",x,y,w,h);}
static const struct zwp_input_popup_surface_v2_listener popup_listener={.text_input_rectangle=popup_rectangle};
int guiyom_sway_assign(void *data,void *surface,uint64_t epoch,uint64_t request,void **cookie) {
    struct fixture *f=data;*cookie=NULL;
    if(stopped_call(f))return 2;
    if(f->popup||guiyom_sway_current(f,epoch,request))return 1;
    f->popup_surface_id=wl_proxy_get_id(surface);
    f->popup=zwp_input_method_v2_get_input_popup_surface(f->im,surface);
    if(!f->popup)return 2;
    zwp_input_popup_surface_v2_add_listener(f->popup,&popup_listener,f);*cookie=f;return 0;
}
int guiyom_sway_retire(void *cookie,int terminal) {
    struct fixture *f=cookie;if(!f||!f->popup)return -1;
    if(terminal) {
        if(guiyom_sway_loss_state(f)<=0)return -1;
        wl_proxy_destroy((struct wl_proxy*)f->popup);++f->terminal_roles;
    } else {
        if(stopped_call(f))return -1;
        zwp_input_popup_surface_v2_destroy(f->popup);
    }
    f->popup=NULL;return 0;
}
int guiyom_sway_deactivate(void *data) {
    struct fixture *f=data;if(stopped_call(f)||f->failed||f->enabled!=1)return -1;
    /* Local request invalidation precedes the asynchronous done transition. */
    f->request_valid=0;f->enabled=2;zwp_text_input_v3_disable(f->text);zwp_text_input_v3_commit(f->text);return 0;
}
int guiyom_sway_active(void *data) {struct fixture *f=data;return f->failed?-1:f->active;}

/* Test-only input is marshalled solely to the private CONTROL connection.
 * No dispatch is performed here; the Ada owner pumps every completion. */
int guiyom_sway_key_witness(void *data, int phase) {
    struct fixture *f=data;
    static const uint32_t keys[3]={30,48,46}; /* evdev KEY_A, KEY_B, KEY_C */
    if(stopped_call(f) || f->failed || phase<1 || phase>3 || (unsigned)phase!=f->key_phase+1 ||
       !f->keyboard_enter || !f->text_enter || (phase>1 && f->key_events!=2))return -1;
    if(phase==1) {
        f->focus_guard=1;f->focus_enters=f->enters;f->focus_leaves=f->leaves;
    }
    if(f->enters!=f->focus_enters || f->leaves!=f->focus_leaves)return -1;
    f->key_phase=(unsigned)phase;f->key_events=0;f->expected_key=keys[phase-1];
    zwp_virtual_keyboard_v1_key(f->virtual_keyboard,(uint32_t)phase*1000,
                               f->expected_key,WL_KEYBOARD_KEY_STATE_PRESSED);
    zwp_virtual_keyboard_v1_key(f->virtual_keyboard,(uint32_t)phase*1000+1,
                               f->expected_key,WL_KEYBOARD_KEY_STATE_RELEASED);
    return 0;
}
int guiyom_sway_key_witness_done(void *data, int phase) {
    struct fixture *f=data;
    if(f->failed || !f->focus_guard || !f->keyboard_enter ||
       f->enters!=f->focus_enters || f->leaves!=f->focus_leaves ||
       phase<1 || phase>3 || f->key_phase!=(unsigned)phase)return -1;
    return f->key_events==2;
}

static void capture_buffer(void *data,struct zwlr_screencopy_frame_v1 *frame,uint32_t format,uint32_t w,uint32_t h,uint32_t stride) {
    struct image *i=data;if(image_create(i->f,i,i->f->c[CONTROL].shm,w,h,stride,format)) {fail(i->f,"capture bounded SHM admission");return;}
    zwlr_screencopy_frame_v1_copy(frame,i->buffer);
}
static void capture_flags(void *data,struct zwlr_screencopy_frame_v1 *frame,uint32_t flags) {(void)frame;struct image *i=data;i->flags=flags;if(flags&~ZWLR_SCREENCOPY_FRAME_V1_FLAGS_Y_INVERT)fail(i->f,"capture unknown flags");}
static void capture_ready(void *data,struct zwlr_screencopy_frame_v1 *frame,uint32_t hi,uint32_t lo,uint32_t nano) {
    (void)hi;(void)lo;(void)nano;struct image *i=data;
    i->done=1;zwlr_screencopy_frame_v1_destroy(frame);i->frame=NULL;
    struct fixture *f=i->f;
    if(f->constrained_output&&i==&f->captures[1]) {
        if(i->bytes>320u*240u*4u){fail(f,"diagnostic capture size");return;}
        if(!f->diagnostic.pixels) {
            f->diagnostic.pixels=malloc(i->bytes);f->diagnostic.bytes=i->bytes;
            if(!f->diagnostic.pixels){fail(f,"diagnostic capture allocation");return;}
        }
        if(f->diagnostic.bytes!=i->bytes){fail(f,"diagnostic capture size change");return;}
        memcpy(f->diagnostic.pixels,i->pixels,i->bytes);
        f->diagnostic.width=i->width;f->diagnostic.height=i->height;
        f->diagnostic.stride=i->stride;f->diagnostic.flags=i->flags;f->diagnostic.done=1;
    }
}
static void capture_failed(void *data,struct zwlr_screencopy_frame_v1 *frame) {struct image *i=data;(void)frame;fail(i->f,"capture failed");}
static const struct zwlr_screencopy_frame_v1_listener capture_listener={.buffer=capture_buffer,.flags=capture_flags,.ready=capture_ready,.failed=capture_failed};
int guiyom_sway_capture(void *data,int index) {
    struct fixture *f=data;if(stopped_call(f)||f->failed||index<0||index>2||f->captures[index].frame)return -1;
    if(f->foreign_buffers_frozen) {fail(f,"foreign capture during buffer audit");return -1;}
    struct image *i=&f->captures[index];
    if(i->pixels) {
        if(!i->done)return -1;
        wl_buffer_destroy(i->buffer);i->buffer=NULL;
        if(guiyom_sway_release_mapping(&i->pixels,&i->bytes,munmap)) {
            fail(f,"capture replacement mapping retained");return -1;
        }
        memset(i,0,sizeof *i);
    }
    i->f=f;
    i->frame=zwlr_screencopy_manager_v1_capture_output(f->capture_manager,0,f->output);
    if(!i->frame)return -1;
    zwlr_screencopy_frame_v1_add_listener(i->frame,&capture_listener,i);return 0;
}
int guiyom_sway_captured(void *data,int index) {struct fixture *f=data;return f->failed||index<0||index>2?-1:f->captures[index].done;}
static uint32_t pixel(const struct image *i,uint32_t x,uint32_t y) {
    if(i->flags&ZWLR_SCREENCOPY_FRAME_V1_FLAGS_Y_INVERT)y=i->height-1-y;
    return *(uint32_t*)((char*)i->pixels+(size_t)y*i->stride+x*4)&0xffffffu;
}
static int save_image(struct fixture *f,const struct image *i,int index) {
    char path[PATH_MAX];if(snprintf(path,sizeof path,"%s/capture-%d.ppm",f->artifacts,index)>=(int)sizeof path)return -1;
    FILE *out=fopen(path,"wx");if(!out)return -1;
    int error=fprintf(out,"P6\n%u %u\n255\n",i->width,i->height)<0;
    for(uint32_t y=0;y<i->height&&!error;++y)for(uint32_t x=0;x<i->width;++x) {uint32_t p=pixel(i,x,y);unsigned char rgb[3]={(unsigned char)(p>>16),(unsigned char)(p>>8),(unsigned char)p};if(fwrite(rgb,1,3,out)!=3){error=1;break;}}
    if(fclose(out))error=1;
    return error?-1:0;
}
void guiyom_sway_save_diagnostic(void *data) {
    struct fixture *f=data;
    if(f&&f->diagnostic.done&&f->diagnostic.pixels) {
        int result=save_image(f,&f->diagnostic,99);
        fprintf(stderr,"SWAY_DIAGNOSTIC capture=99 result=%d\n",result);
    }
}
int guiyom_sway_capture_matches(void *data,int index) {
    struct fixture *f=data;
    if(f->failed||index<0||index>2)return -1;
    struct image *i=&f->captures[index],*base=&f->captures[0];
    if(!i->done || (index && !base->done))return -1;
    if(i->width!=f->output_width||i->height!=f->output_height)return -1;
    uint32_t count=0,white=0,dark=0,minx=f->output_width,miny=f->output_height,maxx=0,maxy=0;
    for(uint32_t y=0;y<f->output_height;++y)for(uint32_t x=0;x<f->output_width;++x) {
        uint32_t q=pixel(i,x,y);
        if(index==0) { if(q==0x203040)++count; }
        else if(q!=pixel(base,x,y)) { ++count;if(x<minx)minx=x;if(x>maxx)maxx=x;if(y<miny)miny=y;if(y>maxy)maxy=y;if(q==0xffffff)++white;if(q<0x202020)++dark; }
    }
    if(index==0)return count>(f->output_width-80)*(f->output_height-70);
    if(index==2)return count==0;
    return count>=240u*192u/2&&maxx-minx+1==240&&maxy-miny+1==192&&white>240u*192u/2&&dark>20;
}
/* Black-box test observation only. The callback identity, not the cue shape,
 * decides whether the requested row was actually selected. No storage access. */
static int focus_bounds(struct fixture *f,uint32_t *x,uint32_t *y,struct guiyom_sway_cue *observed) {
    if(!f->constrained_output || guiyom_sway_capture_matches(f,1)!=1)return 0;
    const struct image *base=&f->captures[0],*menu=&f->captures[1];
    uint32_t px=f->output_width,py=f->output_height,pr=0,pb=0;
    for(uint32_t row=0;row<f->output_height;++row)for(uint32_t col=0;col<f->output_width;++col)
        if(pixel(menu,col,row)!=pixel(base,col,row)) {
            if(col<px)px=col;if(col>pr)pr=col;
            if(row<py)py=row;if(row>pb)pb=row;
        }
    struct guiyom_sway_cue cue;
    if(!guiyom_sway_capture_cue(menu->pixels,menu->bytes,menu->width,menu->height,
       menu->stride,!!(menu->flags&ZWLR_SCREENCOPY_FRAME_V1_FLAGS_Y_INVERT),px,py,pr,pb,&cue))return 0;
    *x=cue.x;*y=cue.y;if(observed)*observed=cue;return 1;
}
int guiyom_sway_focus_capture_ready(void *data) {
    struct fixture *f=data;uint32_t x,y;
    return f->failed?-1:focus_bounds(f,&x,&y,NULL);
}
int guiyom_sway_select_captured_row(void *data) {
    struct fixture *f=data;
    if(stopped_call(f) || f->failed || f->click_sent || guiyom_sway_key_witness_done(f,2)!=1 ||
       guiyom_sway_capture_matches(f,1)!=1)return -1;
    const struct image *base=&f->captures[0],*menu=&f->captures[1];
    uint32_t minx=f->output_width,miny=f->output_height,maxx=0,maxy=0;
    uint32_t inkx=f->output_width,inky=f->output_height,inkright=0,inkbottom=0,ink=0;
    for(uint32_t y=0;y<f->output_height;++y)for(uint32_t x=0;x<f->output_width;++x) {
        uint32_t q=pixel(menu,x,y);
        if(q==pixel(base,x,y))continue;
        if(x<minx)minx=x;
        if(x>maxx)maxx=x;
        if(y<miny)miny=y;
        if(y>maxy)maxy=y;
        if(q<0x202020) {
            ++ink;
            if(x<inkx)inkx=x;
            if(x>inkright)inkright=x;
            if(y<inky)inky=y;
            if(y>inkbottom)inkbottom=y;
        }
    }
    /* This fixture has one known label only. Reject border/noise/other-row
       classifications rather than guessing the viewport center. */
    if(!f->constrained_output && (ink<20 || inkx<=minx || inky<=miny || inkright>=maxx || inkbottom>=maxy ||
       inkright-inkx<20 || inkright-inkx>200 || inkbottom-inky<4 ||
       inkbottom-inky>32 || inkbottom-miny>48))return -1;
    uint32_t x=inkx+(inkright-inkx)/2,y=inky+(inkbottom-inky)/2;
    if(f->scroll_input_kind==4) {
        if(f->wheel_stage!=4||!guiyom_sway_clip_hit(f->wheel_baseline,menu->pixels,
           f->clip_reference,1,&x,&y))return -1;
        printf("SWAY_CLIPPED_TARGET side=inside source=%u,%u point=%u,%u edge=%u surface=%u\n",
            x,y+120,x,y,f->clip_reference.viewport_top,f->popup_surface_id);fflush(stdout);
    } else if(f->constrained_output) {
        struct guiyom_sway_cue cue;
        if(!focus_bounds(f,&x,&y,&cue))return -1;
        printf("SWAY_FOCUS_CUE bounds=%u,%u,%u,%u hit=%u,%u closed=1 enclosed_ink=1\n",
               cue.left,cue.top,cue.right,cue.bottom,x,y);fflush(stdout);
    }
    printf("SWAY_POINTER_TARGET popup=%u,%u,%u,%u ink=%u,%u,%u,%u click=%u,%u\n",
           minx,miny,maxx,maxy,inkx,inky,inkright,inkbottom,x,y);fflush(stdout);
    f->click_sent=1;
    zwlr_virtual_pointer_v1_motion_absolute(f->pointer,2500,x,y,f->output_width,f->output_height);
    zwlr_virtual_pointer_v1_frame(f->pointer);
    zwlr_virtual_pointer_v1_button(f->pointer,2501,0x110,WL_POINTER_BUTTON_STATE_PRESSED);
    zwlr_virtual_pointer_v1_frame(f->pointer);
    zwlr_virtual_pointer_v1_button(f->pointer,2502,0x110,WL_POINTER_BUTTON_STATE_RELEASED);
    zwlr_virtual_pointer_v1_frame(f->pointer);
    return 0;
}
/* Fixed three-stage native-wheel experiment. Callback bodies only record
 * receipts; HOST sync admission is explicitly performed by the Ada Turn owner. */
static void wheel_control_done(void *data,struct wl_callback *cb,uint32_t serial) {
    struct fixture *f=data;(void)serial;
    if(cb!=f->wheel_control||f->wheel_fence!=1){fail(f,"wheel control receipt");return;}
    wl_callback_destroy(cb);f->wheel_control=NULL;f->wheel_fence=2;
    if(f->scroll_input_kind==3){printf("SWAY_PRESS_CONTROL_DONE stage=%d\n",f->wheel_stage);fflush(stdout);}
}
static void input_fence_complete(struct fixture *f) {
    if(f->scroll_input_kind==3&&(!f->press_host_done||!f->press_app_done))return;
    f->wheel_fence=4;
    printf("SWAY_%s_DELIVERED stage=%d surface=%u\n",f->scroll_input_kind==3?"PRESS":"WHEEL",
        f->wheel_stage,f->popup_surface_id);fflush(stdout);
}
static void wheel_host_done(void *data,struct wl_callback *cb,uint32_t serial) {
    struct fixture *f=data;(void)serial;
    if(cb!=f->wheel_host||f->wheel_fence!=3){fail(f,"wheel host receipt");return;}
    wl_callback_destroy(cb);f->wheel_host=NULL;f->press_host_done=1;
    input_fence_complete(f);
}
static void press_app_done(void *data,struct wl_callback *cb,uint32_t serial) {
    struct fixture *f=data;(void)serial;
    if(cb!=f->press_app_sync||f->wheel_fence!=3||f->scroll_input_kind!=3){fail(f,"press APP receipt");return;}
    wl_callback_destroy(cb);f->press_app_sync=NULL;f->press_app_done=1;
    printf("SWAY_PRESS_APP_DONE stage=%d enters=%u buttons=%u\n",f->wheel_stage,f->app_pointer_enters,f->app_pointer_buttons);fflush(stdout);
    input_fence_complete(f);
}
static const struct wl_callback_listener press_app_listener={.done=press_app_done};
static const struct wl_callback_listener wheel_control_listener={.done=wheel_control_done};
static const struct wl_callback_listener wheel_host_listener={.done=wheel_host_done};
static int wheel_image(struct fixture *f) {
    const struct image *i=&f->captures[1];
    /* This narrow owned scene rejects other capture layouts, not a product limit. */
    return i->done&&!i->frame&&i->width==320&&i->height==240&&i->stride==1280&&
        i->bytes==307200&&i->flags==0&&guiyom_sway_capture_matches(f,1)==1;
}
int guiyom_sway_scroll_input_request(void *data,int stage,int kind) {
    struct fixture *f=data;
    if(stopped_call(f)||f->failed||!f->constrained_output||!wheel_image(f)||
       f->wheel_control||f->wheel_host||f->prepared_reads||f->dispatch_depth||
       stage<0||stage>(kind==4?3:2)||stage!=f->wheel_stage||f->wheel_fence||
       (kind<0||kind>4||kind==3)||(stage&&kind!=f->scroll_input_kind))return -1;
    if(stage==0) {
        struct guiyom_sway_wheel_motif m;
        if(!guiyom_sway_wheel_motif(f->captures[1].pixels,&m))return -1;
        f->scroll_input_kind=kind;
        unsigned x=m.left+(m.right-m.left)/2,y=m.top+1;
        if(kind==1) {
            struct guiyom_sway_disabled_target disabled;
            if(!guiyom_sway_disabled_target(f->captures[1].pixels,&disabled))return -1;
            x=disabled.x;y=disabled.y;
        }
        zwlr_virtual_pointer_v1_motion_absolute(f->pointer,kind==4?3200:kind==1?2800:kind==2?3000:2600,x,y,320,240);
        zwlr_virtual_pointer_v1_frame(f->pointer);
    } else {
        int direction=kind==4?(stage==1?3:stage==2?-1:1):(stage==1?1:-1)*(kind==2?3:1);
        uint32_t timestamp=kind==4?3200+(uint32_t)stage*10:(kind==2?3000:2600)+(uint32_t)stage;
        if(kind==1) {
            unsigned x,y,l,t,r,b;
            if(stage==1) {
                struct guiyom_sway_disabled_target disabled;
                if(!guiyom_sway_disabled_target(f->captures[1].pixels,&disabled))return -1;
                x=disabled.x;y=disabled.y;l=disabled.left;t=disabled.top;r=disabled.right;b=disabled.bottom;
            } else {
                struct guiyom_sway_wheel_motif m;
                if(!guiyom_sway_wheel_motif(f->captures[1].pixels,&m))return -1;
                l=m.left;r=m.right;t=m.top+1;b=t;x=l+(r-l)/2;y=t;
                if(pixel(&f->captures[1],x,y)!=0x00ff00)return -1;
            }
            timestamp=2800+(uint32_t)stage*10;
            printf("SWAY_NEGATIVE_TARGET stage=%d kind=%s bounds=%u,%u,%u,%u point=%u,%u surface=%u\n",
                stage,stage==1?"disabled":"separator",l,t,r,b,x,y,f->popup_surface_id);fflush(stdout);
            /* Source-ordered non-activating wheel follows both real buttons.
             * Its later raster translation witnesses downstream FIFO progress. */
            zwlr_virtual_pointer_v1_motion_absolute(f->pointer,timestamp,x,y,320,240);
            zwlr_virtual_pointer_v1_frame(f->pointer);
            zwlr_virtual_pointer_v1_button(f->pointer,timestamp+1,0x110,WL_POINTER_BUTTON_STATE_PRESSED);
            zwlr_virtual_pointer_v1_frame(f->pointer);
            zwlr_virtual_pointer_v1_button(f->pointer,timestamp+2,0x110,WL_POINTER_BUTTON_STATE_RELEASED);
            zwlr_virtual_pointer_v1_frame(f->pointer);
            timestamp+=3;
        }
        if(kind==4&&stage==2) {
            unsigned x,y;
            if(!guiyom_sway_clip_hit(f->wheel_baseline,f->captures[1].pixels,
               f->clip_reference,0,&x,&y))return -1;
            printf("SWAY_CLIPPED_TARGET side=outside source=%u,%u point=%u,%u edge=%u surface=%u\n",
                x,y+120,x,y,f->clip_reference.viewport_top,f->popup_surface_id);fflush(stdout);
            zwlr_virtual_pointer_v1_motion_absolute(f->pointer,3220,x,y,320,240);
            zwlr_virtual_pointer_v1_frame(f->pointer);
            zwlr_virtual_pointer_v1_button(f->pointer,3221,0x110,WL_POINTER_BUTTON_STATE_PRESSED);
            zwlr_virtual_pointer_v1_frame(f->pointer);
            zwlr_virtual_pointer_v1_button(f->pointer,3222,0x110,WL_POINTER_BUTTON_STATE_RELEASED);
            zwlr_virtual_pointer_v1_frame(f->pointer);
            const struct guiyom_sway_clip_reference c=f->clip_reference;
            x=c.left+(c.right-c.left)/2;y=c.witness_top+(c.witness_bottom-c.witness_top)/2-120;
            printf("SWAY_CLIPPED_SENTINEL point=%u,%u surface=%u\n",x,y,f->popup_surface_id);fflush(stdout);
            zwlr_virtual_pointer_v1_motion_absolute(f->pointer,3223,x,y,320,240);
            zwlr_virtual_pointer_v1_frame(f->pointer);
            timestamp=3224;
        }
        zwlr_virtual_pointer_v1_axis_source(f->pointer,WL_POINTER_AXIS_SOURCE_WHEEL);
        zwlr_virtual_pointer_v1_axis_discrete(f->pointer,timestamp,
            WL_POINTER_AXIS_VERTICAL_SCROLL,wl_fixed_from_int(direction*10),direction);
        zwlr_virtual_pointer_v1_frame(f->pointer);
    }
    printf("SWAY_WHEEL_SENT stage=%d sign=%d surface=%u\n",stage,
        stage==0?0:kind==4?(stage==2?1:-1):stage==1?-1:1,f->popup_surface_id);fflush(stdout);
    f->wheel_control=wl_display_sync(f->c[CONTROL].display);
    if(!f->wheel_control)return -1;
    f->wheel_fence=1;
    return wl_callback_add_listener(f->wheel_control,&wheel_control_listener,f);
}
int guiyom_sway_wheel_fence(void *data,int admit_host) {
    struct fixture *f=data;
    if(stopped_call(f)||f->failed||f->wheel_stage>(f->scroll_input_kind==3||f->scroll_input_kind==4?3:2)||f->wheel_fence<1)return -1;
    if(admit_host) {
        if(f->wheel_fence!=2||f->wheel_host||f->prepared_reads||f->dispatch_depth)return -1;
        f->wheel_host=wl_display_sync(f->c[HOST].display);
        if(!f->wheel_host)return -1;
        f->wheel_fence=3;
        if(wl_callback_add_listener(f->wheel_host,&wheel_host_listener,f))return -1;
        if(f->scroll_input_kind==3) {
            f->press_app_sync=wl_display_sync(f->c[APP].display);
            if(!f->press_app_sync||wl_callback_add_listener(f->press_app_sync,&press_app_listener,f))return -1;
        }
    }
    return f->wheel_fence;
}
int guiyom_sway_wheel_sample(void *data,int stage) {
    struct fixture *f=data;struct guiyom_sway_wheel_motif m;
    if(f->failed||stage!=f->wheel_stage||stage<0||stage>(f->scroll_input_kind==4?3:2)||f->wheel_fence!=4||
       !wheel_image(f))return -1;
    const uint32_t *pixels=f->captures[1].pixels;
    /* Actual popup bounds are obtained from the captured output, not the app caret. */
    unsigned px=320,py=240,pr=0,pb=0;
    for(unsigned y=0;y<240;++y)for(unsigned x=0;x<320;++x)
        if(pixel(&f->captures[1],x,y)!=pixel(&f->captures[0],x,y)){
            if(x<px)px=x;if(x>pr)pr=x;if(y<py)py=y;if(y>pb)pb=y;
        }
    if(pr<px||pb<py||pr-px+1!=240||pb-py+1!=192)return -1;
    int shift=0;
    if(f->scroll_input_kind==2||f->scroll_input_kind==4) {
        if(stage==0) {
            if(f->wheel_baseline||!guiyom_sway_clip_reference(pixels,py,&f->clip_reference))return -1;
            if(f->scroll_input_kind==4) {
                uint32_t x,y;
                if(!focus_bounds(f,&x,&y,&f->clip_cue))return -1;
                const struct guiyom_sway_clip_reference c=f->clip_reference;
                const struct guiyom_sway_cue q=f->clip_cue;
                if(c.left<=q.left||c.right>=q.right||c.top<=q.top||c.bottom>=q.bottom)return -1;
                printf("SWAY_CLIPPED_CUE bounds=%u,%u,%u,%u expected=3 closed=1 enclosed_ink=1\n",
                    q.left,q.top,q.right,q.bottom);fflush(stdout);
            }
            f->wheel_baseline=malloc(307200);if(!f->wheel_baseline)return -1;
            memcpy(f->wheel_baseline,pixels,307200);
            const struct guiyom_sway_clip_reference c=f->clip_reference;
            printf("SWAY_CLIP_REFERENCE popup=%u,%u,%u,%u edge=%u split=%u,%u,%u,%u witness=%u,%u,%u,%u\n",
                px,py,pr,pb,c.viewport_top,c.left,c.top,c.right,c.bottom,
                c.left,c.witness_top,c.right,c.witness_bottom);fflush(stdout);
        } else if(f->scroll_input_kind==4) {
            unsigned distance=stage==2?80:120;
            if(!guiyom_sway_clip_sample_shift(f->wheel_baseline,pixels,f->clip_reference,distance))return 0;
            shift=stage==1?-120:stage==2?40:-40;
        } else if(stage==1) {
            if(!guiyom_sway_clip_sample(f->wheel_baseline,pixels,f->clip_reference))return 0;
            shift=-120;
        } else {
            for(unsigned n=0;n<320*240;++n)
                if((pixels[n]&0xffffffu)!=(f->wheel_baseline[n]&0xffffffu))return 0;
            shift=120;
        }
        const struct guiyom_sway_clip_reference c=f->clip_reference;
        unsigned distance=f->scroll_input_kind==4?(stage==0?0:stage==2?80:120):(stage==1?120:0);
        m=(struct guiyom_sway_wheel_motif){c.left,c.witness_top-distance,
            c.right,c.witness_bottom-distance};
    } else {
        if(!guiyom_sway_wheel_motif(pixels,&m))return 0;
        if(stage==0) {
            if(f->wheel_baseline)return -1;
            f->wheel_baseline=malloc(307200);if(!f->wheel_baseline)return -1;
            memcpy(f->wheel_baseline,pixels,307200);f->wheel_motif=m;
        } else if(stage==1) {
            if(!guiyom_sway_wheel_translation(f->wheel_baseline,pixels,f->wheel_motif,-1,&shift))return 0;
            /* Complete motif remains strictly inside the observed popup; no clipping claim. */
            f->wheel_shift=shift;
        } else {
            const struct guiyom_sway_wheel_motif b=f->wheel_motif;
            if(m.left!=b.left||m.right!=b.right||m.top!=b.top||m.bottom!=b.bottom)return 0;
            for(unsigned y=m.top;y<=m.bottom;++y)for(unsigned x=m.left;x<=m.right;++x)
                if((pixels[y*320+x]&0xffffffu)!=(f->wheel_baseline[y*320+x]&0xffffffu))return 0;
            shift=-f->wheel_shift;if(shift<1||shift>64)return -1;
        }
    }
    if(m.left<px+4||m.right+4>pr||m.top<py+4||m.bottom+4>pb)return -1;
    if(save_image(f,&f->captures[1],10+stage))return -1;
    printf("SWAY_WHEEL_ACCEPT stage=%d shift=%d motif=%u,%u,%u,%u %s=1\n",
        stage,shift,m.left,m.top,m.right,m.bottom,
        f->scroll_input_kind==1||f->scroll_input_kind==4?"wheel_segment_stationary":"stationary");fflush(stdout);
    f->wheel_stage++;f->wheel_fence=0;return 1;
}
/* Owned APP observes routing only. It never activates anything or compensates
 * for an orphan release; a nonzero count is latched for failure after cleanup. */
static void app_pointer_enter(void *data,struct wl_pointer *p,uint32_t serial,struct wl_surface *surface,wl_fixed_t x,wl_fixed_t y) {
    struct fixture *f=data;(void)serial;(void)x;(void)y;
    if(p!=f->app_pointer||surface!=f->surface||f->app_pointer_enters==UINT_MAX){fail(f,"APP pointer enter");return;}
    ++f->app_pointer_enters;printf("SWAY_APP_POINTER_ENTER count=%u\n",f->app_pointer_enters);fflush(stdout);
}
static void app_pointer_leave(void *data,struct wl_pointer *p,uint32_t serial,struct wl_surface *surface) {
    struct fixture *f=data;(void)serial;
    if(p!=f->app_pointer||surface!=f->surface||f->app_pointer_leaves==UINT_MAX){fail(f,"APP pointer leave");return;}
    ++f->app_pointer_leaves;
}
static void app_pointer_motion(void *data,struct wl_pointer *p,uint32_t time,wl_fixed_t x,wl_fixed_t y) {
    (void)data;(void)p;(void)time;(void)x;(void)y;
}
static void app_pointer_button(void *data,struct wl_pointer *p,uint32_t serial,uint32_t time,uint32_t button,uint32_t state) {
    struct fixture *f=data;(void)serial;
    if(p!=f->app_pointer||f->app_pointer_buttons==UINT_MAX){fail(f,"APP pointer button overflow");return;}
    ++f->app_pointer_buttons;
    printf("SWAY_APP_POINTER_BUTTON time=%u button=%u state=%u count=%u\n",time,button,state,f->app_pointer_buttons);fflush(stdout);
}
static void app_pointer_axis(void *data,struct wl_pointer *p,uint32_t time,uint32_t axis,wl_fixed_t value) {(void)data;(void)p;(void)time;(void)axis;(void)value;}
static void app_pointer_frame(void *data,struct wl_pointer *p) {(void)data;(void)p;}
static void app_pointer_source(void *data,struct wl_pointer *p,uint32_t source) {(void)data;(void)p;(void)source;}
static void app_pointer_stop(void *data,struct wl_pointer *p,uint32_t time,uint32_t axis) {(void)data;(void)p;(void)time;(void)axis;}
static void app_pointer_discrete(void *data,struct wl_pointer *p,uint32_t axis,int32_t discrete) {(void)data;(void)p;(void)axis;(void)discrete;}
static const struct wl_pointer_listener app_pointer_listener={.enter=app_pointer_enter,.leave=app_pointer_leave,
    .motion=app_pointer_motion,.button=app_pointer_button,.axis=app_pointer_axis,.frame=app_pointer_frame,
    .axis_source=app_pointer_source,.axis_stop=app_pointer_stop,.axis_discrete=app_pointer_discrete};
int guiyom_sway_press_request(void *data,int stage) {
    struct fixture *f=data;uint32_t x,y;
    if(stopped_call(f)||f->failed||!f->constrained_output||f->prepared_reads||f->dispatch_depth||
       f->wheel_fence||f->wheel_control||f->wheel_host||f->press_app_sync||stage<0||stage>3||stage!=f->wheel_stage||(stage&&f->scroll_input_kind!=3))return -1;
    if(stage==0) {
        if(f->app_pointer||!f->popup||!(f->c[APP].capabilities&WL_SEAT_CAPABILITY_POINTER))return -1;
        f->scroll_input_kind=3;f->app_pointer=wl_seat_get_pointer(f->c[APP].seat);
        if(!f->app_pointer||wl_pointer_add_listener(f->app_pointer,&app_pointer_listener,f))return -1;
        zwlr_virtual_pointer_v1_motion_absolute(f->pointer,3100,300,220,320,240);
        zwlr_virtual_pointer_v1_frame(f->pointer);
    } else if(stage==1) {
        if(!f->popup||!focus_bounds(f,&x,&y,&f->press_cue))return -1;
        printf("SWAY_PRESS_TARGET cue=%u,%u,%u,%u point=%u,%u surface=%u\n",f->press_cue.left,
            f->press_cue.top,f->press_cue.right,f->press_cue.bottom,x,y,f->popup_surface_id);fflush(stdout);
        zwlr_virtual_pointer_v1_motion_absolute(f->pointer,3101,x,y,320,240);
        zwlr_virtual_pointer_v1_frame(f->pointer);
    } else {
        if(stage==2&&!f->popup)return -1;
        if(stage==3) {
            if(f->popup||guiyom_sway_capture_matches(f,2)!=1||save_image(f,&f->captures[2],12))return -1;
            printf("SWAY_PRESS_RESTORED before_release=1 popup_live=0\n");fflush(stdout);
        }
        zwlr_virtual_pointer_v1_button(f->pointer,3100+(uint32_t)stage,0x110,
            stage==2?WL_POINTER_BUTTON_STATE_PRESSED:WL_POINTER_BUTTON_STATE_RELEASED);
        zwlr_virtual_pointer_v1_frame(f->pointer);
    }
    f->press_host_done=0;f->press_app_done=0;
    printf("SWAY_PRESS_SENT stage=%d surface=%u\n",stage,f->popup_surface_id);fflush(stdout);
    f->wheel_control=wl_display_sync(f->c[CONTROL].display);
    if(!f->wheel_control)return -1;
    f->wheel_fence=1;
    return wl_callback_add_listener(f->wheel_control,&wheel_control_listener,f);
}
int guiyom_sway_press_sample(void *data,int stage) {
    struct fixture *f=data;
    if(f->failed||f->scroll_input_kind!=3||stage!=f->wheel_stage||stage<0||stage>3||f->wheel_fence!=4)return -1;
    if(stage==0) {
        if(!f->app_pointer_enters||f->app_pointer_buttons)return -1;
        printf("SWAY_PRESS_APP_BASELINE enters=%u buttons=0\n",f->app_pointer_enters);
    } else if(stage<3) {
        struct guiyom_sway_cue c=f->press_cue;uint32_t x,y;
        if(stage==1) {
            if(!focus_bounds(f,&x,&y,&c))return 0;
            if(c.left!=f->press_cue.left||c.top!=f->press_cue.top||c.right!=f->press_cue.right||c.bottom!=f->press_cue.bottom)return -1;
        } else {
            /* Button_Base pointer press requests Hide_Indicator. Keep the
             * immutable pre-press cue ROI, not a newly discovered yellow row. */
            if(guiyom_sway_capture_matches(f,1)!=1)return 0;
        }
        unsigned yellow=0,ink=0;
        for(unsigned row=c.top+3;row+3<=c.bottom;++row)for(unsigned col=c.left+3;col+3<=c.right;++col) {
            uint32_t q=pixel(&f->captures[1],col,row);if(q==0xffff00)++yellow;if(q<0x202020)++ink;
        }
        if(stage==1&&yellow)return -1;
        if(stage==2&&(yellow<100||ink<12))return 0;
        if(save_image(f,&f->captures[1],9+stage))return -1;
        printf("SWAY_PRESS_CAPTURE stage=%d yellow=%u ink=%u\n",stage,yellow,ink);
    } else printf("SWAY_PRESS_RELEASE_COMPLETE app_buttons=%u\n",f->app_pointer_buttons);
    fflush(stdout);++f->wheel_stage;f->wheel_fence=0;return 1;
}
int guiyom_sway_press_app_buttons(void *data) {
    struct fixture *f=data;return f->failed||f->app_pointer_buttons>INT_MAX?-1:(int)f->app_pointer_buttons;
}
int guiyom_sway_begin_late(void *data) {
    struct fixture *f=data;
    if(stopped_call(f)||f->failed||f->barrier_queue||f->queue_hold||!f->popup||
       f->prepared_reads||f->dispatch_depth||!f->request_valid)return -1;
    f->barrier_queue=wl_display_create_queue(f->c[HOST].display);
    if(!f->barrier_queue)return -1;
    f->queue_hold=1;f->held_mode=1;
    printf("SWAY_LATE_HOLD surface=%u epoch=%llu request=%llu\n",f->popup_surface_id,
           (unsigned long long)f->epoch,(unsigned long long)f->request);fflush(stdout);
    if(guiyom_sway_select_captured_row(f))return -1;
    f->control_sync=wl_display_sync(f->c[CONTROL].display);
    if(!f->control_sync)return -1;
    return wl_callback_add_listener(f->control_sync,&late_control_listener,f);
}
static int held_ready(struct fixture *f) {
    if(f->failed||!f->queue_hold||!f->barrier_queue||f->prepared_reads||f->dispatch_depth)return -1;
    if(!f->barrier_done)return 0;
    if(!f->barrier_admitted||f->control_sync||f->host_sync)return -1;
    /* Private sync alone is not the pointer oracle. The supervisor also audits
       exact undiscarded default pointer events in the later dispatch interval. */
    if(wl_display_prepare_read(f->c[HOST].display)==0) {
        wl_display_cancel_read(f->c[HOST].display);return -1;
    }
    if(errno!=EAGAIN||wl_display_get_error(f->c[HOST].display))return -1;
    return 1;
}
/* Public registered-fd observation only: never consume or synthesize wakeup. */
int guiyom_sway_fd_ready(void *data,int fd) {
    struct fixture *f=data;struct pollfd p={.fd=fd,.events=POLLIN};
    if(f->failed||f->prepared_reads||f->dispatch_depth||fd<0)return -1;
    int result=poll(&p,1,0);
    if(result<0||(p.revents&(POLLERR|POLLHUP|POLLNVAL))) {
        fail(f,"registered readiness observation failed");return -1;
    }
    return !!(p.revents&POLLIN);
}
int guiyom_sway_pressed_hold(void *data) {
    struct fixture *f=data;
    if(stopped_call(f)||f->failed||f->barrier_queue||f->queue_hold||!f->popup||
       f->prepared_reads||f->dispatch_depth||!f->request_valid||
       f->scroll_input_kind!=3||f->wheel_stage!=3||f->wheel_fence)return -1;
    f->barrier_queue=wl_display_create_queue(f->c[HOST].display);
    if(!f->barrier_queue)return -1;
    f->queue_hold=1;f->held_mode=3;
    printf("SWAY_PRESSED_HOLD surface=%u epoch=%llu request=%llu\n",f->popup_surface_id,
           (unsigned long long)f->epoch,(unsigned long long)f->request);fflush(stdout);
    zwlr_virtual_pointer_v1_button(f->pointer,3104,272,WL_POINTER_BUTTON_STATE_RELEASED);
    zwlr_virtual_pointer_v1_frame(f->pointer);
    f->control_sync=wl_display_sync(f->c[CONTROL].display);
    return f->control_sync?wl_callback_add_listener(f->control_sync,&late_control_listener,f):-1;
}
int guiyom_sway_pressed_ready(void *data) {
    struct fixture *f=data;
    if(f->held_mode!=3||!f->popup||!f->request_valid)return -1;
    return held_ready(f);
}
int guiyom_sway_pressed_dispatch(void *data) {
    struct fixture *f=data;
    if(f->held_mode!=3||held_ready(f)!=1||!f->popup||!f->request_valid)return -1;
    f->queue_hold=0;
    printf("SWAY_PRESSED_DISPATCH_BEGIN surface=%u\n",f->popup_surface_id);fflush(stdout);
    if(guiyom_sway_dispatch_host(f))return -1;
    printf("SWAY_PRESSED_DISPATCH_END surface=%u\n",f->popup_surface_id);fflush(stdout);
    return 0;
}
int guiyom_sway_pressed_live(void *data) {
    struct fixture *f=data;
    return !f->failed&&!f->dispatch_stopped&&f->popup&&f->request_valid&&
           !f->prepared_reads&&!f->dispatch_depth&&!wl_display_get_error(f->c[HOST].display);
}
int guiyom_sway_late_ready(void *data) {
    struct fixture *f=data;
    if(f->held_mode!=1||!f->popup)return -1;
    int result=held_ready(f);
    if(result==1) {printf("SWAY_LATE_BARRIER surface=%u prepared=0 depth=0\n",f->popup_surface_id);fflush(stdout);}
    return result;
}
int guiyom_sway_invalidate_late(void *data,uint64_t epoch,uint64_t request) {
    struct fixture *f=data;
    if(!f->queue_hold||!f->barrier_done||f->prepared_reads||f->dispatch_depth||
       guiyom_sway_current(f,epoch,request)!=0)return -1;
    f->request_valid=0;return 0;
}
static int dispatch_held(struct fixture *f,const char *kind) {
    if(f->failed||!f->queue_hold||!f->barrier_done||f->request_valid||
       f->popup||f->prepared_reads||f->dispatch_depth)return -1;
    f->queue_hold=0;
    printf("SWAY_%s_DISPATCH_BEGIN surface=%u\n",kind,f->popup_surface_id);fflush(stdout);
    if(guiyom_sway_dispatch_host(f))return -1;
    printf("SWAY_%s_DISPATCH_END surface=%u\n",kind,f->popup_surface_id);fflush(stdout);
    return 0;
}
int guiyom_sway_dispatch_late(void *data) {
    struct fixture *f=data;
    if(f->held_mode!=1)return -1;
    return dispatch_held(f,"LATE");
}
int guiyom_sway_finish_hold(void *data) {
    struct fixture *f=data;
    if(f->failed||f->queue_hold||!f->barrier_queue||!f->barrier_done||
       f->control_sync||f->host_sync||f->prepared_reads||f->dispatch_depth)return -1;
    wl_event_queue_destroy(f->barrier_queue);f->barrier_queue=NULL;
    f->foreign_buffers_frozen=0;return 0;
}
static uint32_t image_id(const struct image *i) {
    return i->buffer?wl_proxy_get_id((struct wl_proxy*)i->buffer):0;
}
static int foreign_buffers_stable(struct fixture *f) {
    if(!f->foreign_queue_tags||!f->c[APP].queue||!f->c[CONTROL].queue||
       image_id(&f->app_image)!=f->foreign_buffer_ids[0]||
       wl_proxy_get_queue((struct wl_proxy*)f->app_image.buffer)!=f->c[APP].queue)return 0;
    for(int n=0;n<3;++n)
        if(f->captures[n].frame||image_id(&f->captures[n])!=f->foreign_buffer_ids[n+1]||
           (f->captures[n].buffer&&wl_proxy_get_queue((struct wl_proxy*)f->captures[n].buffer)!=f->c[CONTROL].queue))return 0;
    return 1;
}
static void buffer_fence_done(void *data,struct wl_callback *cb,uint32_t serial) {
    struct fixture *f=data;(void)serial;
    if(cb!=f->buffer_fence||!f->foreign_buffers_frozen||f->queue_hold||
       f->buffer_fence_done||!foreign_buffers_stable(f)) {
        fail(f,"unexpected mapped-buffer fence");return;
    }
    wl_callback_destroy(cb);f->buffer_fence=NULL;f->buffer_fence_done=1;
    printf("SWAY_BUFFER_FENCE_DONE surface=%u\n",f->popup_surface_id);fflush(stdout);
}
static const struct wl_callback_listener buffer_fence_listener={.done=buffer_fence_done};
int guiyom_sway_begin_buffer_fence(void *data) {
    struct fixture *f=data;
    if(stopped_call(f)||f->failed||!f->popup||f->queue_hold||f->held_mode||
       f->buffer_fence||f->foreign_buffers_frozen||f->prepared_reads||f->dispatch_depth||
       guiyom_sway_key_witness_done(f,2)!=1||guiyom_sway_capture_matches(f,1)!=1)return -1;
    for(int n=0;n<3;++n)if(f->captures[n].frame)return -1;
    if(!f->captures[0].released||!f->captures[1].released)return -1;
    f->foreign_buffer_ids[0]=image_id(&f->app_image);
    for(int n=0;n<3;++n)f->foreign_buffer_ids[n+1]=image_id(&f->captures[n]);
    f->foreign_buffers_frozen=1;
    if(!foreign_buffers_stable(f))return -1;
    printf("SWAY_BUFFER_FENCE_REQUEST surface=%u foreign=%u,%u,%u,%u queues=isolated\n",f->popup_surface_id,
           f->foreign_buffer_ids[0],f->foreign_buffer_ids[1],f->foreign_buffer_ids[2],f->foreign_buffer_ids[3]);fflush(stdout);
    f->buffer_fence=wl_display_sync(f->c[HOST].display);
    if(!f->buffer_fence)return -1;
    return wl_callback_add_listener(f->buffer_fence,&buffer_fence_listener,f);
}
int guiyom_sway_buffer_fenced(void *data) {
    struct fixture *f=data;
    return f->failed||!f->foreign_buffers_frozen||!foreign_buffers_stable(f)?-1:f->buffer_fence_done;
}
int guiyom_sway_hold_buffer(void *data,uint64_t epoch,uint64_t request) {
    struct fixture *f=data;
    if(guiyom_sway_buffer_fenced(f)!=1||f->buffer_fence||f->barrier_queue||
       f->prepared_reads||f->dispatch_depth||guiyom_sway_current(f,epoch,request)!=0)return -1;
    f->barrier_queue=wl_display_create_queue(f->c[HOST].display);
    if(!f->barrier_queue)return -1;
    f->queue_hold=1;f->held_mode=2;f->request_valid=0;
    printf("SWAY_BUFFER_HOLD surface=%u\n",f->popup_surface_id);fflush(stdout);return 0;
}
int guiyom_sway_arm_buffer_barrier(void *data) {
    struct fixture *f=data;
    if(f->failed||f->held_mode!=2||!f->queue_hold||f->popup||f->barrier_admitted||
       f->prepared_reads||f->dispatch_depth||!foreign_buffers_stable(f))return -1;
    f->barrier_admitted=1;return 0;
}
int guiyom_sway_buffer_ready(void *data) {
    struct fixture *f=data;
    if(f->held_mode!=2||f->popup||!foreign_buffers_stable(f))return -1;
    int result=held_ready(f);
    if(result==1) {printf("SWAY_BUFFER_BARRIER surface=%u prepared=0 depth=0\n",f->popup_surface_id);fflush(stdout);}
    return result;
}
int guiyom_sway_dispatch_buffer(void *data) {
    struct fixture *f=data;
    if(f->held_mode!=2||!foreign_buffers_stable(f))return -1;
    return dispatch_held(f,"BUFFER");
}
int guiyom_sway_verify_capture(void *data) {
    struct fixture *f=data;struct image *a=&f->captures[0],*b=&f->captures[1],*c=&f->captures[2];
    for(int n=0;n<3;++n)if(!f->captures[n].done||f->captures[n].width!=f->output_width||f->captures[n].height!=f->output_height)return -1;
    uint32_t minx=f->output_width,miny=f->output_height,maxx=0,maxy=0,changed=0,white=0,dark=0,retired=0;
    for(uint32_t y=0;y<f->output_height;++y)for(uint32_t x=0;x<f->output_width;++x) {
        uint32_t p=pixel(a,x,y),q=pixel(b,x,y);if(pixel(c,x,y)!=p)++retired;
        if(p!=q) {++changed;if(x<minx)minx=x;if(x>maxx)maxx=x;if(y<miny)miny=y;if(y>maxy)maxy=y;if(q==0xffffff)++white;if(q<0x202020)++dark;}
    }
    for(int n=0;n<3;++n)if(save_image(f,&f->captures[n],n))return -1;
    printf("SWAY_CAPTURE changed=%u bbox=%u,%u,%u,%u white=%u dark=%u retired_diff=%u\n",changed,minx,miny,maxx,maxy,white,dark,retired);fflush(stdout);
    return !f->failed&&changed>=240u*192u/2&&maxx-minx+1==240&&maxy-miny+1==192&&white>240u*192u/2&&dark>20&&!retired?0:-1;
}
int guiyom_sway_arm_loss(void *data) {
    struct fixture *f=data;
    if(f->failed||f->loss_armed||f->dispatch_stopped||f->prepared_reads||f->dispatch_depth||
       !f->popup||guiyom_sway_capture_matches(f,0)!=1||guiyom_sway_capture_matches(f,1)!=1||
       f->captures[0].frame||f->captures[1].frame)return -1;
    for(int n=0;n<2;++n)if(save_image(f,&f->captures[n],n))return -1;
    char temporary_path[PATH_MAX],ready_path[PATH_MAX];
    if(snprintf(temporary_path,sizeof temporary_path,"%s/loss-ready.tmp",f->artifacts)>=(int)sizeof temporary_path||
       snprintf(ready_path,sizeof ready_path,"%s/loss-ready",f->artifacts)>=(int)sizeof ready_path)return -1;
    int fd=open(temporary_path,O_WRONLY|O_CREAT|O_EXCL,0600);if(fd<0)return -1;
    const char payload[]="guiyom-owned-loss-v1\n";size_t offset=0;
    while(offset<sizeof payload-1) {
        ssize_t n=write(fd,payload+offset,sizeof payload-1-offset);
        if(n<0&&errno==EINTR)continue;
        if(n<=0) {close(fd);return -1;}
        offset+=(size_t)n;
    }
    if(close(fd))return -1;
    f->loss_armed=1; /* Publish stopped-read policy before the supervisor can act. */
    if(link(temporary_path,ready_path)||unlink(temporary_path))return -1;
    printf("SWAY_LOSS_READY captures=2 popup_live=1\n");fflush(stdout);return 0;
}
int guiyom_sway_can_close(void *data) {
    struct fixture *f=data;
    if(f->failed||f->popup||f->prepared_reads||f->dispatch_depth||f->barrier_queue||
       f->queue_hold||f->control_sync||f->host_sync||f->buffer_fence||f->foreign_buffers_frozen||
       f->wheel_control||f->wheel_host||f->press_app_sync||f->wheel_fence)return 0;
    int count=f->dispatch_stopped?2:3;
    if(f->dispatch_stopped && (guiyom_sway_loss_state(f)<=0||f->terminal_roles!=1))return 0;
    for(int n=0;n<count;++n)if(!f->captures[n].done||f->captures[n].frame)return 0;
    for(int n=0;n<CLIENTS;++n)if(f->c[n].bootstrap)return 0;
    return 1;
}
int guiyom_sway_close(void *data) {
    struct fixture *f=data;if(!guiyom_sway_can_close(f))return -1;
    int terminal=f->dispatch_stopped;unsigned disconnects=0;
    if(terminal) {
        printf("SWAY_TERMINAL_CLOSE error=%d prepared=%u depth=%u post_stop_fixture_native=%u role_terminal=%u disconnects=0\n",
               f->loss_error,f->prepared_reads,f->dispatch_depth,f->post_stop_native,f->terminal_roles);
        fflush(stdout);
    }
    /* Guiyom borrowers/outer returns have settled. Terminal mode destroys every
       remaining local proxy without protocol requests, before disconnect. */
#define DROP(field, live_call) do { if(field) { if(terminal)wl_proxy_destroy((struct wl_proxy*)(field));else {live_call;} field=NULL; } } while(0)
    DROP(f->im,zwp_input_method_v2_destroy(f->im));
    DROP(f->im_manager,zwp_input_method_manager_v2_destroy(f->im_manager));
    DROP(f->text,zwp_text_input_v3_destroy(f->text));
    DROP(f->text_manager,zwp_text_input_manager_v3_destroy(f->text_manager));
    DROP(f->toplevel,xdg_toplevel_destroy(f->toplevel));
    DROP(f->xdg_surface,xdg_surface_destroy(f->xdg_surface));
    DROP(f->app_pointer,wl_pointer_release(f->app_pointer));
    DROP(f->surface,wl_surface_destroy(f->surface));
    DROP(f->wm,xdg_wm_base_destroy(f->wm));
    DROP(f->keyboard,wl_keyboard_release(f->keyboard));
    DROP(f->pointer,zwlr_virtual_pointer_v1_destroy(f->pointer));
    DROP(f->pointer_manager,zwlr_virtual_pointer_manager_v1_destroy(f->pointer_manager));
    DROP(f->virtual_keyboard,zwp_virtual_keyboard_v1_destroy(f->virtual_keyboard));
    DROP(f->keyboard_manager,zwp_virtual_keyboard_manager_v1_destroy(f->keyboard_manager));
    DROP(f->capture_manager,zwlr_screencopy_manager_v1_destroy(f->capture_manager));
    DROP(f->output,wl_output_destroy(f->output));
    for(int n=0;n<3;++n) {DROP(f->captures[n].buffer,wl_buffer_destroy(f->captures[n].buffer));}
    DROP(f->app_image.buffer,wl_buffer_destroy(f->app_image.buffer));
    for(int n=0;n<CLIENTS;++n) {
        DROP(f->c[n].seat,wl_seat_release(f->c[n].seat));
        DROP(f->c[n].compositor,wl_compositor_destroy(f->c[n].compositor));
        DROP(f->c[n].shm,wl_shm_destroy(f->c[n].shm));
        DROP(f->c[n].registry,wl_registry_destroy(f->c[n].registry));
        if(f->c[n].queue) {wl_event_queue_destroy(f->c[n].queue);f->c[n].queue=NULL;}
    }
#undef DROP
    for(int n=0;n<CLIENTS;++n) {wl_display_disconnect(f->c[n].display);f->c[n].display=NULL;++disconnects;}
    int mapping_failure=0;
    for(int n=0;n<3;++n)
        if(guiyom_sway_release_mapping(&f->captures[n].pixels,&f->captures[n].bytes,munmap))mapping_failure=1;
    if(guiyom_sway_release_mapping(&f->app_image.pixels,&f->app_image.bytes,munmap))mapping_failure=1;
    if(mapping_failure) {
        /* Keep the failed mapping records and fixture for process containment.
           Consumed proxy/display fields and successful maps stay consumed. */
        fail(f,"final mapping release retained ownership");return -1;
    }
    printf("SWAY_MAPPING_RELEASE remaining=0\n");fflush(stdout);
    if(terminal) {printf("SWAY_TERMINAL_CLOSED disconnects=%u\n",disconnects);fflush(stdout);}
    free(f->wheel_baseline);f->wheel_baseline=NULL;
    free(f->diagnostic.pixels);f->diagnostic.pixels=NULL;
    free(f);return 0;
}
