/* Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
 * AppKit boundary. No Guiyom process-global state: each attachment borrows
 * exactly one Display. Application execution belongs to the embedding host.
 */
#include "guiyom-display-cocoa-text.h"
#include <QuartzCore/QuartzCore.h>
#include <dispatch/dispatch.h>
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <limits.h>
#include <stdint.h>

typedef int (*GuiyomCocoaCallback)(void *);

/* Private bridge status: 0 success, 1 contract, 2 external, 3 allocation. */
int guiyom_cocoa_report_exception(NSException *error) {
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

/* Lifecycle-only synchronous admission. The host must service its main loop
 * while callers use Cocoa from other threads. No LCBS lock crosses this call.
 */
int guiyom_cocoa_invoke(void *context, GuiyomCocoaCallback callback) {
    if (context == NULL || callback == NULL) return 1;
    __block int result = 1;
    void (^operation)(void) = ^{
        @autoreleasepool {
            @try { result = callback(context); }
            @catch (NSException *error) { result = guiyom_cocoa_report_exception(error); }
        }
    };
    if ([NSThread isMainThread]) operation();
    else dispatch_sync(dispatch_get_main_queue(), operation);
    return result;
}

int guiyom_cocoa_is_main_thread(void) {
    return [NSThread isMainThread] ? 1 : 0;
}

typedef struct {
    CFFileDescriptorRef descriptor;
    CFRunLoopSourceRef source;
    void *owner;
    GuiyomCocoaCallback service;
} GuiyomCocoaAttachment;

static void service_display(CFFileDescriptorRef descriptor,
                            CFOptionFlags flags, void *info) {
    (void)flags;
    GuiyomCocoaAttachment *attachment = info;
    @autoreleasepool {
        /* Ada contains its own exceptions and publishes sticky Display failure.
         * Failed service disables this source until owner-driven teardown.
         */
        if (attachment->service(attachment->owner) == 0)
            CFFileDescriptorEnableCallBacks(descriptor,
                                           kCFFileDescriptorReadCallBack);
    }
}

void *guiyom_cocoa_attach(int fd, void *owner, GuiyomCocoaCallback service,
                          int *status) {
    *status = 1;
    if (![NSThread isMainThread] || fd < 0 || owner == NULL || service == NULL)
        return NULL;
    @autoreleasepool {
        @try { initialize_app(); }
        @catch (NSException *error) { *status = guiyom_cocoa_report_exception(error); return NULL; }
    }
    *status = 3;
    GuiyomCocoaAttachment *attachment = calloc(1, sizeof(*attachment));
    if (attachment == NULL) return NULL;
    attachment->owner = owner;
    attachment->service = service;
    CFFileDescriptorContext context = {0, attachment, NULL, NULL, NULL};
    attachment->descriptor = CFFileDescriptorCreate(NULL, fd, false,
                                                    service_display, &context);
    if (attachment->descriptor != NULL)
        attachment->source = CFFileDescriptorCreateRunLoopSource(
            NULL, attachment->descriptor, 0);
    if (attachment->source == NULL) {
        if (attachment->descriptor != NULL) {
            CFFileDescriptorInvalidate(attachment->descriptor);
            CFRelease(attachment->descriptor);
        }
        free(attachment);
        return NULL;
    }
    CFRunLoopAddSource(CFRunLoopGetMain(), attachment->source,
                       kCFRunLoopCommonModes);
    CFFileDescriptorEnableCallBacks(attachment->descriptor,
                                   kCFFileDescriptorReadCallBack);
    *status = 0;
    return attachment;
}

int guiyom_cocoa_detach(void *value) {
    if (![NSThread isMainThread] || value == NULL) return 1;
    GuiyomCocoaAttachment *attachment = value;
    CFRunLoopSourceInvalidate(attachment->source);
    CFFileDescriptorInvalidate(attachment->descriptor);
    CFRelease(attachment->source);
    CFRelease(attachment->descriptor);
    free(attachment);
    return 0;
}

typedef struct {
    int width, height, pixel_width, pixel_height, scale;
} GuiyomCocoaMetrics;
typedef int (*GuiyomCocoaObservation)(void *, uint64_t,
                                     const GuiyomCocoaMetrics *, int);

/* Private value ABI mirrored by the Ada Display boundary. */
typedef enum {
    GuiyomCocoaPress = 1, GuiyomCocoaRelease, GuiyomCocoaMotion,
    GuiyomCocoaWheel, GuiyomCocoaEnter, GuiyomCocoaLeave,
    GuiyomCocoaCancel, GuiyomCocoaFocusIn, GuiyomCocoaFocusOut,
    GuiyomCocoaClose, GuiyomCocoaKeyDown, GuiyomCocoaKeyUp, GuiyomCocoaFlagsChanged
} GuiyomCocoaInputKind;
typedef struct {
    int kind, button; /* button: 0 left, 1 middle, 2 right, 3 other */
    int precise; /* wheel: logical distance when true, line count otherwise */
    int logical_available;
    int64_t x, y, delta_x, delta_y, timestamp;
    uint64_t key_code, logical_scalar, modifiers;
    void *key_event; /* borrowed; retained key-down or modifier event */
} GuiyomCocoaInput;
typedef int (*GuiyomCocoaInputCallback)(void *, uint64_t,
                                       const GuiyomCocoaInput *, int);

static int read_metrics(NSWindow *window, GuiyomCocoaMetrics *metrics) {
    NSRect logical = window.contentView.bounds;
    NSRect physical = [window.contentView convertRectToBacking:logical];
    double scale = window.backingScaleFactor;
    double values[] = {ceil(logical.size.width), ceil(logical.size.height),
                       ceil(physical.size.width), ceil(physical.size.height), scale};
    for (unsigned i = 0; i < sizeof(values) / sizeof(values[0]); ++i)
        if (!isfinite(values[i]) || values[i] <= 0 || values[i] > INT_MAX)
            return 2;
    /* AppKit backing scales are integral. Reject unrepresentable evidence
     * rather than publishing a fabricated scale. */
    if (scale != floor(scale)) return 2;
    *metrics = (GuiyomCocoaMetrics){(int)values[0], (int)values[1],
                                   (int)values[2], (int)values[3], (int)scale};
    return 0;
}

@interface GuiyomCocoaWindow : NSWindow <NSWindowDelegate>
@property(nonatomic, assign) void *guiyomOwner;
@property(nonatomic, assign) uint64_t guiyomHandle;
@property(nonatomic, assign) GuiyomCocoaObservation guiyomObservation;
@property(nonatomic, assign) GuiyomCocoaInputCallback guiyomInput;
@property(nonatomic, assign) GuiyomCocoaTextCapture guiyomTextCapture;
@property(nonatomic, assign) GuiyomCocoaTextApply guiyomTextApply;
- (int)publishMetrics;
- (int)publishInput:(const GuiyomCocoaInput *)input status:(int)status;
@end

/* AppKit supplies logical points. Convert the content origin once, without
 * dividing by backingScaleFactor. Floor preserves negative outside drags. */
static bool input_integer(double value, int64_t *result) {
    if (!isfinite(value) || value < -0x1p63 || value >= 0x1p63) return false;
    *result = (int64_t)floor(value);
    return true;
}

@implementation GuiyomCocoaView
- (int)captureNativeText:(void *)sink {
    GuiyomCocoaWindow *window = (GuiyomCocoaWindow *)self.window;
    if (window == nil || window.guiyomTextCapture == NULL) return GuiyomTextStaleActivation;
    return window.guiyomTextCapture(window.guiyomOwner, window.guiyomHandle, sink);
}
- (int)applyNativeText:(const GuiyomCocoaTextChange *)change {
    GuiyomCocoaWindow *window = (GuiyomCocoaWindow *)self.window;
    if (window == nil || window.guiyomTextApply == NULL) return GuiyomTextStaleActivation;
    return window.guiyomTextApply(window.guiyomOwner, window.guiyomHandle, change);
}
- (void)reportTextFailure:(int)status {
    [(GuiyomCocoaWindow *)self.window publishInput:NULL status:status];
}
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { (void)event; return YES; }
- (void)publishKey:(NSEvent *)event kind:(GuiyomCocoaInputKind)kind {
    GuiyomCocoaWindow *window = (GuiyomCocoaWindow *)self.window;
    if (window == nil || window.guiyomInput == NULL) return;
    GuiyomCocoaInput input = {.kind = kind};
    int status = 0;
    @try {
        /* Two bounded native strings per retained key, at most 256 FIFO slots.
         * Generated composition text has its separate 1 MiB transaction budget. */
        BOOL charactersAvailable = kind != GuiyomCocoaFlagsChanged;
        if (charactersAvailable &&
            (event.characters.length > 4096 || event.charactersIgnoringModifiers.length > 4096)) {
            [window publishInput:NULL status:2];
            return;
        }
        if (kind != GuiyomCocoaKeyUp) input.key_event = (__bridge void *)event;
        input.key_code = event.keyCode;
        input.modifiers = event.modifierFlags;
        /* Character access is not defined for flagsChanged events. */
        NSString *logical = charactersAvailable ? event.charactersIgnoringModifiers : nil;
        if (logical.length == 1) {
            unichar ch = [logical characterAtIndex:0];
            if (ch < 0xD800 || ch > 0xDFFF) {
                input.logical_scalar = ch;
                input.logical_available = 1;
            }
        } else if (logical.length == 2) {
            unichar hi = [logical characterAtIndex:0], lo = [logical characterAtIndex:1];
            if (CFStringIsSurrogateHighCharacter(hi) && CFStringIsSurrogateLowCharacter(lo)) {
                input.logical_scalar = CFStringGetLongCharacterForSurrogatePair(hi, lo);
                input.logical_available = 1;
            }
        }
        if (!input_integer(event.timestamp * 1000.0, &input.timestamp)) status = 2;
    } @catch (NSException *error) { status = guiyom_cocoa_report_exception(error); }
    [window publishInput:&input status:status];
}
- (void)keyDown:(NSEvent *)event { [self publishKey:event kind:GuiyomCocoaKeyDown]; }
- (void)keyUp:(NSEvent *)event { [self publishKey:event kind:GuiyomCocoaKeyUp]; }
/* Aggregate flags cannot prove a public modifier key transition, but AppKit
 * still needs the native event to finish shortcuts such as Control+Space. */
- (void)flagsChanged:(NSEvent *)event { [self publishKey:event kind:GuiyomCocoaFlagsChanged]; }
- (void)resetScroll { self.wheelRemainderX = 0; self.wheelRemainderY = 0; }
- (void)updateTrackingAreas {
    @try {
        [super updateTrackingAreas];
        if (self.guiyomTracking != nil) [self removeTrackingArea:self.guiyomTracking];
        self.guiyomTracking = [[NSTrackingArea alloc] initWithRect:NSZeroRect
            options:NSTrackingMouseEnteredAndExited | NSTrackingMouseMoved |
                    NSTrackingActiveAlways | NSTrackingInVisibleRect |
                    NSTrackingEnabledDuringMouseDrag
            owner:self userInfo:nil];
        if (self.guiyomTracking == nil) {
            [(GuiyomCocoaWindow *)self.window publishInput:NULL status:3];
            return;
        }
        [self addTrackingArea:self.guiyomTracking];
    } @catch (NSException *error) {
        [(GuiyomCocoaWindow *)self.window publishInput:NULL
                                             status:guiyom_cocoa_report_exception(error)];
    }
}
- (void)publishPointer:(NSEvent *)event kind:(GuiyomCocoaInputKind)kind {
    GuiyomCocoaWindow *window = (GuiyomCocoaWindow *)self.window;
    if (window == nil || window.guiyomInput == NULL) return;
    GuiyomCocoaInput input = {.kind = kind};
    int status = 0;
    @try {
        NSPoint point = [self convertPoint:event.locationInWindow fromView:nil];
        if (!input_integer(point.x - NSMinX(self.bounds), &input.x) ||
            !input_integer(NSMaxY(self.bounds) - point.y, &input.y) ||
            !input_integer(event.timestamp * 1000.0, &input.timestamp)) status = 2;
        if (kind == GuiyomCocoaPress || kind == GuiyomCocoaRelease) {
            input.modifiers = event.modifierFlags;
            switch (event.type) {
                case NSEventTypeLeftMouseDown: case NSEventTypeLeftMouseUp:
                    input.button = 0; break;
                case NSEventTypeRightMouseDown: case NSEventTypeRightMouseUp:
                    input.button = 2; break;
                default: input.button = event.buttonNumber == 2 ? 1 : 3; break;
            }
        }
        if (kind == GuiyomCocoaWheel && status == 0) {
            BOOL precise = event.hasPreciseScrollingDeltas;
            if ((event.phase & (NSEventPhaseBegan | NSEventPhaseCancelled)) != 0 ||
                precise != self.wheelPrecise)
                [self resetScroll];
            self.wheelPrecise = precise;
            input.precise = precise;
            /* AppKit positive deltas move content down/right; Guiyom positive
             * deltas advance the scroll offset. Respect the OS natural-scroll
             * direction already present in the deltas. Do not invert it twice. */
            double x = self.wheelRemainderX - event.scrollingDeltaX;
            double y = self.wheelRemainderY - event.scrollingDeltaY;
            if (!input_integer(trunc(x), &input.delta_x) ||
                !input_integer(trunc(y), &input.delta_y)) status = 2;
            else {
                self.wheelRemainderX = x - (double)input.delta_x;
                self.wheelRemainderY = y - (double)input.delta_y;
                if (input.delta_x == 0 && input.delta_y == 0) return;
            }
        }
    } @catch (NSException *error) { status = guiyom_cocoa_report_exception(error); }
    if ([window publishInput:&input status:status] != 0) [self resetScroll];
}
- (void)mouseDown:(NSEvent *)event { [self publishPointer:event kind:GuiyomCocoaPress]; }
- (void)mouseUp:(NSEvent *)event { [self publishPointer:event kind:GuiyomCocoaRelease]; }
- (void)rightMouseDown:(NSEvent *)event { [self publishPointer:event kind:GuiyomCocoaPress]; }
- (void)rightMouseUp:(NSEvent *)event { [self publishPointer:event kind:GuiyomCocoaRelease]; }
- (void)otherMouseDown:(NSEvent *)event { [self publishPointer:event kind:GuiyomCocoaPress]; }
- (void)otherMouseUp:(NSEvent *)event { [self publishPointer:event kind:GuiyomCocoaRelease]; }
- (void)mouseMoved:(NSEvent *)event { [self publishPointer:event kind:GuiyomCocoaMotion]; }
- (void)mouseDragged:(NSEvent *)event { [self publishPointer:event kind:GuiyomCocoaMotion]; }
- (void)rightMouseDragged:(NSEvent *)event { [self publishPointer:event kind:GuiyomCocoaMotion]; }
- (void)otherMouseDragged:(NSEvent *)event { [self publishPointer:event kind:GuiyomCocoaMotion]; }
- (void)scrollWheel:(NSEvent *)event { [self publishPointer:event kind:GuiyomCocoaWheel]; }
- (void)mouseEntered:(NSEvent *)event {
    [self publishPointer:event kind:GuiyomCocoaEnter];
    [self publishPointer:event kind:GuiyomCocoaMotion];
}
- (void)mouseExited:(NSEvent *)event {
    /* The ordinary root-space motion clears the last hovered child and also
     * updates captured-control eligibility without releasing pointer capture. */
    [self publishPointer:event kind:GuiyomCocoaMotion];
    [self publishPointer:event kind:GuiyomCocoaLeave];
}
@end

@implementation GuiyomCocoaWindow
- (int)publishInput:(const GuiyomCocoaInput *)input status:(int)status {
    if (self.guiyomInput == NULL) return 0; /* detached native lifetime */
    int result = self.guiyomInput(self.guiyomOwner, self.guiyomHandle, input, status);
    if (status != 0 || result != 0) self.guiyomInput = NULL;
    return status != 0 ? status : result;
}
- (void)windowDidBecomeKey:(NSNotification *)notification {
    (void)notification;
    GuiyomCocoaInput input = {.kind = GuiyomCocoaFocusIn};
    [self publishInput:&input status:0];
}
- (void)windowDidResignKey:(NSNotification *)notification {
    (void)notification;
    [(GuiyomCocoaView *)self.contentView resetScroll];
    GuiyomCocoaInput input = {.kind = GuiyomCocoaCancel};
    [self publishInput:&input status:0];
    input.kind = GuiyomCocoaFocusOut;
    [self publishInput:&input status:0];
}
- (BOOL)windowShouldClose:(NSWindow *)sender {
    (void)sender;
    GuiyomCocoaInput input = {.kind = GuiyomCocoaClose};
    [self publishInput:&input status:0];
    /* Session/application owns close admission and eventual native retirement. */
    return NO;
}
- (int)publishMetrics {
    if (self.guiyomObservation == NULL) return 0;
    GuiyomCocoaMetrics metrics = {0};
    int status;
    @try { status = read_metrics(self, &metrics); }
    @catch (NSException *error) { status = guiyom_cocoa_report_exception(error); }
    /* Failure classification reaches the Ada boundary with the evidence.
     * An Ada exception never unwinds through AppKit. */
    int result = self.guiyomObservation(self.guiyomOwner, self.guiyomHandle,
                                        &metrics, status);
    if (status != 0 || result != 0) self.guiyomObservation = NULL;
    return status != 0 ? status : result;
}
- (void)windowDidResize:(NSNotification *)notification {
    (void)notification;
    [self publishMetrics];
}
- (void)windowDidChangeBackingProperties:(NSNotification *)notification {
    (void)notification;
    [self publishMetrics];
}
@end

int guiyom_cocoa_window_metrics(void *value, GuiyomCocoaMetrics *metrics) {
    if (![NSThread isMainThread] || value == NULL || metrics == NULL) return 1;
    @try { return read_metrics((__bridge NSWindow *)value, metrics); }
    @catch (NSException *error) { return guiyom_cocoa_report_exception(error); }
}

int guiyom_cocoa_observe_window(void *value, void *owner, uint64_t handle,
                                GuiyomCocoaObservation observation,
                                GuiyomCocoaInputCallback input,
                                GuiyomCocoaTextCapture capture,
                                GuiyomCocoaTextApply apply) {
    if (![NSThread isMainThread] || value == NULL || owner == NULL ||
        observation == NULL || input == NULL || capture == NULL || apply == NULL) return 1;
    @try {
        GuiyomCocoaWindow *window = (__bridge GuiyomCocoaWindow *)value;
        window.guiyomOwner = owner;
        window.guiyomHandle = handle;
        window.guiyomObservation = observation;
        window.guiyomInput = input;
        window.guiyomTextCapture = capture;
        window.guiyomTextApply = apply;
        window.delegate = window;
        return 0;
    } @catch (NSException *error) { return guiyom_cocoa_report_exception(error); }
}

void *guiyom_cocoa_create_window(int x, int y, int w, int h, const char *title,
                                 int *status) {
    *status = 1;
    if (![NSThread isMainThread] || w <= 0 || h <= 0) return NULL;
    @autoreleasepool {
        @try {
            GuiyomCocoaWindow *window = [[GuiyomCocoaWindow alloc]
                initWithContentRect:NSMakeRect(x, y, w, h)
                styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
                          NSWindowStyleMaskResizable | NSWindowStyleMaskMiniaturizable
                backing:NSBackingStoreBuffered defer:NO];
            if (window == nil) { *status = 3; return NULL; }
            /* ARC owns the explicit bridge retain; close must not release it. */
            window.releasedWhenClosed = NO;
            if (title != NULL) {
                NSString *text = [NSString stringWithUTF8String:title];
                if (text == nil) return NULL;
                window.title = text;
            }
            GuiyomCocoaView *view = [[GuiyomCocoaView alloc]
                initWithFrame:NSMakeRect(0, 0, w, h)];
            if (view == nil) { *status = 3; return NULL; }
            window.contentView = view;
            view.wantsLayer = YES;
            window.acceptsMouseMovedEvents = YES;
            [window makeFirstResponder:view];
            *status = 0;
            return (void *)CFBridgingRetain(window);
        } @catch (NSException *error) { *status = guiyom_cocoa_report_exception(error); return NULL; }
    }
}

#define WINDOW_OPERATION(expression) \
    if (![NSThread isMainThread] || win_ptr == NULL) return 1; \
    @autoreleasepool { \
        @try { NSWindow *win = (__bridge NSWindow *)win_ptr; \
               expression; return 0; } \
        @catch (NSException *error) { return guiyom_cocoa_report_exception(error); } \
    }

static void request_focus(NSWindow *window) {
    [window makeKeyAndOrderFront:nil];
    /* A key Window does not activate an inactive process. This is a request:
     * only native focus notifications establish observed focus authority. */
    if (@available(macOS 14.0, *)) [NSApp activate];
    else (void)[[NSRunningApplication currentApplication] activateWithOptions:0];
}

int guiyom_cocoa_set_resizable(void *win_ptr, int enabled) {
    WINDOW_OPERATION(NSWindowStyleMask mask = win.styleMask;
                     if (enabled)
                         mask |= NSWindowStyleMaskResizable;
                     else
                         mask &= ~NSWindowStyleMaskResizable;
                     win.styleMask = mask;
                     [[win standardWindowButton:NSWindowZoomButton]
                         setEnabled:(enabled != 0)]);
}

int guiyom_cocoa_set_transient_for(void *win_ptr, void *parent_ptr) {
    WINDOW_OPERATION(NSWindow *desired = (__bridge NSWindow *)parent_ptr;
                     if (desired == win) return 1;
                     NSWindow *previous = win.parentWindow;
                     if (previous != desired) {
                         if (previous) [previous removeChildWindow:win];
                         if (desired) [desired addChildWindow:win ordered:NSWindowAbove];
                     });
}
int guiyom_cocoa_show_window(void *win_ptr, int activate) {
    WINDOW_OPERATION(if (activate) request_focus(win);
                     else [win orderFront:nil]);
}
int guiyom_cocoa_restack_window(void *win_ptr) {
    WINDOW_OPERATION([win orderFront:nil]);
}
int guiyom_cocoa_hide_window(void *win_ptr) {
    WINDOW_OPERATION([win orderOut:nil]);
}
int guiyom_cocoa_request_focus(void *win_ptr) {
    WINDOW_OPERATION(request_focus(win));
}
int guiyom_cocoa_destroy_window(void *win_ptr) {
    /* The bridge retain is consumed only after close succeeds. */
    WINDOW_OPERATION(GuiyomCocoaWindow *window = (GuiyomCocoaWindow *)win;
                     window.guiyomObservation = NULL;
                     window.guiyomInput = NULL;
                     window.guiyomTextCapture = NULL;
                     window.guiyomTextApply = NULL;
                     [(GuiyomCocoaView *)window.contentView retireNativeText];
                     window.guiyomOwner = NULL;
                     window.delegate = nil;
                     if (win.parentWindow) [win.parentWindow removeChildWindow:win];
                     for (NSWindow *child in [win.childWindows copy])
                         [win removeChildWindow:child];
                     [win close]; CFRelease(win_ptr));
}

int guiyom_cocoa_update_layer(void *win_ptr, void *pixels, int w, int h) {
    if (![NSThread isMainThread] || win_ptr == NULL || pixels == NULL ||
        w <= 0 || h <= 0 || (size_t)w > SIZE_MAX / 4) return 1;
    @autoreleasepool {
        CGColorSpaceRef color_space = CGColorSpaceCreateDeviceRGB();
        if (color_space == NULL) return 2;
        CGContextRef bitmap = CGBitmapContextCreate(pixels, (size_t)w, (size_t)h,
            8, (size_t)w * 4, color_space,
            kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
        CGColorSpaceRelease(color_space);
        if (bitmap == NULL) return 2;
        CGImageRef image = CGBitmapContextCreateImage(bitmap);
        CGContextRelease(bitmap);
        if (image == NULL) return 2;
        int result = 0;
        @try {
            NSWindow *window = (__bridge NSWindow *)win_ptr;
            CALayer *layer = window.contentView.layer;
            if (layer == nil) result = 1;
            else {
                [CATransaction begin];
                [CATransaction setDisableActions:YES];
                layer.contents = (__bridge id)image;
                [CATransaction commit];
                /* A Text Editor may publish candidate geometry after its
                 * asynchronous composition layout has completed. */
                [(GuiyomCocoaView *)window.contentView invalidateNativeTextGeometry];
            }
        } @catch (NSException *error) { result = guiyom_cocoa_report_exception(error); }
        CGImageRelease(image);
        return result;
    }
}

/* Only the main-thread FIFO owns these retains. */
void *guiyom_cocoa_retain_key(void *event) {
    return event == NULL ? NULL : (void *)CFRetain(event);
}
void guiyom_cocoa_release_key(void *event) {
    if (event != NULL) CFRelease(event);
}
int guiyom_cocoa_prepare_text(void *value) {
    if (![NSThread isMainThread] || value == NULL) return GuiyomTextExternalFailure;
    @try {
        return [(GuiyomCocoaView *)((__bridge NSWindow *)value).contentView prepareNativeText];
    } @catch (NSException *error) {
        [(GuiyomCocoaView *)((__bridge NSWindow *)value).contentView
            reportTextFailure:guiyom_cocoa_report_exception(error)];
        return GuiyomTextExternalFailure;
    }
}
int guiyom_cocoa_interpret_key(void *value, void *event, int *consumed) {
    *consumed = 0;
    if (![NSThread isMainThread] || value == NULL || event == NULL) return GuiyomTextExternalFailure;
    @try {
        return [(GuiyomCocoaView *)((__bridge NSWindow *)value).contentView
            interpretNativeKey:(__bridge NSEvent *)event consumed:consumed];
    } @catch (NSException *error) {
        [(GuiyomCocoaView *)((__bridge NSWindow *)value).contentView
            reportTextFailure:guiyom_cocoa_report_exception(error)];
        return GuiyomTextExternalFailure;
    }
}
