/* Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
 * Foreign application's test entry. Not part of the Guiyom library/SDK. */
#include <Cocoa/Cocoa.h>
#include <dispatch/dispatch.h>
#include <pthread.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "guiyom.h"

int guiyom_c_host_body(void *native_host);

typedef struct {
    CFRunLoopSourceRef completion;
    bool completed; /* Main-thread-only completion receipt, not a join. */
    bool stop_injected;
    int failure;
    int result; /* Worker writes; main reads only after pthread_join. */
} C_Host;

static void stop_app(void) {
    [NSApp stop:nil];
    [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined
        location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:0
        context:nil subtype:0 data1:0 data2:0] atStart:NO];
}

static void completed(void *value) {
    C_Host *host = value;
    host->completed = true;
    @try { stop_app(); }
    @catch (NSException *error) {
        fprintf(stderr, "C host completion: %s\n", error.reason.UTF8String);
        host->failure = 1;
    }
    CFRunLoopStop(CFRunLoopGetMain());
}

static void *worker(void *value) {
    C_Host *host = value;
    @autoreleasepool { host->result = guiyom_c_host_body(host); }
    CFRunLoopSourceSignal(host->completion);
    CFRunLoopWakeUp(CFRunLoopGetMain());
    return NULL;
}

/* This executable owns exactly one Window of this title. AppKit observation
 * never reads Guiyom logical state or invokes private Guiyom test interfaces.
 * A pending realization returns zero with realized=false, not success. */
int guiyom_c_host_native_probe(void *value, bool request_close, bool *realized) {
    C_Host *host = value;
    __block int result = 0;
    __block bool found = false;
    dispatch_sync(dispatch_get_main_queue(), ^{
        @autoreleasepool {
            @try {
                NSWindow *target = nil;
                for (NSWindow *window in NSApp.windows) {
                    if (![window.title isEqualToString:@"Guiyom C host acceptance"])
                        continue;
                    if (target != nil) { result = 1; return; }
                    target = window;
                }
                found = target != nil && target.isVisible;
                if (found && (target.windowNumber <= 0 || target.delegate == nil)) {
                    result = 1;
                    return;
                }
                if (!found || !request_close) return;
                const char *mode = getenv("GUIYOM_C_HOST_MODE");
                if (mode != NULL && strcmp(mode, "premature-stop") == 0 &&
                    !host->stop_injected) {
                    host->stop_injected = true;
                    host->failure = 1;
                    fputs("C host injected premature native-loop stop\n", stderr);
                    stop_app();
                }
                /* performClose travels through the actual native delegate;
                 * the public C Window_Close listener must independently fire. */
                [target performClose:nil];
                puts("C host native Window realized; AppKit performClose sent.");
                fflush(stdout);
            } @catch (NSException *error) {
                fprintf(stderr, "C host native probe: %s\n", error.reason.UTF8String);
                result = 1;
            }
        }
    });
    *realized = found;
    return result;
}

int main(void) {
    C_Host host = {0};
    pthread_t thread;
    @autoreleasepool {
        @try {
            [NSApplication sharedApplication];
            [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
            [NSApp finishLaunching];
        } @catch (NSException *error) {
            fprintf(stderr, "C host AppKit startup: %s\n", error.reason.UTF8String);
            return 1;
        }
        CFRunLoopSourceContext context = {0};
        context.info = &host;
        context.perform = completed;
        host.completion = CFRunLoopSourceCreate(NULL, 0, &context);
        if (host.completion == NULL) return 1;
        CFRunLoopAddSource(CFRunLoopGetMain(), host.completion, kCFRunLoopCommonModes);
        /* Bootstrap remains on the C application's initial thread. Only the
         * Context lifecycle is bound to the worker, not the Ada environment. */
        guiyom_init();
        int status = pthread_create(&thread, NULL, worker, &host);
        if (status != 0) {
            fprintf(stderr, "C host pthread_create: %d\n", status);
            CFRunLoopSourceInvalidate(host.completion);
            CFRelease(host.completion);
            guiyom_finalize();
            return 1;
        }
        @try { [NSApp run]; }
        @catch (NSException *error) {
            fprintf(stderr, "C host AppKit run: %s\n", error.reason.UTF8String);
            host.failure = 1;
        }
        if (!host.completed) {
            fprintf(stderr, "C host native loop stopped before worker completion\n");
            host.failure = 1;
            /* Failure drain only. Never join while native teardown may need
             * this executor. The external process supervisor bounds a hang. */
            while (!host.completed) CFRunLoopRun();
        }
        status = pthread_join(thread, NULL);
        if (status != 0) {
            fprintf(stderr, "C host pthread_join: %d\n", status);
            fflush(NULL);
            _Exit(2); /* Do not free a source/context still borrowed by worker. */
        }
        CFRunLoopSourceInvalidate(host.completion);
        CFRelease(host.completion);
        guiyom_finalize();
        if (host.failure != 0 || host.result != 0) return 1;
        puts("C host worker joined; native executor settled.");
        puts("Guiyom C host acceptance passed.");
        return 0;
    }
}
