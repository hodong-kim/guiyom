/* src/guiyom-display-android-c.c
 * Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
 * STRICTLY CONFIDENTIAL & PROPRIETARY
 */
/*
 * Guiyom Android Glue Code
 * Wraps NDK APIs (ALooper, ANativeWindow) for Ada Display integration.
 */

#include <android/native_window.h>
#include <android/looper.h>
#include <android/log.h>
#include <string.h> // for memcpy
#include <stdlib.h> // for calloc, free
#include <stdint.h> // for uint8_t

#define LOG_TAG "Guiyom"
#define LOGE(...) __android_log_print(ANDROID_LOG_ERROR, LOG_TAG, __VA_ARGS__)
#define LOGI(...) __android_log_print(ANDROID_LOG_INFO, LOG_TAG, __VA_ARGS__)

/* ----------------------------------------------------------------------------
 * [Ada Callbacks] Exported from guiyom-display-android.adb
 * ------------------------------------------------------------------------- */
extern void guiyom_on_surface_created(void* ctx_ptr, void* native_win);
extern void guiyom_on_surface_redraw_needed(void* ctx_ptr);

/* ----------------------------------------------------------------------------
 * [Context Structure] Encapsulates state to prevent global variables.
 * ------------------------------------------------------------------------- */
typedef struct {
    ANativeWindow* window;
    ALooper* looper;
} guiyom_android_ctx;

/* ----------------------------------------------------------------------------
 * Lifecycle Management
 * ------------------------------------------------------------------------- */
// Returns an opaque pointer (System.Address in Ada)
void* guiyom_android_init(void) {
    guiyom_android_ctx* ctx =
        (guiyom_android_ctx*) calloc(1, sizeof(guiyom_android_ctx));
    if (!ctx) {
        LOGE("Failed to allocate Guiyom Android Context");
        return NULL;
    }

    ctx->looper = ALooper_prepare(ALOOPER_PREPARE_ALLOW_NON_CALLBACKS);
    return (void*) ctx;
}

void guiyom_android_finalize(void* ctx_ptr) {
    guiyom_android_ctx* ctx = (guiyom_android_ctx*) ctx_ptr;
    if (ctx) {
        if (ctx->window) {
            ANativeWindow_release(ctx->window);
            ctx->window = NULL;
        }
        free(ctx);
    }
}

/* ----------------------------------------------------------------------------
 * Surface Handshake Integration
 * ------------------------------------------------------------------------- */
void guiyom_android_surface_created(void* ctx_ptr, void* win_ptr) {
    guiyom_android_ctx* ctx = (guiyom_android_ctx*) ctx_ptr;
    if (!ctx) return;

    if (ctx->window) {
        ANativeWindow_release(ctx->window);
    }

    ctx->window = (ANativeWindow*) win_ptr;

    if (ctx->window) {
        /* Acquire reference to prevent asynchronous destruction (UAF). */
        ANativeWindow_acquire(ctx->window);

        int32_t result = ANativeWindow_setBuffersGeometry(
                             ctx->window, 0, 0, WINDOW_FORMAT_RGBA_8888);
        if (result < 0) {
            LOGE("Failed to set ANativeWindow buffers geometry");
        }

        guiyom_on_surface_created(ctx_ptr, win_ptr);
        LOGI("Surface created and handshake sent to Ada.");
    }
}

void guiyom_android_surface_destroyed(void* ctx_ptr) {
    guiyom_android_ctx* ctx = (guiyom_android_ctx*) ctx_ptr;
    if (ctx && ctx->window) {
        ANativeWindow_release(ctx->window);
        ctx->window = NULL;
        LOGI("Surface destroyed and released.");
    }
}

void guiyom_android_surface_redraw_needed(void* ctx_ptr) {
    if (ctx_ptr) {
        guiyom_on_surface_redraw_needed(ctx_ptr);
    }
}

/* ----------------------------------------------------------------------------
 * Event Polling
 * ------------------------------------------------------------------------- */
int guiyom_android_poll_events(void* ctx_ptr) {
    guiyom_android_ctx* ctx = (guiyom_android_ctx*) ctx_ptr;
    if (!ctx || !ctx->looper) return 0;

    int ident;
    int events;
    void* data;

    ident = ALooper_pollAll(250, NULL, &events, &data);

    if (ident >= 0) {
        /* TODO: Parse events via AInputQueue and dispatch to Ada. */
        return 1;
    }
    return 0;
}

/* ----------------------------------------------------------------------------
 * Rendering Commit (Present)
 * ------------------------------------------------------------------------- */
void guiyom_android_flush(void* ctx_ptr, void* pixels, int w, int h) {
    guiyom_android_ctx* ctx = (guiyom_android_ctx*) ctx_ptr;
    if (!ctx || !ctx->window || !pixels) return;

    ANativeWindow_Buffer buffer;

    if (ANativeWindow_lock(ctx->window, &buffer, NULL) == 0) {

        uint8_t* src = (uint8_t*)pixels;
        uint8_t* dst = (uint8_t*)buffer.bits;

        int line_bytes = w * 4;

        int copy_h = (h < buffer.height) ? h : buffer.height;
        int copy_bytes =
            ((line_bytes < (buffer.stride * 4))
             ? line_bytes
             : (buffer.stride * 4));

        for (int i = 0; i < copy_h; i++) {
            memcpy(dst, src, copy_bytes);
            dst += buffer.stride * 4;
            src += line_bytes;
        }

        ANativeWindow_unlockAndPost(ctx->window);
    } else {
        LOGE("ANativeWindow_lock failed. Surface might be abandoned.");
    }
}
