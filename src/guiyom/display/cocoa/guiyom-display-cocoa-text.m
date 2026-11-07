/* AppKit owns execution opportunities, not editor authority. Each native client
 * is bound to one Guiyom focus activation; retained old clients cannot retarget.
 * UTF-16 addresses a bounded projection, never a whole-document mirror. */
#include "guiyom-display-cocoa-text.h"

static BOOL scalarBoundary(NSString *text, NSUInteger index) {
    return index <= text.length && (index == 0 || index == text.length ||
        !CFStringIsSurrogateLowCharacter([text characterAtIndex:index]));
}
static BOOL byteCount(NSString *text, NSUInteger start, NSUInteger end, uint64_t *count) {
    if (start > end || !scalarBoundary(text, start) || !scalarBoundary(text, end)) return NO;
    uint64_t bytes = 0;
    for (NSUInteger i = start; i < end; ++i) {
        unichar c = [text characterAtIndex:i];
        if (CFStringIsSurrogateHighCharacter(c)) {
            if (++i >= end || !CFStringIsSurrogateLowCharacter([text characterAtIndex:i])) return NO;
            bytes += 4;
        } else if (CFStringIsSurrogateLowCharacter(c)) return NO;
        else bytes += c < 0x80 ? 1 : c < 0x800 ? 2 : 3;
    }
    *count = bytes;
    return YES;
}
static NSUInteger nativeOffset(NSString *text, uint64_t bytes) {
    uint64_t offset = 0;
    for (NSUInteger i = 0; i <= text.length; ++i) {
        if (offset == bytes) return i;
        if (offset > bytes || i == text.length) break;
        unichar c = [text characterAtIndex:i];
        if (CFStringIsSurrogateHighCharacter(c)) { ++i; offset += 4; }
        else offset += c < 0x80 ? 1 : c < 0x800 ? 2 : 3;
    }
    return NSNotFound;
}
static BOOL validRange(NSString *text, NSRange range) {
    return range.location != NSNotFound && range.location <= text.length &&
        range.length <= text.length - range.location &&
        scalarBoundary(text, range.location) && scalarBoundary(text, NSMaxRange(range));
}
static int encodeText(NSString *text, NSData **result) {
    *result = nil;
    if (text.length > GuiyomTextLimit) return GuiyomTextLimitExceeded;
    uint64_t bytes;
    if (!byteCount(text, 0, text.length, &bytes)) return GuiyomTextInvalidUTF8;
    if (bytes > GuiyomTextLimit) return GuiyomTextLimitExceeded;
    *result = [text dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:NO];
    return *result == nil ? GuiyomTextResourceLimited : GuiyomTextApplied;
}

@interface GuiyomCocoaTextState : NSObject {
@public
    GuiyomCocoaTextSnapshot value;
    NSString *text, *markedText, *projection;
    NSRange mark;
    uint64_t projectionOrigin;
}
@end
@implementation GuiyomCocoaTextState
@end

int guiyom_cocoa_store_text_snapshot(void *sink, const GuiyomCocoaTextSnapshot *value) {
    if (sink == NULL || value == NULL || value->length > GuiyomTextLimit ||
        value->marked_length > GuiyomTextLimit) return 1;
    @try {
        GuiyomCocoaTextState *state = [GuiyomCocoaTextState new];
        if (state == nil) return 3;
        state->value = *value;
        state->value.bytes = NULL;
        state->value.marked_bytes = NULL;
        state->text = [[NSString alloc] initWithBytes:value->bytes length:value->length encoding:NSUTF8StringEncoding];
        state->markedText = [[NSString alloc] initWithBytes:value->marked_bytes length:value->marked_length encoding:NSUTF8StringEncoding];
        if (state->text == nil || state->markedText == nil) return 1;
        state->projection = state->text;
        state->projectionOrigin = value->origin;
        state->mark = NSMakeRange(NSNotFound, 0);
        if (value->composing) {
            if (value->replace_start >= value->origin && value->replace_end >= value->replace_start &&
                value->replace_end - value->origin <= value->length) {
                NSUInteger start = nativeOffset(state->text, value->replace_start - value->origin);
                NSUInteger end = nativeOffset(state->text, value->replace_end - value->origin);
                if (start == NSNotFound || end == NSNotFound) return 1;
                state->projection = [state->text stringByReplacingCharactersInRange:NSMakeRange(start, end-start)
                    withString:state->markedText];
                state->mark = NSMakeRange(start, state->markedText.length);
            } else {
                /* A far selection does not require reading its hidden bytes. */
                state->projection = state->markedText;
                state->projectionOrigin = value->replace_start;
                state->mark = NSMakeRange(0, state->markedText.length);
            }
        }
        if (state->projection == nil) return 3;
        *(GuiyomCocoaTextState *__strong *)sink = state;
        return 0;
    } @catch (NSException *error) { return guiyom_cocoa_report_exception(error); }
}

/* Stage the next bounded native projection before semantic publication. The
 * editor's asynchronous surrounding window may move without a revision change;
 * it cannot replace a coordinate domain already exposed to an input method. */
static int stageChange(GuiyomCocoaTextState *prior, const GuiyomCocoaTextChange *change,
                       GuiyomCocoaTextState **candidate) {
    GuiyomCocoaTextSnapshot value = prior->value;
    if (value.revision == UINT64_MAX) return GuiyomTextLimitExceeded;
    NSData *initial;
    int status = encodeText(prior->text, &initial);
    if (status != GuiyomTextApplied) return status;
    __attribute__((objc_precise_lifetime)) NSMutableData *data = [initial mutableCopy];
    if (data == nil) return GuiyomTextResourceLimited;
    uint64_t origin = value.origin, extent = value.extent;
    for (uint64_t i = 0; i < change->edit_count; ++i) {
        GuiyomCocoaTextEdit edit = change->edits[i];
        if (edit.start > edit.end || edit.end > extent ||
            edit.length > UINT64_MAX-(extent-(edit.end-edit.start))) return GuiyomTextInvalidRange;
        extent = extent - (edit.end-edit.start) + edit.length;
        uint64_t windowEnd = origin + data.length;
        if (edit.end < origin || (edit.end == origin && edit.start < origin)) {
            origin = origin - (edit.end-edit.start) + edit.length;
        } else if (edit.start <= windowEnd && !(edit.start == windowEnd && edit.end > edit.start)) {
            uint64_t prefix = edit.start > origin ? edit.start-origin : 0;
            uint64_t suffix = edit.end < windowEnd ? windowEnd-edit.end : 0;
            if (edit.length > GuiyomTextLimit || prefix + suffix > GuiyomTextLimit-edit.length)
                return GuiyomTextLimitExceeded;
            [data replaceBytesInRange:NSMakeRange(prefix, data.length-prefix-suffix)
                withBytes:edit.bytes length:edit.length];
            origin = MIN(origin, edit.start);
        }
    }
    if (!change->composing && (change->focus < origin || change->focus-origin > data.length)) {
        /* A global selection may extend outside the bounded view. Do not
         * fabricate its hidden text or a whole-document UTF-16 offset. */
        data.length = 0;
        origin = change->focus;
    }
    value.revision++;
    value.origin = origin; value.extent = extent;
    value.bytes = data.bytes; value.length = data.length;
    value.anchor = change->anchor; value.focus = change->focus;
    value.composing = change->composing;
    value.replace_start = change->replace_start; value.replace_end = change->replace_end;
    value.mark_anchor = change->mark_anchor; value.mark_focus = change->mark_focus;
    value.marked_bytes = change->marked_bytes; value.marked_length = change->marked_length;
    value.caret_width = 0; value.caret_height = 0;
    int stored = guiyom_cocoa_store_text_snapshot(candidate, &value);
    return stored == 0 ? GuiyomTextApplied : stored == 3 ? GuiyomTextResourceLimited : GuiyomTextExternalFailure;
}

static void refreshGeometry(GuiyomCocoaTextState *state, GuiyomCocoaTextState *observation) {
    state->value.caret_x = observation->value.caret_x;
    state->value.caret_y = observation->value.caret_y;
    state->value.caret_width = observation->value.caret_width;
    state->value.caret_height = observation->value.caret_height;
}

@interface GuiyomCocoaTextClient : NSObject <NSTextInputClient>
@property(nonatomic, weak) GuiyomCocoaView *view;
/* NSTextInputContext does not retain its client. This client owns the context;
 * the View retains the client through deactivation and callback detachment. */
@property(nonatomic, strong) NSTextInputContext *context;
@property(nonatomic, strong) GuiyomCocoaTextState *state;
@property(nonatomic) BOOL valid, unhandledCommand, attemptedEdit;
- (void)retire;
- (void)failStatus:(int)status;
- (BOOL)refreshObservation;
@end

@implementation GuiyomCocoaTextClient
- (void)retire {
    self.valid = NO; /* close mutation admission before calling AppKit */
    self.state = nil;
    [self.context discardMarkedText];
}
- (void)failStatus:(int)status {
    [self retire];
    if (status != GuiyomTextStaleRevision && status != GuiyomTextStaleActivation)
        [self.view reportTextFailure:status == GuiyomTextResourceLimited ? 3 : 2];
}
- (void)failException:(NSException *)error {
    self.valid = NO;
    self.state = nil;
    [self.view reportTextFailure:guiyom_cocoa_report_exception(error)];
}
- (BOOL)refreshObservation {
    if (!self.valid || self.view == nil) return NO;
    GuiyomCocoaTextState *next = nil;
    int status = [self.view captureNativeText:&next];
    if (status == GuiyomTextPending) return NO;
    if (status != GuiyomTextApplied) { [self failStatus:status]; return NO; }
    if (next->value.target != self.state->value.target ||
        next->value.activation != self.state->value.activation ||
        next->value.revision != self.state->value.revision) {
        /* Queries cannot rebind a native conversation to a changed editor.
         * An ordered key opportunity admits a fresh native client if needed. */
        [self failStatus:GuiyomTextStaleRevision];
        return NO;
    }
    refreshGeometry(self.state, next); /* retain the already exposed coordinate domain */
    return YES;
}
- (BOOL)applyChange:(GuiyomCocoaTextChange *)change {
    self.attemptedEdit = YES;
    if (!self.valid || self.view == nil) return NO;
    GuiyomCocoaTextSnapshot prior = self.state->value;
    change->target = prior.target;
    change->revision = prior.revision;
    change->activation = prior.activation;
    GuiyomCocoaTextState *candidate = nil;
    int status = stageChange(self.state, change, &candidate);
    if (status != GuiyomTextApplied) { [self failStatus:status]; return NO; }
    status = [self.view applyNativeText:change];
    if (status != GuiyomTextApplied) { [self failStatus:status]; return NO; }
    /* Applied is final. Every accepted editor transaction advances once. This
     * pre-staged value is independent of asynchronous surrounding publication. */
    self.state = candidate;
    return YES;
}
- (void)replaceText:(id)value selection:(NSRange)selection range:(NSRange)range marked:(BOOL)marked {
    self.attemptedEdit = YES;
    @try {
        if (!self.valid) return;
        NSString *string = [value isKindOfClass:NSAttributedString.class] ? [value string] : value;
        if (![string isKindOfClass:NSString.class]) { [self failStatus:GuiyomTextInvalidUTF8]; return; }
        __attribute__((objc_precise_lifetime)) NSData *data;
        int status = encodeText(string, &data);
        if (status != GuiyomTextApplied) { [self failStatus:status]; return; }
        uint64_t markAnchor = 0, markFocus = 0;
        if (marked && (!validRange(string, selection) ||
            !byteCount(string, 0, selection.location, &markAnchor) ||
            !byteCount(string, 0, NSMaxRange(selection), &markFocus))) {
            [self failStatus:GuiyomTextInvalidRange]; return;
        }
        /* AppKit treats an empty marked replacement as a deletion followed by
         * unmarking, including deletion of a replaced committed selection. */
        if (string.length == 0) marked = NO;
        GuiyomCocoaTextState *state = self.state;
        GuiyomCocoaTextSnapshot v = state->value;
        GuiyomCocoaTextChange change = {0};
        GuiyomCocoaTextEdit edits[2];
        __attribute__((objc_precise_lifetime)) NSData *oldMarked = nil;
        uint64_t start, end, editCount = 0;
        if (range.location == NSNotFound || (v.composing && NSEqualRanges(range, state->mark))) {
            start = v.composing ? v.replace_start : MIN(v.anchor, v.focus);
            end = v.composing ? v.replace_end : MAX(v.anchor, v.focus);
        } else {
            if (!validRange(state->projection, range) ||
                !byteCount(state->projection, 0, range.location, &start) ||
                !byteCount(state->projection, 0, NSMaxRange(range), &end) ||
                end > UINT64_MAX - state->projectionOrigin) {
                [self failStatus:GuiyomTextInvalidRange]; return;
            }
            start += state->projectionOrigin; end += state->projectionOrigin;
            if (v.composing) {
                /* Materialize the old marked span, then apply the native range
                 * in that projected result. This also covers disjoint edits and
                 * preserves every untouched marked prefix/suffix atomically. */
                status = encodeText(state->markedText, &oldMarked);
                if (status != GuiyomTextApplied) { [self failStatus:status]; return; }
                if (oldMarked.length > GuiyomTextLimit - data.length) {
                    [self failStatus:GuiyomTextLimitExceeded]; return;
                }
                edits[editCount++] = (GuiyomCocoaTextEdit){v.replace_start, v.replace_end,
                    oldMarked.bytes, oldMarked.length};
            }
        }
        GuiyomCocoaTextAttribute attributes[GuiyomTextAttributeLimit];
        NSUInteger count = 0;
        if (marked) {
            change.composing = 1;
            change.replace_start = start; change.replace_end = end;
            change.marked_bytes = data.bytes; change.marked_length = data.length;
            change.mark_anchor = markAnchor; change.mark_focus = markFocus;
            change.anchor = start; change.focus = start;
            if (data.length != 0) attributes[count++] = (GuiyomCocoaTextAttribute){0, data.length, 0};
            if ([value isKindOfClass:NSAttributedString.class]) {
                NSAttributedString *attributed = value;
                uint64_t bytePosition = 0;
                NSUInteger runCount = 0;
                for (NSUInteger pos = 0; pos < attributed.length;) {
                    NSRange run;
                    NSDictionary *attrs = [attributed attributesAtIndex:pos effectiveRange:&run];
                    uint64_t bytes;
                    if (++runCount > GuiyomTextAttributeLimit) { [self failStatus:GuiyomTextLimitExceeded]; return; }
                    if (run.location != pos || run.length == 0 || !validRange(string, run) ||
                        !byteCount(string, pos, NSMaxRange(run), &bytes)) {
                        [self failStatus:GuiyomTextInvalidRange]; return;
                    }
                    if (attrs[NSBackgroundColorAttributeName] != nil || [attrs[NSUnderlineStyleAttributeName] integerValue] != 0) {
                        if (count == GuiyomTextAttributeLimit) { [self failStatus:GuiyomTextLimitExceeded]; return; }
                        attributes[count++] = (GuiyomCocoaTextAttribute){bytePosition, bytePosition+bytes,
                            attrs[NSBackgroundColorAttributeName] != nil ? 1 : 0};
                    }
                    bytePosition += bytes;
                    pos = NSMaxRange(run);
                }
            }
            change.attributes = attributes; change.attribute_count = count;
        } else {
            if (data.length > UINT64_MAX - start) { [self failStatus:GuiyomTextLimitExceeded]; return; }
            edits[editCount++] = (GuiyomCocoaTextEdit){start, end, data.bytes, data.length};
            change.anchor = start + data.length; change.focus = change.anchor;
        }
        change.edits = edits; change.edit_count = editCount;
        [self applyChange:&change];
    } @catch (NSException *error) { [self failException:error]; }
}
- (void)insertText:(id)string replacementRange:(NSRange)range {
    [self replaceText:string selection:NSMakeRange(0,0) range:range marked:NO];
}
- (void)setMarkedText:(id)string selectedRange:(NSRange)selection replacementRange:(NSRange)range {
    [self replaceText:string selection:selection range:range marked:YES];
}
- (void)unmarkText {
    @try {
        if (self.valid && self.state->value.composing)
            [self insertText:self.state->markedText replacementRange:NSMakeRange(NSNotFound,0)];
    } @catch (NSException *error) { [self failException:error]; }
}
- (NSRange)selectedRange {
    @try {
        if (![self refreshObservation]) return NSMakeRange(NSNotFound,0);
        GuiyomCocoaTextState *s = self.state;
        NSUInteger a, b;
        if (s->value.composing) {
            a = nativeOffset(s->markedText, s->value.mark_anchor);
            b = nativeOffset(s->markedText, s->value.mark_focus);
            if (a == NSNotFound || b == NSNotFound) return NSMakeRange(NSNotFound,0);
            a += s->mark.location; b += s->mark.location;
        } else {
            if (s->value.anchor < s->value.origin || s->value.focus < s->value.origin)
                return NSMakeRange(NSNotFound,0);
            a = nativeOffset(s->text, s->value.anchor-s->value.origin);
            b = nativeOffset(s->text, s->value.focus-s->value.origin);
            if (a == NSNotFound || b == NSNotFound) return NSMakeRange(NSNotFound,0);
        }
        return NSMakeRange(MIN(a,b), MAX(a,b)-MIN(a,b));
    } @catch (NSException *error) { [self failException:error]; return NSMakeRange(NSNotFound,0); }
}
- (NSRange)markedRange {
    @try { return [self refreshObservation] ? self.state->mark : NSMakeRange(NSNotFound,0); }
    @catch (NSException *error) { [self failException:error]; return NSMakeRange(NSNotFound,0); }
}
- (BOOL)hasMarkedText { NSRange range = [self markedRange]; return range.location != NSNotFound && range.length != 0; }
- (NSArray<NSAttributedStringKey> *)validAttributesForMarkedText {
    @try { return @[NSUnderlineStyleAttributeName, NSBackgroundColorAttributeName]; }
    @catch (NSException *error) { [self failException:error]; return @[]; }
}
- (NSAttributedString *)attributedSubstringForProposedRange:(NSRange)range actualRange:(NSRangePointer)actual {
    if (actual) *actual = NSMakeRange(NSNotFound,0);
    @try {
        if (![self refreshObservation]) return nil;
        NSString *text = self.state->projection;
        if (range.location == NSNotFound || range.location > text.length) return nil;
        range.length = MIN(range.length, text.length-range.location);
        if (!validRange(text, range)) return nil;
        NSAttributedString *result = [[NSAttributedString alloc] initWithString:[text substringWithRange:range]];
        if (result == nil) { [self failStatus:GuiyomTextResourceLimited]; return nil; }
        if (actual) *actual = range;
        return result;
    } @catch (NSException *error) { [self failException:error]; return nil; }
}
- (NSRect)firstRectForCharacterRange:(NSRange)range actualRange:(NSRangePointer)actual {
    if (actual) *actual = NSMakeRange(NSNotFound,0);
    @try {
        if (![self refreshObservation]) return NSZeroRect;
        GuiyomCocoaTextState *s = self.state;
        GuiyomCocoaTextSnapshot v = s->value;
        NSUInteger focus = v.composing ? nativeOffset(s->markedText, v.mark_focus) :
            (v.focus >= v.origin ? nativeOffset(s->text, v.focus-v.origin) : NSNotFound);
        if (focus == NSNotFound || v.caret_height <= 0 || self.view.window == nil) return NSZeroRect;
        if (v.composing) focus += s->mark.location;
        if (range.location != NSNotFound &&
            (range.location > focus || range.length < focus-range.location)) return NSZeroRect;
        NSRect rect = NSMakeRect(NSMinX(self.view.bounds)+v.caret_x,
            NSMaxY(self.view.bounds)-v.caret_y-v.caret_height, v.caret_width, v.caret_height);
        if (!NSIntersectsRect(rect, self.view.bounds)) return NSZeroRect;
        if (actual) *actual = NSMakeRange(focus,0);
        return [self.view.window convertRectToScreen:[self.view convertRect:rect toView:nil]];
    } @catch (NSException *error) { [self failException:error]; return NSZeroRect; }
}
- (NSUInteger)characterIndexForPoint:(NSPoint)point {
    NSRange actual;
    NSRect caret = [self firstRectForCharacterRange:NSMakeRange(NSNotFound,0) actualRange:&actual];
    return NSPointInRect(point, caret) ? actual.location : NSNotFound;
}
- (NSInteger)windowLevel { return self.view.window.level; }
- (void)doCommandBySelector:(SEL)selector {
    @try {
        if (!self.valid) return;
        GuiyomCocoaTextSnapshot v = self.state->value;
        if (selector == @selector(cancelOperation:) && v.composing) {
            GuiyomCocoaTextChange change = {.anchor=v.anchor, .focus=v.focus};
            [self applyChange:&change];
            [self.context discardMarkedText];
            return;
        }
        if (selector == @selector(selectAll:)) {
            GuiyomCocoaTextChange change = {.anchor=0, .focus=v.extent};
            GuiyomCocoaTextEdit edit;
            __attribute__((objc_precise_lifetime)) NSData *marked;
            if (v.composing) {
                int status = encodeText(self.state->markedText, &marked);
                if (status != GuiyomTextApplied) { [self failStatus:status]; return; }
                uint64_t remainder = v.extent - (v.replace_end-v.replace_start);
                if (marked.length > UINT64_MAX-remainder) { [self failStatus:GuiyomTextLimitExceeded]; return; }
                edit = (GuiyomCocoaTextEdit){v.replace_start, v.replace_end, marked.bytes, marked.length};
                change.edits = &edit; change.edit_count = 1;
                change.focus = remainder + marked.length;
            }
            [self applyChange:&change]; return;
        }
        if (selector == @selector(insertNewline:) && v.multiline) {
            [self insertText:@"\n" replacementRange:NSMakeRange(NSNotFound,0)]; return;
        }
        self.unhandledCommand = YES;
    } @catch (NSException *error) { [self failException:error]; }
}
@end

@implementation GuiyomCocoaView (TextInput)
- (NSTextInputContext *)inputContext { return self.textClient.context; }
- (void)invalidateNativeTextGeometry {
    GuiyomCocoaTextClient *client = self.textClient;
    if (client.valid && client.state->value.composing)
        [client.context invalidateCharacterCoordinates];
}
- (void)replaceNativeTextClient:(GuiyomCocoaTextClient *)replacement {
    GuiyomCocoaTextClient *client = self.textClient;
    if (client == replacement) return;
    [client retire];
    NSWindow *window = self.window;
    BOOL firstResponder = window.firstResponder == self;
    /* AppKit owns input-context activation. Rebind this same native responder
     * when its exact editor client changes; calling activate/deactivate bypasses
     * the system's current-context bookkeeping. Close old mutation admission
     * before any synchronous deactivation callback can arrive. */
    if (firstResponder && ![window makeFirstResponder:nil])
        [NSException raise:NSInternalInconsistencyException format:@"Cannot retire native text responder"];
    self.textClient = replacement;
    if (firstResponder && ![window makeFirstResponder:self])
        [NSException raise:NSInternalInconsistencyException format:@"Cannot restore native text responder"];
}
- (void)retireNativeText { [self replaceNativeTextClient:nil]; }
- (int)prepareNativeText {
    GuiyomCocoaTextState *next = nil;
    int status = [self captureNativeText:&next];
    if (status == GuiyomTextPending) return status;
    if (status != GuiyomTextApplied) {
        [self retireNativeText];
        if (status != GuiyomTextStaleActivation && status != GuiyomTextStaleRevision)
            [self reportTextFailure:status == GuiyomTextResourceLimited ? 3 : 2];
        return status;
    }
    GuiyomCocoaTextClient *client = self.textClient;
    if (client == nil || !client.valid ||
        client.state->value.target != next->value.target ||
        client.state->value.activation != next->value.activation ||
        (client.state->value.composing && client.state->value.revision != next->value.revision)) {
        client = [GuiyomCocoaTextClient new];
        if (client == nil) return GuiyomTextResourceLimited;
        client.view = self;
        client.state = next;
        client.valid = YES;
        client.context = [[NSTextInputContext alloc] initWithClient:client];
        if (client.context == nil) return GuiyomTextResourceLimited;
        [self replaceNativeTextClient:client];
    } else if (client.state->value.revision == next->value.revision) {
        refreshGeometry(client.state, next);
    } else client.state = next;
    return GuiyomTextApplied;
}
- (int)interpretNativeKey:(NSEvent *)event consumed:(int *)consumed {
    *consumed = 0;
    int status = [self prepareNativeText];
    if (status != GuiyomTextApplied) return status;
    GuiyomCocoaTextClient *client = self.textClient;
    client.unhandledCommand = NO;
    client.attemptedEdit = NO;
    BOOL handled = [client.context handleEvent:event];
    /* An embedding host need not install an AppKit Edit menu. Its unhandled
     * Select All key equivalent still uses the exact editor transaction after
     * ordered input readiness; Command never becomes a Control observation. */
    NSEventModifierFlags shortcut = event.modifierFlags &
        (NSEventModifierFlagCommand | NSEventModifierFlagControl |
         NSEventModifierFlagOption | NSEventModifierFlagShift);
    if (event.type == NSEventTypeKeyDown &&
        !client.attemptedEdit && (!handled || client.unhandledCommand) &&
        shortcut == NSEventModifierFlagCommand &&
        [event.charactersIgnoringModifiers isEqualToString:@"a"]) {
        [client doCommandBySelector:@selector(selectAll:)];
    }
    *consumed = client.attemptedEdit || (handled && !client.unhandledCommand);
    return GuiyomTextApplied;
}
@end
