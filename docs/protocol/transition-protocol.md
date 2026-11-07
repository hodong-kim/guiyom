# Guarded Transition Protocol

Status: normative common contract for owner-local transitions, guards, and
cross-boundary publication.

## 1. Scope

This document defines the minimum rules for changing or observing state that
participates in a Guiyom invariant.

It does not define one global Guiyom state machine, central transition manager,
universal lock, or complete formal proof.  Each subsystem owns its authoritative
state and its concrete lifecycle.  This document defines only the common shape
that those owner-local operations follow.

A dedicated `Guiyom.Protocol` child package is justified only when current code
needs a shared state type, validation rule, or transition operation.  A future
extraction plan alone does not justify a package or indirection layer.

## 2. Operation classes

An invariant-bearing operation is one of three classes.

### 2.1 Transition

A transition may change authoritative state.  It has explicit preconditions,
one owning domain, one synchronization boundary, a success state, and a failure
state.

### 2.2 Guard

A guard validates state or returns a bounded observation without changing the
authoritative state it guards.  Incidental diagnostic recording does not turn a
guard failure into success.

### 2.3 Snapshot or publication

A snapshot copies a coherent bounded observation.  A publication transfers or
shares a complete immutable value or an ownership-controlled object across a
boundary.  Neither operation exposes a borrowed mutable graph.

## 3. Domain ownership

Authoritative state remains with its narrowest valid owner, such as Widget,
Window, Session, Display, Renderer, Runtime, Provider, or an owned resource
control block.

A protocol operation shall not:

- move authoritative state into a process-global registry;
- introduce a hidden current Runtime, Session, Window, Display, or Provider;
- use a central lock merely to make unrelated domains appear atomic;
- duplicate another subsystem's lifecycle or resource ownership; or
- make `Guiyom.Protocol` the owner of state that belongs to a domain package.

An operation that touches multiple owners identifies the commit authority and
the order in which ownership, synchronization, and failure are handled.  It does
not claim cross-owner atomicity that the implementation cannot provide.

## 4. Transition contract

A successful transition follows this logical order:

```text
validate admission, identity, generation, and lifecycle
acquire the required lifetime and concurrency protection
prepare candidate state privately
validate candidate invariants and resource bounds
commit one coherent authoritative result
publish dependent work only after the commit permits it
release temporary protection exactly once
```

The implementation may combine steps when equivalence is proven, but it shall
preserve the following rules:

- invalid preconditions do not mutate authoritative state;
- partially prepared state is not published as success;
- a multi-field invariant is committed and observed coherently;
- the success result is visible only after required ownership is established;
- equal-value operations are no-ops only when the owning contract says so; and
- internal contract violations are not converted into ordinary stale-work
  rejection, fallback, or successful cleanup.

A transition split into begin, commit, and abort phases documents which phase
owns each temporary resource.  Abort restores the preceding stable state or
moves the narrowest affected owner to an explicit retained or quarantined state.

## 5. Guard and observation contract

A guard:

- runs under the synchronization and lifetime protection required by its owner;
- validates the exact identity, generation, revision, or provenance needed by
  the observation;
- does not mutate the guarded authoritative state;
- returns a fixed-size or otherwise explicitly bounded value; and
- fails when its precondition is false rather than fabricating a valid result.

An observation shall not expose raw storage addresses, mutable internal access
values, owner-local mutexes, unbounded containers, or resources whose lifetime
is not transferred or pinned by the returned value.

Native handles may appear only when a specialized contract defines them as
bounded observation values and states their validity and ownership rules.

## 6. Snapshot and cross-boundary publication

A snapshot or publication is built privately and becomes visible only when
complete.  It records sufficient provenance to reject use against the wrong
owner or lifetime when replacement can race consumption.

Cross-boundary data is one of:

- an immutable bounded value;
- an ownership-transferred object;
- a non-copyable lease or token with exactly-once release; or
- a committed snapshot whose referenced resources remain pinned for its use.

The receiving boundary validates lifecycle and provenance before use.  A stale
result may be rejected only when staleness is an expected outcome of the owning
protocol.  A wrong-owner release, impossible generation, or ambiguous ownership
remains an internal contract violation.

## 7. Concurrency and lifetime

Each transition or guard names the boundary that protects its authoritative
state.  Acquiring one boundary does not grant access to unrelated mutable state.

A lease records the exact target and provenance acquired.  Release uses that
recorded target and shall not recompute a replacement target.  Storage remains
valid from observation through acquisition and until the matching release.

The detailed cached Widget boundary-target publication, pin, retirement, and
reclamation rules are owned by `boundary-target-lifetime.md`.

Owner-local lock ordering belongs to the subsystem contract.  This common
protocol does not invent one repository-wide lock order.  A callback, external
call, potentially blocking operation, or physical deallocation is not performed
while holding an owner lock unless the specialized contract proves that it is
required and safe.

## 8. Failure and rollback

Failure follows `../architecture/failure-model.md`.

- The first causative failure remains primary.
- Construction rollback releases only successfully acquired ownership, normally
  in reverse acquisition order.
- Ownership is detached exactly once before physical reclamation.
- Cleanup failure is recorded separately and does not overwrite the primary
  failure.
- Ambiguous ownership is retained or quarantined rather than freed.
- Retry and fallback require an explicit owner, bound, cancellation rule, and
  diagnostic result.

A failed transition does not publish a new generation, capability, object, or
completed state unless the specialized contract explicitly defines a different
safe partial result.

## 9. Boundedness and coalescing

Protocol state, pending work, retries, diagnostics, snapshots, and per-opportunity
work are bounded by their owning subsystem.

Coalescing may replace derived, rebuildable, not-yet-consumed work with a newer
complete value.  It shall not discard lifecycle transitions, ownership transfer,
release obligations, protocol acknowledgements, terminal state, or work already
owned by a consumer.

One overloaded owner shall not monopolize unrelated Session, Display, Renderer,
or Widget progress.

## 10. Validation

A transition, guard, or snapshot contract is validated at the level appropriate
to its risk.  Applicable tests cover:

- accepted and rejected preconditions;
- coherent commit and observation;
- every injectable failure point and rollback edge;
- duplicate, wrong-owner, stale-generation, and post-retirement use;
- exactly-once release on normal and exceptional paths;
- saturation and bounded progress;
- replacement or destruction races; and
- complete teardown without abandoned authority or storage pins.

Assertions and tests prove the implemented contract they cover.  This document
does not claim a global Guiyom safety theorem.  A formal proof claim requires an
actual model or complete per-transition proof, a maintained mapping to current
implementation operations, and conformance validation in the same change.

## 11. Owning contracts

The following documents own specialized rules instead of being reproduced here:

- `../widget-lifecycle.md` for Widget and Window lifecycle and reclamation;
- `boundary-target-lifetime.md` for cached LCBS target lifetime;
- `../architecture/runtime-model.md` for Runtime, Session, Provider, and
  execution-boundary transitions;
- `../architecture/theme-model.md` for Theme mutation and observation;
- `../architecture/render-resource-ownership.md` for renderer-visible resources;
- `../architecture/failure-model.md` for failure classification and cleanup; and
- `../architecture/diagnostics.md` for bounded diagnostic state.

A subsystem document may strengthen this common contract.  It shall not copy a
parallel general protocol or weaken ownership, lifetime, failure, or boundedness
rules silently.
