/* Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
 * STRICTLY CONFIDENTIAL & PROPRIETARY
 * Test-only pass-through linker observations. Never substitutes cleanup. */
#include <wayland-client-core.h>
#include <pthread.h>
#include <stddef.h>
#include <stdlib.h>

#define PROXY_CAPACITY 128
struct proxy_observer {
    struct wl_display *display;
    struct wl_proxy *proxy[PROXY_CAPACITY];
    int (*retained_guard[PROXY_CAPACITY])(void *);
    void *retained_data[PROXY_CAPACITY];
    unsigned state[PROXY_CAPACITY]; /* 0 expected, 1 call active, 2 consumed */
    unsigned count, consumed, disconnects, disconnect_active, failures;
};
static pthread_mutex_t observer_lock = PTHREAD_MUTEX_INITIALIZER;
static struct proxy_observer *current;

void __real_wl_proxy_destroy(struct wl_proxy *);
void __real_wl_display_disconnect(struct wl_display *);

void __wrap_wl_proxy_destroy(struct wl_proxy *proxy) {
    struct proxy_observer *owner = NULL;
    unsigned index = 0;
    pthread_mutex_lock(&observer_lock);
    if (current) {
        for (unsigned i = 0; i < current->count; ++i) {
            if (current->proxy[i] == proxy) {
                owner = current; index = i;
                if (owner->state[i] != 0) ++owner->failures;
                owner->state[i] = 1;
                break;
            }
        }
    }
    pthread_mutex_unlock(&observer_lock);
    /* Test-only exact ownership observation, outside observer_lock. The
     * active destruction state pins owner storage until this call returns.
     * The caller retains guard/data through observer_end and contains every
     * foreign-language exception. No guard changes production cleanup. */
    int before = !owner || !owner->retained_guard[index] ||
        owner->retained_guard[index](owner->retained_data[index]) == 1;
    __real_wl_proxy_destroy(proxy);
    int after = !owner || !owner->retained_guard[index] ||
        owner->retained_guard[index](owner->retained_data[index]) == 1;
    pthread_mutex_lock(&observer_lock);
    if (owner) {
        /* end refuses an in-flight native call, so this owner remains pinned. */
        if (!before || !after) ++owner->failures;
        owner->state[index] = 2;
        ++owner->consumed;
    }
    pthread_mutex_unlock(&observer_lock);
}
void __wrap_wl_display_disconnect(struct wl_display *display) {
    struct proxy_observer *owner = NULL;
    pthread_mutex_lock(&observer_lock);
    if (current && current->display == display) {
        owner = current;
        if (owner->consumed != owner->count || owner->disconnects != 0 ||
            owner->disconnect_active)
            ++owner->failures;
        owner->disconnect_active = 1;
    }
    pthread_mutex_unlock(&observer_lock);
    __real_wl_display_disconnect(display);
    pthread_mutex_lock(&observer_lock);
    if (owner) {
        owner->disconnect_active = 0;
        ++owner->disconnects;
    }
    pthread_mutex_unlock(&observer_lock);
}
void *guiyom_owned_proxy_observer_begin(void *display) {
    struct proxy_observer *owner;
    if (!display) return NULL;
    owner = calloc(1, sizeof(*owner));
    if (!owner) return NULL;
    owner->display = display;
    pthread_mutex_lock(&observer_lock);
    if (current) {
        pthread_mutex_unlock(&observer_lock);
        free(owner); return NULL;
    }
    current = owner;
    pthread_mutex_unlock(&observer_lock);
    return owner;
}
int guiyom_owned_proxy_observer_expect(void *data, void *proxy) {
    struct proxy_observer *owner = data;
    int result = -1;
    pthread_mutex_lock(&observer_lock);
    if (owner && owner == current && proxy && owner->count < PROXY_CAPACITY &&
        owner->consumed == 0 && owner->disconnects == 0) {
        unsigned i;
        for (i = 0; i < owner->count; ++i)
            if (owner->proxy[i] == proxy) break;
        if (i == owner->count) {
            owner->proxy[owner->count++] = proxy;
            result = 0;
        }
    }
    pthread_mutex_unlock(&observer_lock);
    return result;
}
/* Only the existing finite expected-proxy array carries this optional oracle.
 * Register before any destruction; default expectations remain unchanged. */
int guiyom_owned_proxy_observer_expect_retained(void *data, void *proxy,
        int (*guard)(void *), void *guard_data) {
    struct proxy_observer *owner = data;
    int result = -1;
    pthread_mutex_lock(&observer_lock);
    if (owner && owner == current && proxy && guard && guard_data &&
        owner->count < PROXY_CAPACITY && !owner->consumed && !owner->disconnects) {
        unsigned i;
        for (i = 0; i < owner->count; ++i)
            if (owner->proxy[i] == proxy) break;
        if (i == owner->count) {
            owner->proxy[i] = proxy;
            owner->retained_guard[i] = guard;
            owner->retained_data[i] = guard_data;
            ++owner->count;
            result = 0;
        }
    }
    pthread_mutex_unlock(&observer_lock);
    return result;
}
int guiyom_owned_proxy_observer_snapshot(void *data, unsigned *expected,
        unsigned *consumed, unsigned *disconnects, unsigned *failures) {
    struct proxy_observer *owner = data;
    int result = -1;
    pthread_mutex_lock(&observer_lock);
    if (owner && owner == current && expected && consumed && disconnects && failures) {
        *expected = owner->count; *consumed = owner->consumed;
        *disconnects = owner->disconnects; *failures = owner->failures;
        result = 0;
    }
    pthread_mutex_unlock(&observer_lock);
    return result;
}
int guiyom_owned_proxy_observer_end(void *data) {
    struct proxy_observer *owner = data;
    pthread_mutex_lock(&observer_lock);
    if (!owner || owner != current || owner->disconnect_active) {
        pthread_mutex_unlock(&observer_lock); return -1;
    }
    for (unsigned i = 0; i < owner->count; ++i) {
        if (owner->state[i] == 1) {
            pthread_mutex_unlock(&observer_lock); return -1;
        }
    }
    current = NULL;
    pthread_mutex_unlock(&observer_lock);
    free(owner);
    return 0;
}
