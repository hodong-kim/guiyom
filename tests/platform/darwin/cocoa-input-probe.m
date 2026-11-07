/* Test-only AppKit ingress. No accessibility permissions or global monitors.
 * Ordinary mouse input goes through NSApplication -> NSWindow -> NSView.
 */
#include <Cocoa/Cocoa.h>
#include <dispatch/dispatch.h>

/* NSEvent has no public scroll-event constructor with a target window. This
 * test value supplies native facts and uses NSWindow's ordinary event routing. */
@interface GuiyomTestScrollEvent : NSEvent
@property(nonatomic, weak) NSWindow *target;
@property(nonatomic) NSPoint point;
@property(nonatomic) double dx, dy;
@property(nonatomic) BOOL precise;
@end
@implementation GuiyomTestScrollEvent
- (NSEventType)type { return NSEventTypeScrollWheel; }
- (NSWindow *)window { return self.target; }
- (NSInteger)windowNumber { return self.target.windowNumber; }
- (NSPoint)locationInWindow { return self.point; }
- (NSTimeInterval)timestamp { return 1.25; }
- (NSEventModifierFlags)modifierFlags { return 0; }
- (CGFloat)scrollingDeltaX { return self.dx; }
- (CGFloat)scrollingDeltaY { return self.dy; }
- (BOOL)hasPreciseScrollingDeltas { return self.precise; }
- (NSEventPhase)phase { return NSEventPhaseNone; }
- (NSEventPhase)momentumPhase { return NSEventPhaseNone; }
@end

int guiyom_test_cocoa_input(void *value, int action, double x, double y,
                           double dx, double dy, uint64_t modifiers) {
    __block int result = 0;
    dispatch_sync(dispatch_get_main_queue(), ^{
        @autoreleasepool {
            @try {
                NSWindow *window = (__bridge NSWindow *)value;
                if (window == nil) { result = 1; return; }
                NSPoint point = NSMakePoint(x, y);
                if (action == 5 || action == 6) {
                    GuiyomTestScrollEvent *event = [GuiyomTestScrollEvent new];
                    event.target = window;
                    event.point = point;
                    event.dx = dx;
                    event.dy = dy;
                    event.precise = action == 6;
                    [NSApp sendEvent:event];
                } else if (action == 7) {
                    [window.delegate windowDidResignKey:
                        [NSNotification notificationWithName:NSWindowDidResignKeyNotification object:window]];
                } else if (action == 8) {
                    [window.delegate windowDidBecomeKey:
                        [NSNotification notificationWithName:NSWindowDidBecomeKeyNotification object:window]];
                } else if (action == 9) {
                    [window performClose:nil];
                } else {
                    NSEventType type;
                    switch (action) {
                        case 1: type = NSEventTypeLeftMouseDown; break;
                        case 2: type = NSEventTypeLeftMouseUp; break;
                        case 3: type = NSEventTypeMouseMoved; break;
                        case 4: type = NSEventTypeLeftMouseDragged; break;
                        case 10: type = NSEventTypeRightMouseDown; break;
                        case 11: type = NSEventTypeRightMouseUp; break;
                        default: result = 1; return;
                    }
                    NSEvent *event = [NSEvent mouseEventWithType:type location:point
                        modifierFlags:modifiers timestamp:1.25 windowNumber:window.windowNumber
                        context:nil eventNumber:1 clickCount:1 pressure:1];
                    [NSApp sendEvent:event];
                }
            } @catch (NSException *error) {
                fprintf(stderr, "Cocoa input probe: %s\n", error.reason.UTF8String);
                result = 1;
            }
        }
    });
    return result;
}

/* Exercise NSWindowDelegate's real metrics callback on a retained native
 * Window. After Display replacement, the former delegate must be detached,
 * so this must not publish a resize into the new Window generation. */
int guiyom_test_cocoa_resize_notification(void *value) {
    __block int result = 0;
    dispatch_sync(dispatch_get_main_queue(), ^{
        @autoreleasepool {
            @try {
                NSWindow *window = (__bridge NSWindow *)value;
                if (window == nil) { result = 1; return; }
                [window.delegate windowDidResize:
                    [NSNotification notificationWithName:NSWindowDidResizeNotification
                                                   object:window]];
            } @catch (NSException *error) {
                fprintf(stderr, "Cocoa retained-resize probe: %s\n",
                        error.reason.UTF8String);
                result = 1;
            }
        }
    });
    return result;
}

int guiyom_test_cocoa_retain(void *value, int retain) {
    __block int result = 0;
    dispatch_sync(dispatch_get_main_queue(), ^{
        @try {
            if (retain) CFRetain(value);
            else CFRelease(value);
        } @catch (NSException *error) { (void)error; result = 1; }
    });
    return result;
}

int guiyom_test_cocoa_key(void *value, int action, unsigned short key_code,
                         uint64_t modifiers, const char *bytes, size_t length) {
    __block int result = 0;
    dispatch_sync(dispatch_get_main_queue(), ^{
        @autoreleasepool {
            @try {
                NSWindow *window = (__bridge NSWindow *)value;
                NSString *text = [[NSString alloc] initWithBytes:bytes length:length
                                                       encoding:NSUTF8StringEncoding];
                if (window == nil || text == nil) { result = 1; return; }
                NSEventType type = action == 2 ? NSEventTypeKeyUp :
                    action == 3 ? NSEventTypeFlagsChanged : NSEventTypeKeyDown;
                NSEvent *event = [NSEvent keyEventWithType:type location:NSZeroPoint
                    modifierFlags:modifiers timestamp:1.25 windowNumber:window.windowNumber
                    context:nil characters:text charactersIgnoringModifiers:text
                    isARepeat:action == 4 keyCode:key_code];
                /* Exercise the native Window/responder path without invoking
                 * system-wide keyboard shortcuts or requiring accessibility. */
                [window sendEvent:event];
            } @catch (NSException *error) {
                fprintf(stderr, "Cocoa key probe: %s\n", error.reason.UTF8String);
                result = 1;
            }
        }
    });
    return result;
}

/* A foreground grant is OS policy, not a deterministic unit-test premise. */
int guiyom_test_cocoa_window_visible(void *value) {
    __block int result = 0;
    dispatch_sync(dispatch_get_main_queue(), ^{
        NSWindow *window = (__bridge NSWindow *)value;
        result = window.isVisible && window.canBecomeKeyWindow;
    });
    return result;
}

/* Observe the actual native style and zoom control on AppKit's main thread.
 * Bit 0: user resizing allowed; bit 1: the standard zoom button is enabled.
 * -1 denotes an unavailable native window/control, never an expected state. */
int guiyom_test_cocoa_resize_state(void *value) {
    __block int result = -1;
    dispatch_sync(dispatch_get_main_queue(), ^{
        NSWindow *window = (__bridge NSWindow *)value;
        if (window == nil) return;
        NSButton *zoom = [window standardWindowButton:NSWindowZoomButton];
        if (zoom == nil) return;
        result = ((window.styleMask & NSWindowStyleMaskResizable) != 0 ? 1 : 0) |
                 (zoom.isEnabled ? 2 : 0);
    });
    return result;
}

int guiyom_test_cocoa_visible_windows(void) {
    __block int count = 0;
    dispatch_sync(dispatch_get_main_queue(), ^{
        for (NSWindow *window in NSApp.windows)
            if ([window isKindOfClass:NSClassFromString(@"GuiyomCocoaWindow")] &&
                window.isVisible) ++count;
    });
    return count;
}

#include "../../../src/guiyom/display/cocoa/guiyom-display-cocoa-text.h"

/* Observe delivery at the real input-context boundary without changing the
 * operator's system input source or opening its Control+Space chooser. */
@interface GuiyomTestKeyboardContext : NSTextInputContext
@property(nonatomic, strong) NSTextInputContext *original;
@property(nonatomic) NSUInteger count, sequence;
@property(nonatomic) BOOL invalid;
@end
@implementation GuiyomTestKeyboardContext
- (BOOL)handleEvent:(NSEvent *)event {
    NSUInteger kind = event.type == NSEventTypeKeyDown ? 1 :
        event.type == NSEventTypeKeyUp ? 2 : event.type == NSEventTypeFlagsChanged ? 3 : 0;
    if (self.count >= 3 || kind == 0) { self.invalid = YES; return YES; }
    BOOL control = (event.modifierFlags & NSEventModifierFlagControl) != 0;
    if (control != (self.count < 2)) self.invalid = YES;
    self.sequence = self.sequence * 16 + kind;
    self.count++;
    return YES;
}
@end

int guiyom_test_cocoa_keyboard_capture(void *value, int install) {
    __block int result = 0;
    dispatch_sync(dispatch_get_main_queue(), ^{
        @autoreleasepool {
            @try {
                GuiyomCocoaView *view = (GuiyomCocoaView *)((__bridge NSWindow *)value).contentView;
                if (install) {
                    if ([view prepareNativeText] != GuiyomTextApplied) { result = 1; return; }
                    GuiyomTestKeyboardContext *context = [[GuiyomTestKeyboardContext alloc]
                        initWithClient:view.inputContext.client];
                    if (context == nil) { result = 1; return; }
                    context.original = view.inputContext;
                    [(id)view.textClient setValue:context forKey:@"context"];
                } else {
                    if (![view.inputContext isKindOfClass:GuiyomTestKeyboardContext.class]) {
                        fprintf(stderr, "Cocoa keyboard capture was replaced\n");
                        result = 1; return;
                    }
                    GuiyomTestKeyboardContext *context = (GuiyomTestKeyboardContext *)view.inputContext;
                    result = context.invalid || context.count != 3 || context.sequence != 0x313;
                    if (result) fprintf(stderr, "Cocoa keyboard capture: count=%lu sequence=%lx invalid=%d\n",
                        (unsigned long)context.count, (unsigned long)context.sequence, context.invalid);
                    [(id)view.textClient setValue:context.original forKey:@"context"];
                }
            } @catch (NSException *error) { (void)error; result = 1; }
        }
    });
    return result;
}

void *guiyom_test_cocoa_text_client(void *value, int *status) {
    __block void *result = NULL;
    *status = GuiyomTextExternalFailure;
    dispatch_sync(dispatch_get_main_queue(), ^{
        @autoreleasepool {
            @try {
                GuiyomCocoaView *view = (GuiyomCocoaView *)((__bridge NSWindow *)value).contentView;
                if (view == nil) return;
                *status = [view prepareNativeText];
                if (*status == GuiyomTextApplied)
                    result = (void *)CFBridgingRetain(view.inputContext.client);
            } @catch (NSException *error) {
                fprintf(stderr, "Cocoa text client: %s\n", error.reason.UTF8String);
                *status = GuiyomTextExternalFailure;
            }
        }
    });
    return result;
}
int guiyom_test_cocoa_text(void *value, int action, const char *bytes, size_t length,
                           uint64_t start, uint64_t count, uint64_t anchor, uint64_t selected) {
    __block int result = 0;
    dispatch_sync(dispatch_get_main_queue(), ^{
        @autoreleasepool {
            @try {
                id<NSTextInputClient> client = (__bridge id)value;
                NSString *text = [[NSString alloc] initWithBytes:bytes length:length encoding:NSUTF8StringEncoding];
                if (client == nil || text == nil) { result = 1; return; }
                NSRange range = NSMakeRange(start == UINT64_MAX ? NSNotFound : start, count);
                switch (action) {
                    case 1: [client insertText:text replacementRange:range]; break;
                    case 2: [client setMarkedText:text selectedRange:NSMakeRange(anchor, selected) replacementRange:range]; break;
                    case 3: [client unmarkText]; break;
                    case 4: [client doCommandBySelector:@selector(cancelOperation:)]; break;
                    default: result = 1;
                }
            } @catch (NSException *error) { (void)error; result = 1; }
        }
    });
    return result;
}
int guiyom_test_cocoa_text_ranges(void *value, uint64_t *mark, uint64_t *marked,
                                 uint64_t *selection, uint64_t *selected) {
    __block int result = 0;
    dispatch_sync(dispatch_get_main_queue(), ^{
        @autoreleasepool {
            @try {
                id<NSTextInputClient> client = (__bridge id)value;
                NSRange m = client.markedRange, s = client.selectedRange;
                *mark = m.location; *marked = m.length; *selection = s.location; *selected = s.length;
                NSRange actual;
                NSRect rect = [client firstRectForCharacterRange:NSMakeRange(NSNotFound,0) actualRange:&actual];
                if (rect.size.height <= 0 || actual.location != NSMaxRange(s)) result = 1;
            } @catch (NSException *error) { (void)error; result = 1; }
        }
    });
    return result;
}

int guiyom_test_cocoa_roman_keys(void *value) {
    __block int result = 0;
    dispatch_sync(dispatch_get_main_queue(), ^{
        @try {
            GuiyomCocoaView *view = (GuiyomCocoaView *)((__bridge NSWindow *)value).contentView;
            result = [view prepareNativeText];
            if (result == GuiyomTextApplied)
                view.inputContext.allowedInputSourceLocales = @[NSAllRomanInputSourcesLocaleIdentifier];
        } @catch (NSException *error) { (void)error; result = 1; }
    });
    return result;
}

int guiyom_test_cocoa_invalid_text(void *value, int action) {
    __block int result = 0;
    dispatch_sync(dispatch_get_main_queue(), ^{
        @autoreleasepool {
            @try {
                id<NSTextInputClient> client = (__bridge id)value;
                NSRange replacement = NSMakeRange(NSNotFound,0);
                if (action == 1) {
                    [client setMarkedText:@"\U0001F600" selectedRange:NSMakeRange(1,0) replacementRange:replacement];
                } else if (action == 2) {
                    NSString *oversized = [@"x" stringByPaddingToLength:GuiyomTextLimit+1 withString:@"x" startingAtIndex:0];
                    [client insertText:oversized replacementRange:replacement];
                } else if (action == 3) {
                    NSMutableAttributedString *fragmented = [[NSMutableAttributedString alloc]
                        initWithString:[@"x" stringByPaddingToLength:257 withString:@"x" startingAtIndex:0]];
                    for (NSUInteger i = 0; i < 257; ++i)
                        [fragmented addAttribute:NSUnderlineStyleAttributeName value:@(1+i%2) range:NSMakeRange(i,1)];
                    [client setMarkedText:fragmented selectedRange:NSMakeRange(257,0) replacementRange:replacement];
                } else result = 1;
            } @catch (NSException *error) {
                fprintf(stderr, "Cocoa text rejection action=%d: %s\n", action, error.reason.UTF8String);
                result = 1;
            }
        }
    });
    return result;
}

/* A changing surrounding-window publication with unchanged editor authority.
 * This fixture observes canonical callback coordinates; it does not edit text. */
@interface GuiyomTestTextWindow : GuiyomCocoaView
@property(nonatomic) GuiyomCocoaTextSnapshot metadata;
@property(nonatomic, strong) NSData *markedBytes;
@property(nonatomic) NSUInteger captures, failures;
@property(nonatomic) uint64_t lastStart, lastEnd, lastCount;
@end
@implementation GuiyomTestTextWindow
- (int)captureNativeText:(void *)sink {
    GuiyomCocoaTextSnapshot v = self.metadata;
    if (++self.captures == 1) { v.bytes = "abcdef"; v.length = 6; }
    else { v.origin = v.focus; v.bytes = NULL; v.length = 0; }
    v.marked_bytes = self.markedBytes.bytes;
    v.marked_length = self.markedBytes.length;
    return guiyom_cocoa_store_text_snapshot(sink, &v) == 0 ? GuiyomTextApplied : GuiyomTextExternalFailure;
}
- (int)applyNativeText:(const GuiyomCocoaTextChange *)change {
    GuiyomCocoaTextSnapshot v = self.metadata;
    if (change->target != v.target || change->activation != v.activation || change->revision != v.revision)
        return GuiyomTextStaleRevision;
    self.lastCount = change->edit_count;
    for (uint64_t i = 0; i < change->edit_count; ++i) {
        self.lastStart = change->edits[i].start;
        self.lastEnd = change->edits[i].end;
        v.extent = v.extent-(change->edits[i].end-change->edits[i].start)+change->edits[i].length;
    }
    v.revision++;
    v.anchor = change->anchor; v.focus = change->focus;
    v.composing = change->composing;
    v.replace_start = change->replace_start; v.replace_end = change->replace_end;
    v.mark_anchor = change->mark_anchor; v.mark_focus = change->mark_focus;
    self.markedBytes = [NSData dataWithBytes:change->marked_bytes length:change->marked_length];
    self.metadata = v;
    return GuiyomTextApplied;
}
- (void)reportTextFailure:(int)status { (void)status; self.failures++; }
@end

@interface GuiyomTestTextResponder : GuiyomTestTextWindow
@property(nonatomic) NSUInteger entries, exits;
@end
@implementation GuiyomTestTextResponder
- (BOOL)becomeFirstResponder { self.entries++; return [super becomeFirstResponder]; }
- (BOOL)resignFirstResponder { self.exits++; return [super resignFirstResponder]; }
@end

int guiyom_test_cocoa_context_lifecycle(void) {
    __block int result = 0;
    dispatch_sync(dispatch_get_main_queue(), ^{
        @autoreleasepool {
            NSWindow *window = nil;
            @try {
                window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,100,100)
                    styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
                window.releasedWhenClosed = NO;
                GuiyomTestTextResponder *view = [[GuiyomTestTextResponder alloc] initWithFrame:window.contentView.bounds];
                view.metadata = (GuiyomCocoaTextSnapshot){.target=42, .revision=1, .activation=1, .extent=6};
                window.contentView = view;
                if (![window makeFirstResponder:view]) { result = 1; return; }
                NSUInteger entries = view.entries, exits = view.exits;
                if ([view prepareNativeText] != GuiyomTextApplied) { result = 2; return; }
                NSTextInputContext *original = view.inputContext;
                if (original == nil || window.firstResponder != view ||
                    view.entries != entries+1 || view.exits != exits+1) result |= 4;
                /* Stable authority must not churn native focus or input source. */
                if ([view prepareNativeText] != GuiyomTextApplied || view.inputContext != original ||
                    view.entries != entries+1 || view.exits != exits+1) result |= 8;
                GuiyomCocoaTextSnapshot next = view.metadata;
                next.activation++;
                view.metadata = next;
                if ([view prepareNativeText] != GuiyomTextApplied || view.inputContext == original ||
                    window.firstResponder != view || view.entries != entries+2 || view.exits != exits+2) result |= 16;
                [view retireNativeText];
                if (view.inputContext != nil || window.firstResponder != view ||
                    view.entries != entries+3 || view.exits != exits+3) result |= 32;
            } @catch (NSException *error) {
                fprintf(stderr, "Cocoa context lifecycle: %s\n", error.reason.UTF8String);
                result |= 64;
            } @finally {
                [window close];
            }
        }
    });
    return result;
}

int guiyom_test_cocoa_projection(void) {
    __block int result = 0;
    dispatch_sync(dispatch_get_main_queue(), ^{
        @autoreleasepool {
            @try {
                uint64_t origin = UINT64_C(1) << 32;
                GuiyomTestTextWindow *view = [[GuiyomTestTextWindow alloc] initWithFrame:NSMakeRect(0,0,100,100)];
                view.metadata = (GuiyomCocoaTextSnapshot){.target=42, .revision=1, .activation=1,
                    .origin=origin, .extent=UINT64_C(1)<<42, .anchor=origin+2, .focus=origin+2};
                view.markedBytes = [NSData data];
                if ([view prepareNativeText] != GuiyomTextApplied) { result = 1; return; }
                id<NSTextInputClient> client = view.inputContext.client;
                /* The second capture is already a zero-byte window. */
                if (!NSEqualRanges(client.selectedRange, NSMakeRange(2,0))) result |= 2;
                [client setMarkedText:@"X" selectedRange:NSMakeRange(1,0) replacementRange:NSMakeRange(2,2)];
                if (view.lastCount != 0 || view.metadata.replace_start != origin+2 ||
                    view.metadata.replace_end != origin+4 || !NSEqualRanges(client.markedRange, NSMakeRange(2,1))) result |= 4;
                NSRange actual;
                NSAttributedString *visible = [client attributedSubstringForProposedRange:NSMakeRange(0,6) actualRange:&actual];
                if (![visible.string isEqualToString:@"abXef"] || !NSEqualRanges(actual, NSMakeRange(0,5))) result |= 8;
                [client insertText:@"Z" replacementRange:NSMakeRange(2,1)];
                if (view.lastCount != 1 || view.lastStart != origin+2 || view.lastEnd != origin+4) result |= 16;
                visible = [client attributedSubstringForProposedRange:NSMakeRange(0,6) actualRange:&actual];
                if (![visible.string isEqualToString:@"abZef"] || view.failures != 0) result |= 32;
                [view retireNativeText];
            } @catch (NSException *error) {
                fprintf(stderr, "Cocoa projection probe: %s\n", error.reason.UTF8String);
                result |= 64;
            }
        }
    });
    return result;
}
