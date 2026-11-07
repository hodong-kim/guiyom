# Cross-Backend Key and Modifier Input Contract

## Current Checkpoint

- **Current presentation authority:** the
  [anchor/content-ready contract](../architecture/window-size-control.md#qualified-native-desktop-anchors)
  uses an independent 64-bit presentation revision, not a key schema or recovery
  sequence. Current Event/Key_Event sizes are 152/88 bytes, including qualified
  content observation; older 128/136-byte measurements below are historical.
  The content-ready addition costs 16 bytes/Event, or 4 KiB for the default
  256-entry FIFO, with no new per-event allocation or queue.

- **2026-10-04 mouse-button modifier provenance:** button events reuse
  `Modifier_Observation` with unavailable defaults and source-qualified ingress
  facts. Section 3.1 owns the native timing/knownness limits. The measured button
  value is 64 bytes; Event remains 128 bytes and Key_Event remains 88 bytes.
  Existing model identities and C accessors are unchanged. [Text Editor](text-editor.md)
  owns the passing FreeBSD debug/release callback/pressure/selection evidence and
  the remaining physical and other-platform acceptance limits.

- **2026-10-01 current-reference reconciliation:** section 8 now references the
  C header and existing smoke assertions for event identities after
  `UI_Update_Tick` removal, instead of retaining pre-removal numbers. Original
  KEYMOD closure/environment records are explicitly historical; current Cocoa
  progress below and the portfolio resume remain authoritative. No API, event
  representation, source behavior, or native acceptance gate changed. Current
  Linux C smoke and debug/release regression evidence is recorded in the
  [portfolio index](README.md).

- 2026-09-28 Cocoa keyboard slice: AppKit `keyDown`/`keyUp` now publish
  model-qualified source, single-scalar logical and modifier observations through
  the existing bounded native staging, Session FIFO and Widget dispatch path.
  `flagsChanged` does not invent individual key direction. Command remains
  model-specific; empty/multi-scalar logical observations remain unavailable.
  The later Control+Space repair forwards native modifier changes to AppKit
  through the existing FIFO without emitting public modifier key transitions;
  Text Input owns its validation and remaining physical-keyboard acceptance.
  No Event envelope growth, additional queue, mutable global or execution owner
  was introduced. Button focus loss now clears its activation state; a late
  release cannot click it. Native tests cover repeats, keyCode/scalar zero,
  supplementary Unicode, modifier separation, FIFO pressure and focus loss.
  Validation: macOS arm64 debug `rake test-build`,
  `rake verify-ada-sdk-interface`, and the native full run pass: 96/96 suites,
  804 cases, 4,248/4,248 assertions, zero errors/diagnostic failures. The new
  native focus-loss regression failed before the Button correction. Physical
  keyboard/IME interaction is not claimed by synthetic native injection.
  [Text Input](text-input-contract.md) owns the subsequent dispatch/semantic
  completion repair, implemented Cocoa text/IME boundary and current validation.
  `Event.text_service_consumed` preserves low-level key delivery to listeners
  while preventing duplicate Widget editing/Tab traversal. It uses existing
  envelope padding; Event/Key sizes remain 128/88 bytes. Native Command+A uses
  the exact editor transaction when the host has no matching Edit menu action,
  without fabricating Control. Text Input also owns the completed all-today
  DCTR/LCBS/EBRA audit and operator input evidence. Earlier environment
  limitations below are historical, not current Cocoa availability claims.
- Status: KEYMOD-01/02 and XCB/DRM exactness are complete. `2d24328`
  separated ordinary Win32 generated text from `Key_*`. The current checkpoint
  connects IMM32 `WM_IME_*` composition/result to the same exact-editor transaction boundary
  and closes Linux deterministic/cross-source validation.
- representation: model schema identity/value is an allocation-free unsigned 64-bit value. Standard logical key and observation coverage/state-position enums have explicit 32-bit C-compatible representations, and Standard modifier known/active masks are 32-bit. `Key_Event` is 88 bytes, and the entire `Event` is 136 bytes including presentation revision.
- Standard V1: Only Backspace, Tab, Enter, Escape, Space, Home, Left, Up, Right, Down, End, Delete, Shift, Control, and Alt are core projections. Do not synthesize printable characters or GUI/Super/Meta/Command as Standard keys.
- model semantics: zero model ID means model-specific observation is unavailable. A nonzero ID fixes schema meaning; use a new ID if the meaning changes. Guiyom-owned built-in IDs include X11 source, XKB logical, X11 core modifiers, evdev source, XKB modifiers, and Win32 source/logical/modifiers. The current Cim exposes only demonstrated shared schemas, so only X11/XKB/evdev identities are shared, and speculative Win32 Cim IDs were removed. Thus Guiyom Win32 observations remain intact within Guiyom but model-specific fields fail closed to `NONE/0/Unavailable` at the Cim boundary, preserving only Standard key/modifier facts. `WIN32_CHARACTER_COMPAT_MODEL_V1` identity 9 is a retired tombstone preserving a stable value and is no longer emitted by production source. No process-global registry or mutable model state was added.
- reset/cancel: only actual continuity loss is delivered as `Input_Reset`; do not synthesize missing release/click events. Current queue pressure, callback-only host staging, and bounded exhaustion contracts are owned by `../architecture/runtime-model.md`. Cocoa keyboard progress and next work follow the first entry of this checkpoint.
- XCB checkpoint: X11 server keycode and XKB logical keysym are separate; X11 core modifier 8 bits are retained as model-specific facts. Request and verify XKB DetectableAutorepeat per client; if unsupported, a bounded fallback deferring at most one release suppresses classic synthetic Release/Press repeat pairs. Standard Alt is computed from the exact Alt_L/Alt_R held-key bitmap seeded by QueryKeymap and actual Alt transitions, without reinterpreting Mod1 bits. Subscribe to NewKeyboardNotify/MapNotify/StateNotify to synchronize keymap and effective group; upon loss of authority, fail closed for logical observation/Standard projection instead of using a stale map. Compare the handwritten XCB-XKB ABI against installed headers and a deterministic C probe.
- DRM checkpoint: libinput evdev keycode and XKB logical keysym are separate; both press/release publish facts before the XKB state transition. The lower 8 bits of `XKB_MODIFIER_MODEL_V1` retain real Shift/Lock/Control/Mod1..Mod5 as exact known/active facts. The virtual NumLock/Alt/LevelThree/LevelFive/Meta/Super/Hyper/ScrollLock half remains unknown and model coverage is `Partial` because overlapping real-map active identities cannot be distinguished exactly. Standard Shift/Control are projected from exact real state; existing code reinterpreting deprecated `XKB_MOD_NAME_ALT`(Mod1) as Standard Alt was removed. The default XKB headless probe verifies that even when an Alt key activates real Mod1, no Standard Alt state is generated.
  For Debian xkbcommon portability, real slot names Mod1..Mod5 are looked up using
  XKB canonical string literals rather than optional convenience macros. This
  does not reinterpret Mod1 as Standard Alt and retains existing exact model semantics.
- Win32 checkpoint: added IMM32 composition ingress on top of ordinary
  `WM_CHAR`/`WM_UNICHAR` separation. `WM_IME_COMPOSITION` result/preedit is applied as a bounded
  revisioned transaction; Window focus generation is used only as an opaque
  native-routing token rather than a canonical text model. Convert UTF-16 to strict
  UTF-8, handling preedit attributes/cursor, `CS_INSERTCHAR`,
  `CS_NOMOVECARET`, focus/destroy cancellation, `WM_IME_SETCONTEXT` composition
  UI suppression, and `WM_IME_CHAR`/`WM_CHAR` duplicate suppression.
  Text Editor TE-PC1 extreme-scale re-review gives bounded snapshot text global
  `text_start` and `document_extent`, retaining committed selection itself in the global
  64-bit domain. IMM32 ingress therefore does not reinterpret selection,
  but verifies mapping/authority and uses it at the existing exact-editor transaction boundary.
  `Text_Field` has a complete-buffer shape with origin zero + extent=text length,
  so existing behavior remains. Windows target compile/runtime acceptance remains for the next Windows gate.
  Full TSF text-store support is excluded from the completion claim of this IMM32 checkpoint.
- Cim 3 boundary: sibling Cim working tree defines canonical `CimKeyEvent`
  source/logical/modifier observations and `cim_ic_filter_key_event()`. Guiyom
  `Text_Field` and `Text_Editor` share the implementation-only
  `Widget.Text_Input_Cim` boundary; the old local `state/keyval/keycode`
  adapter is removed. Current shared model identities are mapped explicitly
  rather than numerically cast. Cim commit `b442c26` removed speculative Win32
  model IDs, so Guiyom-owned Win32 schemas now take the same fail-closed path as
  any unsupported model while Standard facts survive. Cim commit `6400307`
  also removed the unreleased legacy `CimCallbacks.notify` slot and expanded
  the reserved tail; Guiyom callback tables follow that current record directly.
- validation: existing FreeBSD native acceptance was KEYMOD-02 2,227/2,227, XCB
  2,249/2,249, DRM 2,257/2,257, and ordinary Win32 text 2,270/2,270 assertions.
  Current Debian warning-as-error production/test compile+link passes. The Sonbal
  restricted Linux run had 49/71 suites, 346 cases, 1,564/1,564 assertions;
  all 22 errors are within the existing `XCB_CONN_CLOSED_PARSE_ERR` authorization boundary.
  Clair Windows doctor/dependencies/build and Cim Windows build pass;
  Guiyom Win32 production source also passes UCRT64 target warning-as-error
  cross-compile. Windows Skia binding completed with LLVM 21; the LLVM 19 operator attempt
  failed. The LLVM 21 binding was used for unit-test/Skia/demo PE32+ x86-64 final
  link and IMM32 import inspection, which also passed, and runtime handoff files were staged.
  Operator-run Windows 11 revalidation verified the managed
  SHA-256 hashes of `guiyom-bin` `efb95f5` and passed 62/62 suites, 393 cases,
  1,798/1,798 assertions,
  with zero failures in unit regression; Skia smoke and demo also passed.
  Distinguish automatic execution itself from IME-specific interactive acceptance.
  A second independent `Text_Field` was added to the Widget-gallery Text page
  as a
  focus-switch target. Linux debug direct-GPR demo compile/link and UCRT64
  warning-as-error compile/link pass; Windows PE retains 2 MiB stack
  reserve and
  existing IMM32/Skia runtime closure. The first Windows 11 Korean IME
  probe
  identified absent preedit presentation and caret-left defects, corrected in
  `70c7da7`.
  Revalidation of `guiyom-bin` `efb95f5` confirmed preedit underline presentation, preedit
  end/right
  caret, exactly-once commit of `U+D55C U+AE00`, and cross-`Text_Field`
  stale-retarget prevention
  all as native PASS. No duplicate text was
  observed on screen.
  However, do not claim from operator UI alone that the follow-up `WM_CHAR`/`WM_IME_CHAR`
  messages actually occurred;
  suppression of that message sequence belongs to deterministic
  coverage.
- Required targets: XCB/X11, Wayland, DRM/libinput, Microsoft Windows, Cocoa/macOS, Android, non-GUI/direct-input source.
- Priority: KEYMOD-03 source migration is complete; KEYMOD-04 cross/native acceptance is the current active work. On 2026-09-01 the user instructed pausing EBRA-PRE-03 again at the retained point after `060b52a` and returning to KEYMOD-04. Windows repeated/manual acceptance cannot yet be performed because the operator is away; this is not considered overall KEYMOD completion.
- synchronization audit: compared Linux/FreeBSD divergence on 2026-08-31. All 5 Linux-only commits after common ancestor `cb1b9b6` changed KEYMOD/roadmap/handoff documentation only, with no source changes. The later FreeBSD lineage re-audited these candidates and obtained direct approval as it evolved to the current contract; the Linux-only commits were therefore not cherry-picked. Current `main` and this roadmap are authoritative state.
- Windows native acceptance resumed on 2026-09-01 after the operator returned.
  Korean IME native acceptance remains complete. During the supplementary
  character probe, the operator observed a committed emoji with its caret drawn
  on the left, incorrect visible left/right cursor movement, and rapid `xxxx`
  input where only the first glyph painted until focus moved to another field.
  Preedit/cancel acceptance was paused because visual publication was no longer
  trustworthy. Deterministic regressions reproduced two independent defects
  before the fix: the emoji-end geometry query split the UTF-16 surrogate pair
  as `[2,3]` instead of querying scalar range `[1,3]`, and an invalidate
  arriving
  during an in-flight paint was lost when that paint cleared pending state. The
  current fix queries the complete adjacent Unicode scalar and preserves one
  Window-local paint rearm bit. Multiple invalidates coalesce into that one bit
  and a clean follow-up paint consumes it. Linux warning-as-error test linkage
  passes and restricted regression reaches 49/71 suites, 346 cases, and
  1,564/1,564 assertions; all 22 errors remain the existing XCB authorization
  boundary. UCRT64/release warning-as-error unit-test and demo PE linkage also
  pass with the accepted Skia artifacts. `guiyom-bin` `ed6e11d` packages the
  repaired PE files locally and is not pushed. Exact Windows resume is rapid
  ordinary text repaint, left/right caret, and emoji-caret native revalidation.
  Only after those visual gates pass should preedit/cancel and remaining
  Japanese candidate-conversion acceptance resume.
- Windows `ed6e11d` operator revalidation on 2026-09-01 verified all seven
  managed SHA-256 entries. The native unit test reached 61/62 suites, 394
  cases, and 1,808/1,808 passing assertions; the only failure occurred after
  the `No_Activate synthetic press does not request focus` assertions had
  passed, when `Session.Runtime_Fixture` reported a default-Runtime
  finalization failure. The fixture now preserves the failing `Clair.Status`
  and whether the default owner became empty, and a Windows-only regression
  repeats the same default Runtime + `No_Activate` Window teardown 32 times to
  amplify intermittent provider teardown faults. UCRT64/release
  warning-as-error linkage passes with this diagnostic suite, which raises the
  Windows registry to 63 suites. Operator execution of `guiyom-bin` `b71701b`
  then verified all seven managed SHA-256 entries and passed 63/63 suites, 397
  cases, and 1,819/1,819 assertions with zero failures; the Skia smoke
  executable and interactive demo also passed. The earlier teardown failure did
  not reproduce in this first diagnostic run, so no production teardown retry
  or workaround is justified. Exact next Windows action is to repeat the same
  diagnostic package enough to classify the earlier event as intermittent or
  reproducible. Manual rapid-text/caret and IME acceptance remains paused until
  that classification is established.
  While the operator is unavailable, this native-only checkpoint is deferred.
  Follow the portfolio [Active Execution Order](README.md#active-execution-order)
  for repository-local work. Resume here before making any further Windows
  native acceptance claim.

- exact resume: Wayland ordinary keyboard ingress/repeat and the Cim 3
  model-qualified key boundary are implemented. Guiyom warning-as-error
  production/test build passes; restricted regression reaches 346 cases and
  1,564/1,564 assertions with only the existing 22 XCB authorization errors.
  Native Wayland remains deferred because the restricted Sonbal account cannot traverse the
  desktop user’s runtime directory. Cocoa's current native checkpoint is above. Android
  has no SDK/NDK/cross compiler on this host. No concrete non-GUI producer
  exists in Guiyom, so do not invent a console/raw-input manager. Cim static-pic
  and Linux relocatable validation both pass. The approved Clair relocatable
  build produced `libclair.so` without tracked source changes; no Clair source
  was modified.

## 1. Purpose and Invariants

Guiyom low-level input publishes key/modifier facts observed by backends through a platform-neutral contract. Do not promote GUI shortcut policy, X11/GDK/Nimf mask layouts, or Win32/Cocoa/Android native enums into the core universal namespace.

Required principles:

- Do not silently reduce unknown information to inactive/zero.
- Generated text and key transitions are separate domains.
- Keyboard modifiers and pointer buttons are separate domains.
- Do not reinterpret observation-time facts using the current keymap/state after a queued event.
- Prioritize bounded/allocation-free value representation on the event hot path.
- Do not add mutable package/process global input state.
- If a backend provides stronger facts that the core cannot represent, use explicit partial/unavailable state.
- Do not combine Windows logo, Cocoa Command, Android Meta, or XKB Super/Meta/Hyper into `GUI` or one synthetic semantic.

### 1.1 Input translation layers

Do not treat `raw`, `physical`, `native`, `keycode`, `keysym`, and text as one key identity. When a backend observes a value for Guiyom, the kernel, display server, libinput, driver, or underlying toolkit may have already transformed the hardware scan stream. Therefore V1 does not claim universal preservation of actual hardware raw data; it distinguishes the following layers.

1. **Hardware/transport observation**: Information visible only below the source, such as AT scan sequences and HID reports. It is not required common input for Guiyom core.
2. **Source key identity**: Observation-time identity in the key namespace received by Guiyom backend ingress. Examples include X11 X keycode, Wayland/libinput evdev-style keycode, Win32 scan-code variants, and Cocoa keyCode. Because this value may already have undergone lower-layer translation, do not call it a `raw key`.
3. **Logical key identity**: Translation result after applying keymap/layout/modifier state. XKB keysym is a representative example. It may change independently of source identity.
4. **Generated text**: Compose/IME/text-input result. It is separate even from logical keys and is owned by section 6.

The official libinput keyboard API publishes keycode and press/release state from evdev devices and does not handle keyboard layouts. Logical translation is performed by a higher keymap layer such as compositor/toolkit/backend xkbcommon. Therefore libinput keycode and XKB keysym are not values at the same layer even in DRM/libinput.

The actual `nimf/bin/nimf-cons` implementation shows the same boundary. On FreeBSD, it switches the console to `K_RAW`, reads AT Set 1 scan bytes directly, and normalizes them into evdev `KEY_*` codes with `evdev_scancode2key()` taken from FreeBSD evdev translation logic. On Linux it feeds console keycodes read through `K_MEDIUMRAW` into the same XKB-facing path. Both paths apply XKB evdev offset `+8` to keycodes, create a keymap with `rmlvo.rules = "evdev"`, `model = "pc105"`, and then calculate logical keysyms through `xkb_state_key_get_one_sym()`. Thus `event.keycode` delivered to Cim is an XKB-compatible keycode, not a raw scan byte. Even within one actual non-GUI implementation, hardware/console observation -> evdev-style normalization -> XKB keycode/state -> logical keysym -> generated output are separate stages.

Because of this evidence, the previous single `key_model_value` packing of `XKB keycode + keysym` is not the KEYMOD-01 final candidate. Refine section 4 to separate source and logical identities and explicitly publish only the layers each backend actually holds.

## 2. Backend Audit Results

### XCB/X11 + XKB

The current `Key_Event.state` reduces X11 core state to 5 entries: Shift, Caps, Ctrl, Alt, Super. X11 Mod2/Mod3/Mod5 are lost, and Mod1=Alt and Mod4=Super are hardcoded. The X keycode supplied by XCB key events is a source key identity in the X server namespace, not a hardware raw scan; the logical keysym is translated separately in client/backend XKB state.

Current XKB update passes core event state only as depressed mods and passes 0 for latched/locked mods and layout group. It does not yet subscribe to runtime keymap/state change notifications.

X11 key event state is the state immediately before the event. XKB detectable autorepeat and NewKeyboardNotify/MapNotify/StateNotify are subjects for review when applying KEYMOD to the backend.

### Wayland + XKB

Current Guiyom Wayland backend has no keyboard path. The future path must distinguish `wl_keyboard.keymap`, `key`, separate `modifiers`, and repeat source. The `wl_keyboard.key` code is an evdev-style source identity with offset +8 applied when interpreted as an XKB keycode in the xkb_v1 keymap; logical keysym is translated by client/backend using supplied keymap/state. `modifiers` may also be used for backend XKB state synchronization independently of key transitions, so do not synthesize it as a Widget-targeted key event.

### DRM/libinput + XKB

Current modifier export is reduced to 5-bit Guiyom state. Libinput keyboard events supply evdev keycode and press/release state but do not perform layout translation. Guiyom DRM applies that source keycode to XKB state/keymap to obtain logical keysym. Current press reads symbol/modifier after XKB state update, while release reads before updating, making transition timing asymmetric. Guiyom owns the XKB state machine and can correct this through explicit ordering during implementation.

### Microsoft Windows

Win32 normal keyboard input is not a hardware raw stream. Keyboard drivers derive scan codes from hardware/HID input and map them to system virtual-key codes. `WM_KEYDOWN/WM_KEYUP/WM_SYSKEY*` carries virtual-key in `wParam` and scan-code/extended/context/repeat facts together in `lParam`. Character output is generated as separate messages such as `WM_CHAR/WM_SYSCHAR` through `TranslateMessage` and keyboard layout. Raw Input is a separate opt-in API supplying lower-level MakeCode/VKey; do not make it a prerequisite of the normal Guiyom window-event path.

Current Windows backend includes only Shift/Ctrl/Alt in modifier state and excludes `WM_SYSKEYDOWN/WM_SYSKEYUP` from the key path. Keydown/up uses `keyval=0` and `WM_CHAR` creates a separate `Key_Press`. Separate key identity, logical key, generated text, repeat/multiplicity, and system-key facts.

### Cocoa/macOS

macOS likewise does not expose the hardware scan stream directly to AppKit. Hardware scan codes are mapped by the system to hardware-independent virtual `CGKeyCode` values; Quartz keyboard events carry that virtual keycode and AppKit `NSEvent.keyCode` exposes the same hardware-independent code. `NSEvent.characters` is separately derived from a keyboard mapping and may be empty for dead keys; AppKit text-input handling remains a distinct higher-level path.

AppKit distinguishes `keyCode`, modifier flags, `keyDown/keyUp`, modifier-only `flagsChanged`, and characters/text-input paths. Current implementation status follows Current Checkpoint. Do not convert Command to XKB Super/Meta or synthetic GUI modifiers.

### Android

The Android input pipeline also performs translation before application delivery. EventHub reads kernel evdev events and uses the key layout map to map Linux key codes to Android key codes. InputReader updates modifier/meta state and InputDispatcher delivers the resulting event to the window. Application `KeyEvent` supplies Android `keyCode`, device-specific `scanCode`, and meta state; `KeyCharacterMap` owns key-to-character interpretation. `scanCode` is device-dependent, not a universal physical identity in the application contract.

Current Android backend has no keyboard path. `KeyEvent` supplies keyCode, scanCode, metaState, repeatCount, and cancellation flags; soft IME text may arrive through `InputConnection` without a key event. Do not reduce deprecated `ACTION_MULTIPLE` to an ordinary single Key_Press.

## 2.1 Seven-source translation matrix

This matrix does not make hardware raw data the common denominator. Distinguish ingress facts actually observed by each backend from subsequent translation. `transition identity` is an analytical term here, not a final public type/name yet.

### XCB/X11 + XKB

- ingress/prior translation: `KeyPress/KeyRelease.detail` is an X server keycode. The hardware scan stream has already passed through the X server/input stack. Event `state` is an X11 core modifier/group snapshot.
- pairing identity: Event keycode is a direct fact linking the same active press/release sequence. Do not call it hardware raw.
- logical observation: Interpret keycode through XKB keymap/state into one-or-more keysyms. `xkb_state_key_get_one_sym()` gives a single keysym only when there is exactly one symbol.
- modifiers: X key event state is treated as a pre-transition snapshot. Do not reinterpret keymap/state notifications and queued observations using current state.
- repeat: Server-side autorepeat is the default owner. Without DetectableAutorepeat, synthetic Release/Press pairs may occur; the backend must not expose fake releases as physical releases in the canonical stream.
- text boundary: Keysym is not committed text. XIM/compose/text conversion is separate text ingress.

### Wayland + XKB

- ingress/prior translation: `wl_keyboard.key` delivers evdev-style key code; in the `xkb_v1` keymap, the client adds +8 when using it as an XKB keycode. Keymap and modifier/group state arrive as separate events.
- pairing identity: Protocol `key` or lossless +8 XKB normalization can be used to pair active sequences. Neither is called hardware raw.
- logical observation: Client/backend computes XKB keysym using compositor-provided keymap and modifier/group state.
- modifiers: `wl_keyboard.modifiers` provides state synchronization separately from key transitions and may arrive without a focus surface. Do not automatically promote it to a public user action.
- repeat: Depending on protocol/version, client-side timer (`repeat_info`) or compositor-supplied `repeated` key event may be the owner. Do not duplicate repeat owners for one sequence.
- text boundary: Raw keyboard protocol and text-input/input-method commit/preedit are separate domains.

### DRM/libinput + XKB

- ingress/prior translation: Libinput keyboard events supply evdev keycode and press/release state. Libinput does not perform layout/keysym translation.
- pairing identity: evdev keycode or lossless +8 XKB normalization may be used as active sequence identity.
- logical observation: Compute keysyms in Guiyom-owned XKB state/keymap. Current source has asymmetric XKB state update/read order for press and release, so establish observation order before implementation.
- modifiers: Derived from Guiyom XKB state machine. Current 5-bit export loses information.
- repeat: Libinput keyboard events publish logical key state changes, so repeat generation is separately needed on the toolkit/compositor side. Repeat policy/timer is not public key identity.
- text boundary: Separate XKB symbol/compose and higher IME/text commit from key transitions.

### Microsoft Windows

- ingress/prior translation: normal window messages deliver a system virtual-key in `wParam`; `lParam` additionally carries OEM scan code, extended-key, previous-state and transition facts. This is already Windows keyboard-stack output, not hardware raw. `WM_SYSKEYDOWN/UP` belongs to the same key-transition family.
- pairing identity: bounded Win32 transition schema can preserve the event VK plus scan/extended facts needed to distinguish keys such as left/right modifiers. Raw Input is not a prerequisite for ordinary Guiyom keyboard support.
- logical observation: VK is a Windows key semantic, while character production is a later `TranslateMessage`/keyboard-layout step. Generic named-key projection can use VK semantics; do not equate VK with committed character text.
- modifiers: message-local facts plus queue-consistent key state must be used deliberately; current `GetKeyState`-only 3-bit export is insufficient for exact model facts.
- repeat: repeated key-down messages carry previous-key-state/repeat facts. Canonical public stream can still publish repeated ordinary Key_Press transitions without requiring public repeat metadata.
- text boundary: `WM_CHAR/WM_UNICHAR` and related character messages are text-domain output, not a second Key_Press. `WM_SYSCHAR` also must not be treated as ordinary committed application text.

### Cocoa/AppKit

- ingress/prior translation: `NSEvent.keyCode` is already a hardware-independent virtual key code. AppKit key events also expose modifier flags, optional mapped characters, special-key information and `isARepeat`.
- pairing identity: `keyCode` is the primary bounded transition identity available at AppKit ingress. Hardware scan codes below Quartz/AppKit are not required by the core contract.
- logical observation: `specialKey` and keyboard-mapped character observations exist, but `characters`/`charactersIgnoringModifiers` are strings and can be empty or multiple characters. They are not forced into one integer key model.
- modifiers: ordinary keyDown/keyUp and modifier-only `flagsChanged` are distinct AppKit paths. `flagsChanged` identifies a modifier-key event but does not provide one universal explicit direction bit; exact direction may require trustworthy backend-held per-key state. After state loss, do not guess a transition.
- repeat: key events provide `isARepeat`. Backend correctness may use it, but V1 common API does not need to promise first-vs-repeat classification merely because AppKit exposes the fact.
- text boundary: NSEvent mapped character strings are keyboard-mapping observations, while real text entry must integrate AppKit text-input/NSTextInputClient semantics; neither is transition identity.

### Android

- ingress/prior translation: Android EventHub/InputReader consumes Linux input and key-layout maps translate Linux key codes to Android key codes before application `KeyEvent`. `KeyEvent` exposes Android `keyCode`, device-specific `scanCode`, meta state, repeat count and cancellation flags.
- pairing identity: Android `keyCode` is the stable application-facing key semantic; `scanCode` is device-specific and Android documents it as unreliable/general-debug information. V1 must not require scanCode to manufacture portability.
- logical observation: `KeyCharacterMap` can map a key code plus meta state to character semantics, but Android keyCode itself also provides non-character named-key semantics. Keep character mapping distinct from committed text.
- modifiers: `metaState` contains Android modifier/lock facts. Exact pre/post relation is not assumed until platform contract/native validation proves it.
- repeat: repeated ACTION_DOWN events carry increasing repeat count; canceled sequences are explicitly flagged. Repeat count is source metadata, not necessarily a common public field.
- text boundary: soft IMEs are not required to emit KeyEvent; normal text delivery uses `InputConnection.commitText`/composition paths.

### non-GUI/custom (Nimf console evidence)

- ingress/prior translation: FreeBSD `nimf-cons` reads `K_RAW` AT Set 1 scan bytes, translates through `evdev_scancode2key()` to evdev `KEY_*`, then +8 into XKB keycode. Linux `K_MEDIUMRAW` feeds the same XKB-facing path.
- pairing identity: a direct-input source may choose a stable normalized identity after lossless transport decoding; the universal contract does not require exposing the original scan byte sequence.
- logical observation: current Nimf console then derives XKB keysym from its configured evdev/pc105 keymap. A custom source may use another model.
- modifiers: owned by that source's state machine/model. Do not assume X11 modifier bit layout.
- repeat: source may receive kernel/server repeat, generate repeat itself, or deliver only state transitions. Common contract should constrain canonical event semantics rather than impose one timer implementation.
- text boundary: Cim filtering and VT/text output occur after keycode/keysym observation, demonstrating that generated output is a later layer.

### Matrix-level consequences (not yet final API)

1. No mandatory backend requires a universal hardware-raw identity. Requiring one would force lower-level APIs or fabricated reconstruction on Windows/macOS/Android and would make the GUI contract less portable.
2. Every backend can provide or construct a bounded identity sufficient to associate an active key sequence, but the namespace and amount of prior normalization differ. Therefore the identity must be model-qualified or otherwise namespace-explicit.
3. Logical-key observation is genuinely separate from transition identity. XKB makes this explicit; Windows, AppKit and Android expose differently shaped translated/key-semantic facts, so V1 must not assume all logical observations fit an XKB keysym integer.
4. Generated text remains a separate layer on every mandatory backend. This strengthens, rather than weakens, the earlier text-separation direction.
5. Repeat delivery/timer ownership differs sharply, but repeated press multiplicity is representable in the canonical event stream. Public repeat metadata is therefore not yet justified solely by native availability.
6. Modifier-only state synchronization is source-specific. Wayland explicitly has state-only synchronization; Cocoa has `flagsChanged`. This must be handled without inventing transitions when direction/identity is not trustworthy.

### Authority references used for the matrix

- xkbcommon current keyboard-state/keymap documentation: https://xkbcommon.org/doc/current/group__state.html and https://xkbcommon.org/doc/current/keymap-text-format-v1-v2.html
- current Wayland core protocol generated view plus locally installed protocol/header evidence: https://wayland.app/protocols/wayland
- libinput keyboard API: https://wayland.freedesktop.org/libinput/doc/latest/api/libinput_8h.html
- Win32 key/character messages: https://learn.microsoft.com/en-us/windows/win32/inputdev/wm-keydown and https://learn.microsoft.com/en-us/windows/win32/learnwin32/keyboard-input
- AppKit/CoreGraphics key semantics: https://developer.apple.com/documentation/appkit/nsevent and https://developer.apple.com/documentation/coregraphics/cgkeycode
- Android input/key mapping and KeyEvent/InputConnection: https://source.android.com/docs/core/interaction/input , https://source.android.com/docs/core/interaction/input/key-layout-files , https://developer.android.com/reference/android/view/KeyEvent , and https://developer.android.com/reference/android/view/inputmethod/InputConnection

## 3. Modifier-state direction — structure approved, public name undecided

Conceptual value:

```text
modifier-state value (public type name pending)
  standard_known   : 32-bit
  standard_active  : 32-bit
  model_id         : opaque fixed-size stable schema identity
  model_known      : 64-bit
  model_active     : 64-bit
  model_coverage   : Complete | Partial | Unavailable
  state_position   : Before_Transition | After_Transition |
                     Relation_Unspecified
```

Invariants:

```text
standard_active subset_of standard_known
model_active    subset_of model_known
```

Standard V1 defines informational Shift, Control, and Alt only. It is not accelerator policy. Because cases such as Win32 AltGr exist where Control+Alt native facts do not mean an application Ctrl+Alt shortcut, exact consumers use model facts or separate policy.

Caps/Num/Scroll, XKB Mod1..Mod5, XKB Super/Meta/Hyper, Windows logo, Cocoa Command, Android Meta/Sym/Function, and so on remain model-specific facts.

`model_id` identifies the modifier-state schema, not the Display backend. XCB, Wayland, and DRM can share a model ID when publishing the same XKB schema. Identity is a fixed-size stable value, but KEYMOD-01 does not fix its width. Use a new identity if schema meaning changes.

XKB V1 identity:

```text
real:    Shift Lock Control Mod1 Mod2 Mod3 Mod4 Mod5
virtual: NumLock Alt LevelThree LevelFive Meta Super Hyper ScrollLock
```

Do not hardcode Mod1=Alt or Mod4=Super. A Linux libxkbcommon 1.7 probe confirmed the default keymap publishes the above 16 names and virtual-to-real mapping can be computed from the keymap. Mappings can overlap; do not merge Alt/Meta or Super/Hyper identities.

`Complete` means there is no silent loss of active identities the schema is intended to retain. `Partial` means active/potential identities cannot be represented safely and `Unavailable` means model state itself is absent.

Do not force state relation into a common pre/post model. X11 publishes `Before_Transition`; backends unable to prove an exact relation publish `Relation_Unspecified`.

### 3.1 Standalone modifier-state publication — revised candidate

Rechecking the seven-source matrix found no common consumer/backend constraint requiring a V1 public standalone modifier-state event. Therefore retaining state-only synchronization as backend-owned is the revised minimum candidate.

In Wayland, modifier-key press/release itself is delivered through `wl_keyboard.key`, and if the key changes modifier state, resulting `wl_keyboard.modifiers` follows. `modifiers` can be sent for state synchronization even without a keyboard focus surface; it is needed for backend-local XKB state update, but is not justification for synthesizing a Widget-targeted public event.

Cocoa `flagsChanged` is a native key event denoting modifier-key press/release; `NSEvent` carries keyCode and modifierFlags. However, do not assume individual key direction can always be reconstructed safely from device-independent aggregate flags alone, such as when left/right keys of the same semantic modifier are used simultaneously. V1 does not synthesize unproven Key_Press/Release.

Current shortcut/IME requirements are satisfied by attached modifier snapshots on non-modifier key transitions. Add stronger key/model capability if actual consumer requirements establish modifier-only exact key capture or public modifier-state change notifications. Until then, the minimum-sufficient candidate uses state-only native notifications for backend state synchronization without adding a separate public event.

This does not change the modifier-state value. `state_position` describes its
proven relation to the containing key or mouse-button transition. Button events
carry the same immutable value, defaulting to unavailable; queueing, replay and
Widget delivery never resample native state. Copying a snapshot before queue
admission does not itself prove `Before_Transition`.

For button input, XCB preserves the event's low eight core modifier bits and
projects Shift/Control with `Before_Transition`. Alt remains unknown: Mod1 is
not Alt, and a reseeded held-key bitmap can be newer than the queued button.
Cocoa copies that NSEvent's flags through the existing schema. Windows copies
message-local MK_SHIFT/MK_CONTROL; Alt and model-specific facts remain unavailable.
Wayland copies the latest actual same-seat modifier notification while its
existing XKB observation is valid; keymap/focus reset invalidates it, including
the enter-to-modifiers gap. A notification without keyboard focus is valid.
DRM copies its available owner-local XKB state at callback ingress. These last
two are latest-known observations, not a reconstruction at the button's native
timestamp; libinput can deliver delayed events. All except XCB use
`Relation_Unspecified`. No standalone modifier event or second tracker is needed.

## 4. Accepted key-transition direction — representation pending

The seven-source matrix shows the minimum V1 candidate separates **source-key observation**, **logical-key observation**, and **modifier observation**, rather than commonizing hardware raw data. Abandon the previous single packed model of XKB keycode+keysym.

Conceptual shape (public names/widths pending):

```text
key-transition
  source_key
    model_id : fixed-size stable schema identity
    value    : fixed-size schema-defined observation

  logical_key
    standard_key : Guiyom-owned projection or No_Standard_Key
    model_id     : optional translated-key schema identity
    value        : fixed-size schema-defined translated observation
    coverage     : Complete | Partial | Unavailable

  modifier_state : section 3 observation
```

### 4.1 Source-key observation

`source_key` does not mean a hardware raw/physical key. It is a bounded key namespace observable at Guiyom backend ingress or after lossless normalization. The model schema defines value meaning and scope. Common V1 does not guarantee per-device/global uniqueness or cross-session persistence, because multiple underlying devices may be aggregated as in the X11 core keyboard. A stronger backend may retain more source facts in its own model schema.

Candidate mappings:

- XCB/X11: X/XKB event keycode.
- Wayland: Protocol evdev-style `key` or lossless +8 XKB-keycode normalization.
- DRM/libinput: evdev keycode or lossless +8 XKB-keycode normalization.
- Win32: retain VK + scan/extended facts in one bounded Win32 source-key schema. Raw Input is not required.
- Cocoa/AppKit: hardware-independent `NSEvent.keyCode`.
- Android: use Android keyCode as the default source semantic; add scanCode/device-specific facts only when the schema demonstrates actual need and stability.
- non-GUI/custom: stable bounded namespace actually held by the source; core does not require transport raw bytes.

`source_key` does not automatically imply exact/native shortcut policy. In particular, semantics of device aggregation, keymap changes, and platform normalization are model-specific.

### 4.2 Logical-key observation

`logical_key` is an observation applying keymap/layout/modifier semantics to a source key. It differs from press/release source identity and generated text. If the source cannot safely supply a single fixed-size logical value, leave model coverage Partial/Unavailable; do not falsely reduce native strings or multiple symbols to one number.

Standard V1 projection candidate:

```text
Backspace Tab Enter Escape Space
Home Left Up Right Down End Delete
Shift Control Alt
```

Project Shift/Control/Alt only when generic modifier-key transitions can be published safely. Left/right distinctions are model-specific. Do not merge Command/Windows-logo/Android Meta/XKB Super/Meta/Hyper into one universal GUI key. Printable letters/digits/punctuation are excluded from V1 Standard projection; shortcut/accelerator normalization belongs to a separate policy layer above the logical model.

Candidate logical models include XKB keysym, Win32 VK semantics where appropriate, Cocoa fixed special/basic observations when safely representable, Android keyCode semantics, and custom source models. A backend may legitimately publish only Standard projection when no useful fixed-size model-specific logical value exists.

## 5. Repeat, cancellation, reset — revised candidate

### Repeat — candidate to remove V1 public metadata

The seven-source matrix shows repeat availability varies by platform, but no requirement that common consumers must know native repeat provenance. Therefore removal of `repeat_status`/repeat count from the V1 key-transition payload is the minimum candidate.

Canonical rules:

- If a source/backend publishes additional key-down due to a held key, Guiyom publishes an ordinary `Key_Press`. V1's common API does not guarantee whether this is initial or repeat.
- Do not expose X11 synthetic autorepeat Release as physical release. Request/verify DetectableAutorepeat; the unsupported fallback must deterministically suppress synthetic pairs.
- Paths needing a repeat generator, such as Wayland/DRM, must have just one owner per active sequence. If upstream supplies repeated presses, do not start a duplicate timer.
- Stronger source metadata such as Win32 repeat count, Android repeatCount, and Cocoa `isARepeat` can support backend internal correctness, but do not mechanically promote it to a V1 public field. Do not expand the bounded queue explosively by the native count merely because it is large.
- V1 consumers do not depend on repeat classification. Add separate capability if demonstrated consumers such as games/raw-input/accessibility later require first-vs-repeat provenance.

Repeat-timer ownership/consume-to-forward continuity issues confirmed in the 2022 Nimf Wayland investigation remain separate integration concerns. Adding a public repeat flag does not solve them. The text-input/IME integration gate verifies ownership and forwarding continuity.

### Key_Cancel — candidate to retain

Publish `Key_Cancel` only when the source explicitly reports that a specific key sequence ended with cancellation rather than normal release. Android canceled key-up is a concrete example. Falsely translating it into release may execute release-triggered actions, so preserving cancellation facts has practical correctness value.

`Key_Cancel` carries the same source/logical/modifier observations the event can supply. Never synthesize it if the source does not provide cancellation semantics.

### Focus_Out

`Focus_Out` is targeted focus lifecycle. It does not itself synthesize per-key release/cancel/reset. Publish separate Input_Reset only when the backend determines that focus transition actually lost input continuity.

### Input_Reset — candidate to retain

`Input_Reset` means held-state continuity in the Session input stream can no longer be trusted. Queue pressure and backend/host callback staging follow the single contract in `../architecture/runtime-model.md`.

KEYMOD migration converted these semantics to explicit input reset. Later, before public release, PPCA-06B2 confirmed no external compatibility obligation and removed the inert `Sync_Barrier` event identity itself. Actual `Input_Reset` follows these contracts:

- Invalidate/clear held key/button/capture bookkeeping.
- Do not synthesize a list of missing Key_Release/Mouse_Button_Release events.
- V1 uses Session-wide reset because the current public stream has no device/seat identity. Do not add per-device reset before a demonstrated requirement.

## 6. Generated text and text-input migration gate — revised candidate

The seven-source matrix more strongly supports generated-text separation. Generated text is not a key transition. One key press may generate no text or multiple Unicode scalars, and mobile/soft IME may commit text without hardware key events.

Therefore do not include Unicode text payload in the canonical key-transition value.

Current compatibility problem:

- `Key_Event.keyval` serves both X11-style logical keysym and simple printable-text fallback.
- `Text_Field` directly converts printable keyval ranges to UTF-8.
- Windows sets keydown/up to `keyval=0` and publishes `WM_CHAR` as a second Key_Press.

Establish the minimum text-input ingress/compatibility gate before KEYMOD-02 source migration. This gate:

- Keeps committed Unicode text and preedit/composition lifecycle outside the key namespace.
- Represents zero/one/many Unicode scalars and soft-IME commits without key events.
- Has bounded ownership/lifetime and does not retain borrowed native string pointers in the queue.
- Can maintain Linux/FreeBSD XKB + Cim 2.x compatibility behavior through an explicit adapter.
- Does not disguise Win32 character messages, Cocoa text-input system, or Android InputConnection as Key_Press.

This gate does not mean a full IME/widget redesign. It is the minimum migration boundary preventing the canonical key API from reintroducing text/key conflation.

## 7. Accepted event-integration direction — representation pending

```text
Key_Press / Key_Release / Key_Cancel
    -> source-key observation
     + logical-key observation
     + modifier-state observation
    -> no V1 public repeat field

state-only modifier synchronization
    -> backend-owned state update
    -> no synthetic Widget event

Focus_Out
    -> targeted focus lifecycle

Input_Reset
    -> Session-wide input-continuity invalidation
    -> no synthetic missing-release list

text commit / preedit
    -> separate text-input contract, not Key_*
```

Native state synchronization independent of key transitions, such as Wayland `modifiers`, is handled as backend-owned state update. Cocoa `flagsChanged` is published as Key_Press/Release only when trustworthy backend-held state establishes exact modifier-key direction; if continuity is uncertain, do not fabricate transitions. Repeat is delivered as ordinary Key_Press multiplicity, without promising first-vs-repeat provenance in the V1 common API. Reset does not produce fake releases, and text commit does not produce fake Key_Press.

## 7.1 FreeBSD environment validation

FreeBSD resume host package versions were inspected without starting a competing build: xkbcommon/xkbcommon-x11 1.13.2, xcb-xkb 1.17.0, Wayland client 1.25.0. The active FreeBSD desktop/runtime is X11, not Wayland. Therefore FreeBSD native KEYMOD validation applies to XCB/XKB (and DRM where separately exercised); Wayland 1.25 header inspection on this host is API/capability evidence only. The Linux VM is the active Wayland runtime and remains the native Wayland validation environment.

The 1.13.2 headers define real modifier names separately from virtual names and document that `xkb_state_mod_*_is_active` supports virtual modifiers since 1.8.0. The API also warns that virtual modifiers may overmatch when multiple virtual modifiers map to overlapping real modifiers. `xkb_mod_mask_t` remains 32-bit on this host.

`xkbcli compile-keymap --layout us --modmaps` confirmed the keymap-dependent encodings directly: Alt and Meta both encode through Mod1; Super through Mod4; NumLock through Mod2; LevelThree through Mod5; LevelFive through Mod3. Hyper and ScrollLock are emitted as canonical virtual modifiers marked incompatible with X11. This reinforces keeping real and virtual identities distinct and not treating active-query or real-mask equivalence as identity equivalence.

An operator-run probe against the active FreeBSD X11 server at `DISPLAY=:0.0` confirmed that the live keymap declares NumLock, Alt, LevelThree, Super, LevelFive, Meta, Hyper, and ScrollLock virtual modifiers. Its real modifier maps include Control->LCTL, Shift->LFSH/RTSH, Mod1->LALT/ALT/META, Lock->CAPS, Mod2->NMLK, Mod5->LVL3, Mod4->LWIN/RWIN/SUPR, and Mod3->LVL5. The live X server therefore independently confirms overlapping semantic identities and non-semantic Mod1..Mod5 positions; no Mod1=Alt or Mod4=Super core rule is permitted.

The same operator session reported X server autorepeat enabled with 500 ms delay and 20 Hz rate. This is server repeat-policy evidence only; it does not prove that a Guiyom XCB client has requested and obtained XKB DetectableAutorepeat. KEYMOD backend implementation must verify that per-client capability separately and provide a deterministic fallback when unavailable.

Wayland 1.25 headers define `WL_KEYBOARD_KEY_STATE_REPEATED` since `wl_keyboard` version 10. This differs from the older Linux builder header previously audited, which exposed only pressed/released states. This remains backend capability evidence; the revised V1 candidate does not expose a common repeat-status field. A backend may consume explicit repeated state or use a proven repeat generator while publishing ordinary Key_Press occurrences.

These version differences do not require a public API change. They demonstrate why backend capability/version determines which common facts are known.

## 8. Size and bounded-cost evidence

Current FreeBSD warning-as-error regression fixes the implemented representation at:

```text
Input_Model_Id / Input_Model_Value      64 bits each
Standard_Key                            32 bits
Standard_Modifier_Mask                  32 bits
Key_Event                               88 bytes
Window_Resize_Event                     88 bytes
Event                                  136 bytes
```

The Session event queue defaults to 256 entries, so current Event payload storage is approximately 34 KiB/Session. KEYMOD itself retained the prior 32 KiB footprint; the subsequent independent presentation revision adds 2 KiB. No hot path allocation or process-global registry is added. Deterministic regression fixes `Key_Event=88` and `Event=136`.

In the current C header, `guiyom_event_t` is an opaque forward declaration, so this redesign has no constraint requiring preservation of a concrete C event struct ABI. As Guiyom had not been externally released, PPCA-06B2 defined `guiyom_event_type_t` as a fixed signed 32-bit value and explicitly fixed all event identities. The inert `Sync_Barrier` and later `UI_Update_Tick` slots were removed. Exact current event identity values are owned by `include/guiyom.h` and verified by `tests/c-api/static_link_smoke.c`. Do not use numbers from before tick removal as the current contract.

## 9. Cim 3.x co-design boundary

The integer namespace of Cim 2.x `CimEvent`'s `state/keyval/keycode` varies by
bridge. GTK bridge passes GDK values, whereas Qt bridge passes nativeModifiers/
nativeVirtualKey/nativeScanCode, so Cim runtime must not reverse-convert canonical
facts into one legacy integer
namespace.

The sibling Cim 3 working tree now implements `CimKeyEvent`: 64-bit model IDs/
values, separate source/logical/modifier observations, Standard projection,
coverage, modifier-state position, and distinct press/release/cancel. The
canonical plugin callback consumes the first former vtable reserved position.
`filter_event` remains compatibility-only and Cim performs no generic
canonical-to-legacy conversion. The libhangul sample performs its own bounded
model-aware adaptation only for X11 or evdev source + XKB logical facts, and
requires the modifier bits it uses to be known. Unsupported models and cancel
are not rewritten as XKB, release, or reset.

Guiyom's shared `Widget.Text_Input_Cim` adapter calls
`Cim.IC.filter_key_event` directly. It explicitly maps the currently shared
X11/XKB/evdev schemas. Guiyom-owned Win32 schemas and any unknown future schema
are downgraded to unavailable model-specific facts while preserving valid
Standard projection. Deterministic regression fixes exact evdev/XKB transfer,
Win32 fail-closed behavior, and generic unknown-model fail-closed behavior.

## 10. KEYMOD packages

The completed package records below preserve their original validation scope and
environment limits. The Current Checkpoint owns later backend progress, including
Cocoa implementation; original unavailable-environment notes are not current
availability claims.

### KEYMOD-01 — complete

Seven-source fact audit and minimum architecture direction design are complete; the user approved revised choices 1~3 on 2026-08-30.

### KEYMOD-02 — complete

After first closing the text-input prerequisite, implemented canonical bounded representation. `Guiyom.Events` has source/logical/modifier observations, exact Standard projection, coverage/known masks, `Key_Cancel` payload, and Session-wide `Input_Reset`. XCB/DRM producers and common Widget consumers migrated to the new representation, and deterministic size/invariant/reset tests were added. 2026-08-31 current-source FreeBSD X11 acceptance passed 70/70 suites, 453 cases, 2,227/2,227 assertions, zero failures.

### KEYMOD-03 — complete

Completed backend exactness and source migration implementable with current concrete/toolchain evidence.
Cocoa/Android, lacking platform toolchains, are transferred without guessing and adding unverified code
to KEYMOD-04 as explicit unvalidated/unimplemented platform debt. This is not a claim of
complete production support for those backends; when actual toolchains become available, close build/mapping/native
acceptance in KEYMOD-04.

- XCB/XKB: complete subcheckpoint. Standard Alt is calculated by exact Alt_L/Alt_R held-key tracking; DetectableAutorepeat is requested/verified and bounded classic-repeat fallback provided. Synchronize keymap/effective-group authority via NewKeyboardNotify/MapNotify/StateNotify, and fail closed on stale authority.
- DRM/libinput/XKB: source/deterministic exactness and authorized FreeBSD X11 integration acceptance complete. Real Shift/Lock/Control/Mod1..Mod5 facts are exact lower-8 model bits with `Partial` coverage for unresolved virtual identities; unsafe Mod1→Standard Alt projection is removed. Current-source acceptance is 71/71 suites, 460 cases, and 2,257/2,257 assertions with zero failures.
- Win32: ordinary generated text was separated in `2d24328`. IMM32 `WM_IME_*`
  composition/result exact ingress is also implemented and passed Debian warning-as-error and
  cross-source validation. LLVM 21 Windows Skia binding, unit-test/
  Skia/demo PE final link/import inspection, and runtime handoff staging are also complete.
  Operator-run Windows 11 `guiyom-bin` `efb95f5` revalidation passed 62/62 suites,
  393 cases, 1,798/1,798 assertions, Skia smoke, and demo run with zero failures;
  Korean IME preedit underline, caret-right,
  exactly-once commit,
  and cross-`Text_Field` stale-retarget prevention all have native PASS. The remaining
  Win32
  manual gate covers Japanese composition/conversion/commit, cancellation,
  and supplementary characters. Full TSF text-store adapter is opened as a separate subcheckpoint
  when native evidence requires it.
- Wayland: ordinary keyboard ingress and repeat ownership are implemented. The
  backend binds one `wl_seat` at protocol version <= 7, maps `xkb_v1` keymaps
  with a 4 MiB fail-closed bound, translates `wl_keyboard.key` from evdev-style
  code through XKB `+8`, and treats `modifiers` only as backend XKB state sync.
  Focus enter/leave targets the owning surface without synthesizing modifier
  transitions. `xkb_keymap_key_repeats()` selects repeatable keys. `repeat_info`
  owns one backend-task timer sequence: a one-shot initial delay followed by one
  repeating Clair timer. Clair coalesces elapsed timer periods, so the backend
  does not emit catch-up bursts. A generation token invalidates repeat on key
  release, focus loss, keymap loss, repeat-policy changes, and rate zero. Repeat
  presses use timestamp zero rather than fabricating a compositor timestamp.
  Warning-as-error production/test build and current restricted regression
  pass after the repeat delta: 343 cases and 1,544/1,544 assertions, with only
  the existing 22 XCB authorization errors. Native Wayland keyboard/repeat
  acceptance remains pending because the active Wayland login session belongs
  to the desktop user while Sonbal runs as a separate execution account and the runtime dir is mode 0700.
- Cocoa: no macOS machine or SDK environment exists. KEYMOD-03 does not add
  uncompiled AppKit input code; this remains an explicit KEYMOD-04
  unimplemented/unvalidated platform debt and is not production support.
- Android: this host has no Android SDK, NDK, `adb`, `ndk-build`, or Android
  target clang. KEYMOD-03 does not add unverified platform code; this remains
  an explicit KEYMOD-04 unimplemented/unvalidated platform debt and is not
  production support.
- non-GUI: the contract remains mandatory, but Guiyom has no concrete direct
  input producer today. Per the existing scope rule, do not invent BSD console/
  Linux VT/raw-device machinery without a concrete backend or consumer.
- Cim 3: canonical model-qualified key boundary and Guiyom `Text_Field` adapter
  migration are implemented. Full Linux release static-pic validation passes
  6/6 suites, 14 cases, and 52/52 assertions including GTK3, Qt6, and nested
  host. Linux relocatable validation passes 6/6 suites, 13 cases, and 52/52
  assertions including GTK3 and Qt6. The relocatable run exposed stale Cim
  exports for the V3 text/key APIs; Cim `fdca206` fixes the export map.

### KEYMOD-04 — complete

Closed all applicable warning-as-error builds, deterministic/integration tests, and cross-build/native acceptance. For unavailable native environments, recorded build/mapping evidence and unvalidated status; Cocoa/Android, for which KEYMOD-03 did not guess source implementation because toolchains themselves were unavailable, remain unimplemented/unvalidated without claiming production support. As this gate is closed, Nimf S12 reduced-modifier Add capture is no longer blocked by Guiyom KEYMOD.

## 11. Historical closure and subsequent validation evidence

Current work selection is owned by the [portfolio index](README.md); this section
preserves the dated KEYMOD closure evidence and does not reactivate its old next
package or environment assumptions.

KEYMOD-03 and KEYMOD-04 are complete. The closing current-HEAD validation
refresh on 2026-09-01 produced the following evidence without modifying
`third-party/`:

- Linux test registry regeneration and the full `guiyom_tests.gpr`
  warning-as-error compile/link path pass using the existing Skia artifacts.
- The focused canonical/XCB KEYMOD runner passes 2/2 suites, 10 cases, and
  50/50 assertions. It covers bounded canonical representation, Cim mapping,
  evdev/XKB exact transfer, Win32/unknown-model fail-closed behavior, XCB
  handwritten ABI sizes, synthetic-repeat pairing, synchronized group authority,
  and exact held-Alt projection.
- The current Linux restricted regression reaches 49/71 suites, 352 cases, and
  1,606/1,606 passing assertions. All 22 failed suites are the existing Sonbal
  XCB authorization boundary (`XCB_CONN_CLOSED_PARSE_ERR`); assertion and
  diagnostic failures remain zero. Linux `test-skia` succeeds from a writable
  temporary directory.
- Sibling Cim release `rake test` passes 6/6 suites, 14 cases, and 52/52
  assertions while rebuilding the static-pic and relocatable paths plus GTK3,
  Qt6, libhangul, and nested-host coverage. Clair and Cim remain Git-clean.
- The documented UCRT64 debug prerequisites were regenerated from clean Clair
  and Cim source. Current Guiyom HEAD then warning-as-error cross-compiled the
  complete Windows 63-suite test graph and final-linked
  `guiyom-unit-tests.exe`, `test-skia.exe`, and `guiyom-demo.exe` using the
  already-built `skiada` import library. The unit-test and demo PEs retain the
  2 MiB stack reserve; their imports still include `skiada.dll`, `IMM32.dll`,
  `USER32.dll`, `KERNEL32.dll`, and `libwinpthread-1.dll` where applicable.

Windows `guiyom-bin` `b71701b` remains the latest operator-run native evidence:
63/63 suites, 397 cases, 1,819/1,819 assertions plus Skia smoke and demo PASS.
`git diff 2fc338b..HEAD` over the KEYMOD-sensitive Windows/XCB/DRM/Wayland,
Events, Text_Field key-adapter, and KEYMOD-test paths is empty, so the later
Provider/Runtime PRE-03 commits do not invalidate that native key/input evidence;
the current-HEAD Windows warning-as-error cross-build/final-link additionally
proves integration compatibility. Native Wayland remains blocked by the desktop user’s
login-session runtime directory, Cocoa/macOS lacks a build/native environment,
Android lacks SDK/NDK/toolchain, and no concrete non-GUI producer exists. These
remain explicit unvalidated or unimplemented platform debts, not fabricated
production support.

The remaining Windows rapid repaint/caret, supplementary-character presentation,
preedit cancellation, and Japanese composition/conversion checks are retained as
text/IME presentation native QA. They do not change key-transition identity,
modifier observation, generated-text separation, or the Guiyom-to-Cim canonical
key mapping and therefore are not KEYMOD-04/Nimf-S12 blockers. Repeated provider
teardown runs remain lifecycle reliability evidence, likewise outside the
key/modifier semantic gate after the 63/63 diagnostic PASS.

At that checkpoint, Nimf S12 reduced-modifier Add capture was unblocked and the
next Guiyom package was EBRA-PRE-03. That historical resume is superseded by the
[portfolio index](README.md); it is not an instruction to reopen completed PRE work.

The Cim 3 canonical key boundary and the Guiyom adapter migration are now
implemented in the local working trees. Cim static-pic `-we` build, strict C
plugin/sample builds, `test-cim`, and legacy plus canonical libhangul V3
composition pass. Full Linux release static-pic `rake test` passes 6/6 suites,
14 cases, and 52/52 assertions with GTK3, Qt6, and nested-host included. Linux
release relocatable `rake test` passes 6/6 suites, 13 cases, and 52/52
assertions with GTK3 and Qt6 included. The approved Clair relocatable build
created `libclair.so` without tracked source changes. The first Cim shared run
found missing exports for `cim_ic_set_text_callbacks` and
`cim_ic_filter_key_event`; Cim `fdca206` fixes them and the full run passes.
The sibling canonical-key checkpoint is `a0bdbe9`; Cim `fdca206` is the shared
export fix. The current Cim branch is synchronized with `origin/main`.

Guiyom warning-as-error production/test build passes against that Cim working
tree. Restricted regression reaches 49/71 suites, 346 cases, and 1,564/1,564
assertions; all 22 errors remain the existing XCB authorization boundary. The
key-model regression still proves exact evdev/XKB transfer and fail-closed
Win32/unknown model handling. The new headless regressions also prove that
complete supplementary scalars are used for caret geometry and that invalidates
arriving during paint are retained as one bounded follow-up paint obligation.
Before the fix both regressions failed deterministically. A UCRT64 strict C23
probe of the Cim public header also passes. On 2026-09-01 the approved
build-only
Clair Windows generated state was regenerated without tracked source changes,
Cim static-pic rebuilt, and current Guiyom UCRT64/release warning-as-error
unit-test, Skia-smoke, and demo PE files linked successfully. The unchanged
previously accepted `skiada.dll` is reused and no `third-party/` source is part
of this fix. Unit-test and demo PE files retain the 2 MiB stack reserve and
imports of `skiada.dll`, `IMM32.dll`, and `libwinpthread-1.dll`. `guiyom-bin`
`ed6e11d` contains the repaired acceptance package locally and awaits operator
transfer/push.

Remaining native/toolchain debts are explicit rather than blockers for claims
that were not tested: first revalidate Windows rapid text repaint, left/right
caret placement, and supplementary-character caret placement. After those
visual gates pass, resume Windows preedit cancellation and Japanese
composition/conversion/commit acceptance; native Wayland keyboard/repeat through
the desktop user’s login session; Cocoa build/native acceptance without a macOS host;
and Android build/native acceptance without an SDK/NDK. The non-GUI contract
remains a mandatory design target, but no concrete Guiyom producer currently
justifies a new raw-input backend.

Exact next operational point is to preserve unavailable platform acceptance as
explicit debt and revisit it only when its real toolchain/session is available.
KEYMOD no longer blocks Nimf S12. The next Guiyom-local implementation package is
EBRA-PRE-03 at its preserved Paragraph/Factory ownership audit.
