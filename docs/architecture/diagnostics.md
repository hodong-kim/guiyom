# Diagnostics Architecture

## Purpose

`Guiyom.Diagnostics` defines the ownership, snapshot, concurrency, and
test-control boundaries for diagnostics associated with one
`Guiyom.Session.Context`.

The package is not a process-wide telemetry registry and does not centralize
state whose actual lifetime belongs to Runtime, a Provider object, a display
instance, a renderer, or another subsystem.

## Ownership

Each `Guiyom.Session.Context` owns exactly one
`Guiyom.Diagnostics.Context`.

The Diagnostics Context has the same storage lifetime as its owning Session. It
remains available while Session initialization rolls back and after Session
finalization so that the final bounded diagnostic snapshot can still be
observed. A new Session initialization attempt starts a new diagnostics epoch
and resets only per-session state defined by this contract.

The Diagnostics Context does not own:

- a Runtime or Runtime generation;
- Provider objects or acquired Provider references;
- Display or Renderer instances;
- native handles, tasks, queues, mutexes, or event-loop registrations;
- Window or Widget objects;
- process-wide logging or crash-reporting services.

Provider-wide diagnostics remain owned by the exact Provider object. Runtime
state remains owned by `Guiyom.Runtime.Context`. Display- and Renderer-live
state remains owned by those instances. Session diagnostics may retain only
bounded value snapshots captured before those objects are released.

## Product Snapshot

`Guiyom.Diagnostics.Snapshot` is a fixed-size, allocation-free value. It may be
copied after capture and must not contain access values, native handles,
unbounded strings, containers, or borrowed references.

The initial product snapshot shall cover existing durable Session diagnostics:

- Display backend crash count captured during teardown;
- Display callback failure count captured during teardown;
- Display notification failure count captured during teardown;
- terminal Display failure summary;
- Display teardown diagnostic summary and its generation;
- sticky maintenance notification failure and status;
- diagnostics epoch and saturation state.

A snapshot is a bounded observation, not an event history. Reconnect and
teardown may replace the previous Display teardown summary with a newer
generation. Guiyom does not retain an unbounded list of failures.

## Counter Policy

Product diagnostic counters use a fixed-width unsigned representation.

A product counter must never wrap silently. Increment at the maximum value
leaves the counter saturated and sets a sticky saturation indicator in the
product snapshot. Saturation does not corrupt lifecycle state and does not
raise from a cleanup or failure-reporting path.

Protocol counters whose underflow or overflow proves an internal ownership
violation remain fail-fast invariants in their owning subsystem. They are not
converted into saturating telemetry merely because Diagnostics exists.

## Concurrency

Product diagnostics are cold-path state. Their mutation and snapshot capture
are serialized by a Diagnostics-owned synchronization boundary rather than by
Runtime lifecycle synchronization or a rendering or display hot-path lock.

Callers must not invoke a potentially blocking Diagnostics test gate while
holding a Session, Window, Display, Renderer, Provider, or command-channel
mutex. Diagnostics must not call back into those owners while holding its own
synchronization boundary.

Snapshot capture returns one coherent value from one Diagnostics Context.
Cross-owner global consistency is outside this package contract.

## Product And Test Surfaces

The product and test surfaces are separate.

`Guiyom.Diagnostics` provides the Session-owned Context, bounded product
snapshot, and production recording operations.

A test-only `Guiyom.Diagnostics.Tester` child package may expose deterministic
fault injection, race barriers, and test counters. Production code must not
depend on that child package. `Guiyom.Session.Tester` may delegate to it while
Session-specific white-box operations remain in `Guiyom.Session.Tester`.

Product snapshots must not expose whether a test hook is armed, paused, or
consumed. Test controls must not be interpreted as product health data.

## Lifecycle

The Diagnostics Context follows this Session relationship:

```text
Session storage exists
    |
    | begin initialization attempt
    v
start new diagnostics epoch
    |
    | initialization succeeds or rolls back
    v
record bounded session diagnostics
    |
    | prepare Display release
    v
capture terminal Display summaries
    |
    | release Session-owned resources
    v
retain final snapshot until the next initialization attempt
```

A rejected `finalize` call on an already Closed Session does not clear the
retained snapshot. A failed initialization may publish diagnostics for its own
epoch without inheriting test controls or product counters from the previous
epoch.

## API Surface

The production API contains:

- a limited private `Guiyom.Diagnostics.Context`;
- a fixed-size `Guiyom.Diagnostics.Snapshot`;
- an operation that starts a new Session diagnostics epoch;
- bounded recording operations for the product fields listed above;
- a coherent snapshot capture operation;
- `Guiyom.Session.get_diagnostics_snapshot`, which returns the product snapshot;
- the production-internal `Guiyom.Diagnostics.Session_Control` child;
- the test-only `Guiyom.Diagnostics.Tester` child.

The implemented names and field types may evolve through normal compatibility
review, but the ownership and separation rules in this document are normative.

## Non-Goals

`Guiyom.Diagnostics` does not provide:

- a global telemetry service;
- persistent logging or log transport;
- crash dump collection;
- dynamic Provider discovery;
- remote metrics export;
- an unbounded event timeline;
- a replacement for `Clair.Log`;
- public C API diagnostics.

Those capabilities require separate ownership, ABI, privacy, and failure-policy
decisions.
