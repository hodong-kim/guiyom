# C API Ownership and Lifetime

## Scope

This document defines ownership, lifetime, and memory-management contracts
for the public Guiyom C API boundary. The public declarations are owned by
`include/guiyom.h`; Ada export implementations are rooted at `Guiyom.C`.

The rules in this document apply to all exported opaque handles, callbacks,
and dynamically allocated resources returned by the C API. Native callback
symbols used internally to connect bundled backend C code to Ada are not public
API. The Linux/FreeBSD shared-library export policy keeps those callback symbols out
of the dynamic symbol table; their presence in static objects or implementation code
does not enlarge the C ABI contract.

---

## Terminology

- **C API** identifies the functions, types, handles, callbacks, and ownership
  contracts exposed by Guiyom to C callers.
- **C ABI** identifies binary details such as exported symbols, calling
  conventions, type sizes, alignment, and record layout.
- **Bindings** identify declarations and thin wrappers used by Ada code to call
  external C or C++ libraries.
- **FFI** is reserved for language-interop discussion that genuinely spans more
  than one specific API or binding direction.

---

## General Principles

### Opaque Handles

Opaque handles represent Ada-managed objects.

Examples:

```c
guiyom_widget_t *
guiyom_adapter_t *
guiyom_radio_group_t *
```

Opaque handles are identity-based objects and must not be copied as value
objects at the semantic level.

Passing opaque handles by value in C is allowed only as handle transport.

### Ownership Is Explicit

Each exported API defines whether ownership is:

- retained by caller
- transferred to callee
- shared through retain/release
- temporary and non-owning

Ownership must not be inferred implicitly.

### Fail-Fast and Foreign-Value Rejection

The C API layer does not introduce defensive null guards solely to suppress
programming errors. Invalid non-null handles, invalid ownership, stale object
identity, and internal contract violations are expected to fail immediately
rather than silently masking defects, unless a specific API documents a
sentinel or no-op result.

Plain C scalar input is a separate boundary concern. When a public API has no
exception/status channel, values that cannot even be represented by the Ada
subtype used internally must be rejected before conversion rather than leaking
an Ada range exception across the C ABI. This is a narrow foreign-value guard,
not a blanket exception catcher: once input is representable, semantic protocol
or lifecycle contract violations remain fail-fast unless that API explicitly
promises rejection.

For List_View, `guiyom_widget_list_view_set_selected_index` ignores negative or
out-of-range indices, matching the existing Combo_Box C setter policy.
`guiyom_widget_list_view_items_changed` ignores non-positive positions and
negative removed/added counts before Ada subtype conversion; a representable
but inconsistent splice remains a contract violation.

### Standalone Library Bootstrap

The canonical `libguiyom` is a standalone Ada library shared by Ada and C consumers,
with automatic library initialization disabled. A C host calls `guiyom_init()` once
before using other Guiyom C API operations and calls `guiyom_finalize()` once after all
Guiyom-owned objects and references have been released. Ada consumers import
`guiyom.gpr` and use normal Ada binder coordination instead of calling these C bootstrap
functions. The functions initialize and finalize only the standalone Ada library
runtime; they do not create or own a `Guiyom.Runtime`, Session, Window, Display,
Renderer, or event loop.

### Application Host Ownership

`guiyom_context_t` is reserved as the opaque identity for one explicit C
application-host owner. It is not a process-wide current context. The first
functional host implementation owns exactly one target-selected
`Guiyom.Default_Runtime.Owner`, one explicit Session that leases that Runtime,
one Clair Event Loop context, and the Session/Event Loop adapter that supplies
processing opportunities. Keeping the default Runtime owner beside the Session
preserves the status-returning Runtime boundary before Session initialization;
it does not create a second Runtime or change per-host backend selection.
Multiple host contexts may therefore coexist without sharing mutable GUI
authority.

The first host surface is owner-driven rather than attached to an arbitrary
foreign event loop. It exposes bounded `iterate` processing on the context's own
Clair Event Loop instead of adding a blocking process-global run-loop. This
choice keeps Linux/FreeBSD descriptor sources and Windows waitable-HANDLE sources
behind the existing target-selected `Guiyom.Session.Event_Source` adapter. A
future external-loop attachment requires a concrete consumer and a portable
owner contract; raw native descriptors or handles are not added speculatively.

Event Loop initialization binds the host context to the creating process and
thread. Host lifecycle and iteration operations that manipulate that Event Loop
must therefore run on the creating thread. This is an execution-affinity rule,
not GUI logical-state ownership: ordinary Guiyom Widget mutation retains its
existing concurrency contract.

Host construction publishes a usable context only after Event Loop
initialization, default Runtime initialization, explicit Session initialization,
and Event Source registration all succeed. Rollback proceeds in reverse
dependency order. If cleanup cannot complete, ownership remains represented by
the caller-visible context. A later destroy operation may resume bounded
teardown only when the existing lifecycle/readiness conditions permit it;
retention is not permission to retry a quarantined Session. Construction never
frees storage whose Session, Runtime, or Event Loop ownership is still pending.

Host teardown removes the Session Event Source first, then finalizes the Session,
then the target-selected default Runtime owner, then the Event Loop. Opaque host
storage is freed only after all owned components are released. A failed teardown
retains the context and its exact remaining ownership. Resumable closing and
quarantine are distinct: fatal or uncertain quarantine does not grant teardown
retry, and a lifecycle observation is not a release or execution receipt.
Independent Port, callback and DSO obligations remain authoritative. Wrong-thread
source removal therefore returns `GUIYOM_STATUS_INVALID_STATE` without consuming
the context or its Session lease.

The public host API reports the fixed signed-32-bit `guiyom_status_t` vocabulary:
`GUIYOM_STATUS_OK`, `INVALID_ARGUMENT`, `INVALID_HANDLE`, `INVALID_STATE`,
`CONTRACT_VIOLATION`, `OUT_OF_MEMORY`, `EXTERNAL_FAILURE`, and `INTERNAL_ERROR`.
These values are Guiyom ABI values, not Clair numeric status codes. Known
Session lifecycle statuses are retained owner-locally before existing Ada
exception surfaces translate them, so the C boundary can preserve the original
failure class. No process-global or thread-local last-error object is introduced.

`guiyom_context_create()` requires a non-null output slot containing null. On
success it publishes one context. On failure the slot normally remains null; if
rollback retains ownership, the slot receives that cleanup owner and the caller
must continue `guiyom_context_destroy()` on the creating thread. Successful
destruction sets the caller's slot to null. `guiyom_context_iterate()` accepts
zero for an immediate opportunity or a positive bounded wait in milliseconds;
negative timeouts are rejected and `dispatched_out` is cleared before ordinary
handle/state validation.

### Window Facade Ownership

`guiyom_window_t` is a distinct owning facade around Guiyom's generational
`Window.Handle`; it is not a `guiyom_widget_t` alias. A live Window facade keeps
its host Context's Session-dependent lifetime open. `guiyom_context_destroy()`
therefore returns `GUIYOM_STATUS_INVALID_STATE` without starting teardown while
any Window facade remains live. The host also tracks admitted context operations,
so a teardown attempt cannot free host storage while an already-admitted
iteration or Window creation is still using it.

`guiyom_window_create()` requires a non-null output slot containing null, a live
Context, a non-null title, positive width/height, one published fixed-width
`guiyom_window_creation_role_t`, and a non-null `accepted_out`. The output boolean is
cleared before ordinary validation. `ORDINARY` maps to the existing default decorated
Ada creation policy; `NON_ACTIVATING_AUXILIARY` maps to the existing complete auxiliary
role. Unknown role values are `GUIYOM_STATUS_INVALID_ARGUMENT`.
`GUIYOM_STATUS_OK` with `accepted_out == false` means the active Display cannot
implement the requested role; no Window identity, DCTR creation command, native resource,
or owning C facade is admitted and the caller's Window slot remains null. Successful
admission sets `accepted_out` true and publishes one Window facade. If a
still-live Session has no Display instance after failed reconnection,
`guiyom_window_create()` instead returns `GUIYOM_STATUS_EXTERNAL_FAILURE`
with `accepted_out == false` and a null Window output. This does not mean
the role itself is unsupported and does not create a logical or native Window.
Width/height are the
initial logical client extent; the C creation contract has no absolute `x/y` and makes
no portable initial-placement request. No independent C decoration flags or native
role-hint booleans exist.

Successful creation owns one Window facade until `guiyom_window_destroy()` succeeds.
Successful destruction clears the caller's slot. A failed destroy leaves the facade
allocated in a closing state: ordinary Window calls are rejected and destruction may be
retried. The facade serializes its own calls against destruction, but using a raw facade
pointer after successful destruction remains invalid.

`guiyom_window_add_child()` accepts only a live unattached Widget. Its required
`ownership_transferred_out` is cleared before validation and becomes true once
structural parent ownership reaches the Window. The value remains authoritative
even when a later invalidation step fails: once true, the caller must not destroy
the child separately regardless of the returned status. This avoids ambiguous
ownership after a partial post-attach failure.

Window visibility uses the existing generational Window call lease. Window
listener registration stores the same typed C callback and borrowed `user_data`
contract as Widget listeners. The callback's `sender` is the borrowed underlying
Window Widget for that invocation only; it is not the owning `guiyom_window_t`
facade and must not be destroyed through `guiyom_widget_destroy()`.

`guiyom_context_query_usable_area()` exposes the Context-owned Session's existing
one-shot usable-area observation without creating a C Session, monitor, output,
cache, registry, or native-handle lifetime. Its required caller-owned result is
cleared to `GUIYOM_USABLE_AREA_UNSUPPORTED` plus a zero rectangle before ordinary
handle/state validation. `guiyom_status_t` reports C-boundary ownership/lifecycle
failure; on `GUIYOM_STATUS_OK`, the result's separate fixed-width semantic status
preserves `AVAILABLE`, `UNAVAILABLE`, `UNSUPPORTED`, and `FAILED` exactly. Rectangle
fields are meaningful only for `AVAILABLE` and remain zero for the other outcomes.
The call uses the existing Context operation admission so Context teardown cannot
free the owned Session while the observation is in progress.

`guiyom_window_request_client_size()` and `guiyom_window_request_position()` adapt
directly to the existing generational Window controls. Both require `accepted_out` and
clear it before ordinary handle validation. Client-size width/height are signed 64-bit
logical values at the C boundary and must be positive.
`GUIYOM_STATUS_OK` with `true` means the current Display admitted the generic request;
`GUIYOM_STATUS_OK` with `false` means that capability is unsupported and no corresponding
LCBS revision/target or DCTR work was committed. For client size, acceptance is one-shot
native request admission rather than a guarantee that an external window
manager/compositor applies the exact requested extent. Other C statuses report
facade/lifetime or construction failure.

Neither operation adds C-owned Window-control state, a queue, retry owner, or capability
registry. The existing Window call accounting serializes both operations against facade
destruction, while the Ada LCBS owner continues to validate and commit logical control
state, DCTR carries immutable bounded control values, and EBRA alone performs native
application.

Required callback pointers use existing failure sentinels at registration or
construction boundaries: `guiyom_widget_add_listener` returns listener ID 0 for
a null handler or invalid event tag, and `guiyom_list_view_adapter_create`
returns null when any required adapter callback is null. Callback return values
are then semantic contract values, not fallback hints. A negative List_View item
count or a null row Widget is a contract violation and fails fast; Guiyom does
not reinterpret either value as an empty list or skipped row.

---

## Adapter Ownership

### Adapter Creation

```c
guiyom_list_view_adapter_create(...)
```

Returns a newly allocated adapter with an initial reference count of 1.

All three adapter callbacks are required. If any callback pointer is null,
construction returns null and no adapter ownership is created.

The caller owns the initial reference. The callback function pointers and their
`user_data` are borrowed unchanged through the adapter lifetime; Guiyom does not
copy callback code or take ownership of the pointed-to application state.

### Retain

```c
guiyom_adapter_ref(adapter)
```

Increments the adapter reference count.

The returned handle represents the same adapter identity.

### Release

```c
guiyom_adapter_unref(adapter)
```

Decrements the adapter reference count.

When the reference count reaches zero, the adapter is destroyed immediately.

Using an adapter after the final unref is invalid.

### List_View Retention

```c
guiyom_widget_list_view_create(adapter, ...)
```

Retains the adapter internally.

Destroying the List_View releases that retained reference.

The caller must still release its own references independently.

---

## Radio Group Ownership

### Group Creation

```c
guiyom_radio_group_create()
```

Returns a managed group with one caller-owned reference.

### Shared References

```c
guiyom_radio_group_ref(group)
guiyom_radio_group_unref(group)
```

`guiyom_radio_group_ref` adds one shared reference and returns the same group
identity. `guiyom_radio_group_unref` releases one reference. Passing null is
allowed. Using a group handle after its final unref is invalid.

Creating or assigning a Radio_Button to a managed group retains one reference
on behalf of that button. Destroying or reassigning the button detaches its
membership and releases that reference. The caller may therefore release its
initial group reference immediately after creating all desired buttons; the
group remains alive until the last button-owned and caller-owned references are
released.

Group membership never owns Radio_Button storage. Guiyom removes a button from
its group before the button can be physically reclaimed, and selection uses
Widget live-retain barriers while operating on a membership snapshot. Group is an
invariant-owning, non-polymorphic Ada model rather than an extension interface. The C
surface assigns a group at Radio_Button creation and does not expose reassignment; Ada
callers that reassign a button must clear its checked state first. Selection and group
membership changes are serialized so checked state is never carried implicitly from one
exclusivity domain into another.

---

## Widget Ownership

### Widget Creation

Widget creation functions return newly allocated widgets.

Examples:

```c
guiyom_widget_button_create(...)
guiyom_widget_text_field_create(...)
```

The returned widget is owned by the caller until ownership is transferred.

### Parent Ownership

```c
bool ownership_transferred = false;
guiyom_status_t status = guiyom_widget_add_child(parent, child,
                                           &ownership_transferred);
```

`child` must be live and structurally unattached when the call begins. Structural
ownership mutation of one child must be serialized by the caller; racing two adoption
operations for the same child is outside the contract. The required
`ownership_transferred` output is cleared before validation and reports whether this
call moved the child out of caller ownership.

A successful adoption returns `GUIYOM_STATUS_OK` with
`ownership_transferred == true`. A later step such as layout invalidation may fail
after the structural attach has committed; in that case the status reports the failure
but `ownership_transferred` remains true. Once true, the caller must never destroy the
child separately. If Guiyom cannot safely re-observe ownership after such a failure, it
reports true conservatively rather than risk a double destroy.

`guiyom_widget_expander_set_content()` follows the same adoption rule for a non-null
child. Passing a null child clears and destroys the Expander-owned current content and
reports no new child transfer.

`guiyom_widget_layout_form_add_cell()` uses the same detached-child and required
transfer-output contract for one label/value cell. Row/role range rejection occurs
before adoption; an occupied slot is a contract violation and uses the ordinary
internal-error mapping. A failure after cell attachment still reports transfer.
The C call does not implicitly move an already-parented child.

Destroying a parent recursively destroys owned descendants. Widgets must not be
destroyed multiple times.

### Explicit Destroy

```c
guiyom_widget_destroy(widget)
```

Uses ownership-aware Widget destruction. Logical finalization and physical storage
reclamation follow `widget-lifecycle.md`; outstanding lifetime barriers may defer
storage reclamation.

Using the widget after destruction is invalid.

---

## Font Semantic Values

`guiyom_font_description_t` is a caller-owned value record corresponding to the
backend-neutral Ada `Guiyom.Fonts.Description` semantic. It owns no Guiyom
resource and has no constructor, destructor, retain, or release operation.

`weight` uses the common OpenType `usWeightClass` anchors 100 through 900, and
`stretch` uses OpenType `usWidthClass` values 1 through 9. `style` is an explicit
fixed 32-bit Guiyom tag. These C values are semantic identities, not Ada enum
ordinals, backend-native values, or serialization tags.

`family` points to NUL-terminated storage owned by the caller. The record does
not copy, retain, reallocate, or free that storage. A caller that stores a font
description must keep its family storage valid for as long as the stored record
may be observed. A valid description requires a non-null, non-empty family, a
positive `size`, and only the published Weight, Style, and Stretch constants.
`size` has the same logical font-size semantic used by `Guiyom.Fonts.Description`;
`GUIYOM_DEFAULT_FONT_SIZE` mirrors the Ada default.

The first C Font slice intentionally exports no Font object handle, allocation
API, setters, cache, manager, or variable-font axis. A later C operation that
accepts this record must validate foreign values before converting them to Ada
and must document whether it copies the family during that call.

---

## String Ownership

### Returned Strings

Functions returning allocated C strings allocate memory owned by the Guiyom
C API.

Example:

```c
char *text = guiyom_widget_text_field_get_text(...);
/* use text */
guiyom_string_free(text);
```

Every non-null string returned by a Guiyom C string getter must be released
with `guiyom_string_free`. Passing null to `guiyom_string_free` is allowed.
Callers must not use the language runtime's `free()` directly: keeping
allocation and release inside the SDK avoids cross-runtime heap mismatches, in
particular when a dynamic library and its host do not share the same C runtime
instance.

---

## Callback Contracts

### Listener Registration Lifetime

`guiyom_widget_add_listener` stores the exact C function pointer and exact
`user_data` value supplied by the caller. Guiyom does not transmute the function
pointer through an object/data address and does not free `user_data`.

Returning `true` consumes the event and stops later listeners for that dispatch;
returning `false` permits later listeners to run. `guiyom_event_type_t` is a fixed
signed 32-bit ABI value; every published event constant has an explicit numeric
identity. A null handler or an unknown event value is rejected with listener ID 0
before registration.

Removing a listener closes new listener admission, but it is not a callback-join
operation. A dispatch that already admitted that listener may still be in flight.
The caller must therefore keep callback code and `user_data` valid until it has
externally synchronized with any potentially concurrent dispatch, or until the
owning Widget lifetime has ended with no callback execution in flight.

### List_View Adapter Callback Lifetime

The adapter stores the exact `get_count`, `create_widget`, `bind_widget`, and
`user_data` values supplied at construction. The caller must keep all four valid
until the final adapter reference is released. A List_View retains its own
adapter reference, so releasing the caller's initial reference does not end this
callback lifetime while a List_View still owns the adapter.

The callback value domains are:

- `get_count` returns a non-negative item count; a negative value is a contract
  violation and fails fast rather than becoming an empty list;
- `create_widget` returns a non-null, logically live, unattached Guiyom Widget.
  Ownership transfers to the List_View only when that Widget is adopted. A null
  result is a contract violation; and
- `bind_widget` receives a borrowed Widget and a one-based index valid for the
  current adapter count. It does not receive or transfer Widget ownership.

### User Data

`user_data` is opaque external memory. Guiyom preserves the pointer value exactly
and never reads, copies, reallocates, or frees the pointed-to application state.
The caller owns its lifetime and synchronization.

### Callback Unwinding

Public callbacks are C ABI function-pointer calls and must return normally. A C++
exception, Ada exception, SEH exception, `longjmp`, or other foreign-language
unwind must not escape through the callback boundary. Guiyom does not claim that
such foreign unwinding can be caught portably. Callback contract violations
reported by ordinary return values are classified after the callback returns, at
the narrow Ada/C adapter boundary, rather than by allowing incidental subtype
conversion failures to define the API.

---

## Threading

### Adapter Reference Counting

C API adapter reference counting is internally synchronized.

Concurrent retain/release operations from multiple threads are internally synchronized.

### User Callback Synchronization

Guiyom does not automatically serialize user callback access to external
application state.

Applications remain responsible for protecting their own shared state.

---

## Undefined Behavior

The following operations are invalid:

- using destroyed widgets
- using adapters after final unref
- double destroy
- double final unref
- passing forged handles
- passing handles across incompatible ABI boundaries
- mutating freed user_data memory
- reclaiming callback code or user_data while an admitted callback can still run
- unwinding a foreign-language exception across a public callback function pointer

Behavior after contract violation is undefined.
