/* Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
 * Standalone executable entry support, never linked into the Guiyom library. */
#include <Cocoa/Cocoa.h>
#include <stdio.h>
#include <stdlib.h>

/* Private bridge status: 0 success, 1 contract, 2 external, 3 allocation. */
static int report_exception(NSException *error) {
    fprintf(stderr, "Guiyom Cocoa: %.512s: %.512s\n",
            error.name.UTF8String, error.reason.UTF8String);
    if ([error.name isEqualToString:NSInternalInconsistencyException] ||
        [error.name isEqualToString:NSInvalidArgumentException] ||
        [error.name isEqualToString:NSRangeException]) return 1;
    if ([error.name isEqualToString:NSMallocException]) return 3;
    return 2;
}

static void initialize_app(void) {
    if (NSApp == nil) {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        [NSApp finishLaunching];
    }
}

/* An explicit standalone run owns this source. Embedded hosts keep their own
 * NSApplication loop and do not use this adapter. */
typedef struct {
    CFRunLoopSourceRef completion;
    bool completed; /* Only the main-thread completion callback writes this. */
    int failure;
} GuiyomCocoaApplication;

static void stop_application(void *context) {
    GuiyomCocoaApplication *application = context;
    application->completed = true;
    @try {
        if ([NSApp isRunning]) {
            [NSApp stop:nil];
            /* stop does not itself interrupt nextEvent's wait. */
            [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined
                location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:0
                context:nil subtype:0 data1:0 data2:0] atStart:NO];
        }
    } @catch (NSException *error) {
        int status = report_exception(error);
        if (application->failure == 0) application->failure = status;
    }
    CFRunLoopStop(CFRunLoopGetMain());
}

void *guiyom_standalone_create(int *status) {
    *status = 1;
    if (![NSThread isMainThread] || [NSApp isRunning]) return NULL;
    @autoreleasepool {
        @try { initialize_app(); }
        @catch (NSException *error) { *status = report_exception(error); return NULL; }
    }
    *status = 3;
    GuiyomCocoaApplication *application = calloc(1, sizeof(*application));
    if (application == NULL) return NULL;
    CFRunLoopSourceContext context = {0};
    context.info = application;
    context.perform = stop_application;
    application->completion = CFRunLoopSourceCreate(NULL, 0, &context);
    if (application->completion == NULL) { free(application); return NULL; }
    CFRunLoopAddSource(CFRunLoopGetMain(), application->completion,
                       kCFRunLoopCommonModes);
    *status = 0;
    return application;
}

void guiyom_standalone_finish(void *value) {
    GuiyomCocoaApplication *application = value;
    CFRunLoopSourceSignal(application->completion);
    CFRunLoopWakeUp(CFRunLoopGetMain());
}

int guiyom_standalone_run(void *value) {
    if (![NSThread isMainThread] || value == NULL) return 1;
    GuiyomCocoaApplication *application = value;
    @autoreleasepool {
        @try { [NSApp run]; }
        @catch (NSException *error) {
            int status = report_exception(error);
            if (application->failure == 0) application->failure = status;
        }
        if (!application->completed) {
            /* Preserve premature native-loop termination as failure. Keep the
             * existing sources/main queue serviceable until the body finishes;
             * joining here without dispatch can deadlock its native teardown.
             * This is a drain, not a successful replacement application loop.
             */
            if (application->failure == 0) application->failure = 1;
            while (!application->completed) CFRunLoopRun();
        }
        return application->failure;
    }
}

void guiyom_standalone_destroy(void *value) {
    GuiyomCocoaApplication *application = value;
    CFRunLoopSourceInvalidate(application->completion);
    CFRelease(application->completion);
    free(application);
}
