/* Private AppKit boundary. Slices/arrays are borrowed for the carrying call.
 * Status values mirror Guiyom.Text_Input.Status; native exceptions use the
 * separate 0/1/2/3 execution-status contract in the Cocoa Display bridge. */
#pragma once
#import <Cocoa/Cocoa.h>
#include <stdint.h>

enum {
    GuiyomTextApplied, GuiyomTextPending, GuiyomTextInvalidUTF8,
    GuiyomTextInvalidRange, GuiyomTextLimitExceeded, GuiyomTextStaleRevision,
    GuiyomTextStaleActivation, GuiyomTextResourceLimited, GuiyomTextExternalFailure
};
enum { GuiyomTextLimit = 1048576, GuiyomTextAttributeLimit = 256 };

typedef struct {
    uint64_t target, revision, activation, origin, extent, anchor, focus;
    const char *bytes;
    uint64_t length;
    int composing, multiline;
    uint64_t replace_start, replace_end, mark_anchor, mark_focus;
    const char *marked_bytes;
    uint64_t marked_length;
    int64_t caret_x, caret_y, caret_width, caret_height;
} GuiyomCocoaTextSnapshot;

typedef struct {
    uint64_t start, end;
    const char *bytes;
    uint64_t length;
} GuiyomCocoaTextEdit;
typedef struct { uint64_t start, end; int kind; } GuiyomCocoaTextAttribute;
typedef struct {
    uint64_t target, revision, activation;
    const GuiyomCocoaTextEdit *edits;
    uint64_t edit_count, anchor, focus;
    int composing;
    uint64_t replace_start, replace_end, mark_anchor, mark_focus;
    const char *marked_bytes;
    uint64_t marked_length;
    const GuiyomCocoaTextAttribute *attributes;
    uint64_t attribute_count;
} GuiyomCocoaTextChange;

typedef int (*GuiyomCocoaTextCapture)(void *, uint64_t, void *);
typedef int (*GuiyomCocoaTextApply)(void *, uint64_t, const GuiyomCocoaTextChange *);

@class GuiyomCocoaTextClient;
@interface GuiyomCocoaView : NSView
@property(nonatomic, strong) NSTrackingArea *guiyomTracking;
@property(nonatomic) double wheelRemainderX, wheelRemainderY;
@property(nonatomic) BOOL wheelPrecise;
@property(nonatomic, strong) GuiyomCocoaTextClient *textClient;
- (void)resetScroll;
- (int)captureNativeText:(void *)sink;
- (int)applyNativeText:(const GuiyomCocoaTextChange *)change;
- (void)reportTextFailure:(int)status;
@end

@interface GuiyomCocoaView (TextInput)
/* Pending is returned only before interpreting, so the existing FIFO may wait. */
- (int)prepareNativeText;
- (int)interpretNativeKey:(NSEvent *)event consumed:(int *)consumed;
- (void)retireNativeText;
- (void)invalidateNativeTextGeometry;
@end

int guiyom_cocoa_store_text_snapshot(void *sink, const GuiyomCocoaTextSnapshot *value);
int guiyom_cocoa_report_exception(NSException *error);
