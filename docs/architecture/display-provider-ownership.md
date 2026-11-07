# Display Provider Ownership

This document defines ownership and lifetime rules for Display Provider objects.
It specializes `runtime-model.md` and the backend-neutral
`Guiyom.Display_Provider` and `Guiyom.Display_Factory` contracts.

## Roles

The ownership model separates five roles:

1. The host owns a concrete Provider Owner.
2. The Provider Owner owns the storage of exactly zero or one Provider object.
3. A Runtime owns one acquired usage reference to a borrowed Provider object.
4. A Session owns one Display instance created by that Provider's Factory.
5. Renderer and backend execution paths own only bounded Resource Leases.

Provider object ownership is not transferred to Runtime or Session.
Provider usage references, Session Leases, Display instances, and Resource
Leases are distinct lifetime mechanisms and shall not substitute for one
another.

## Provider Owner Contract

A concrete backend exposes a limited, non-copyable Provider Owner with
operations equivalent to:

```text
create_provider(owner)
get_provider(owner) -> borrowed provider access
destroy_provider(owner)
```

The host serializes these Owner operations.  The borrowed access returned by
`get_provider` is valid only while the Owner still contains the Provider
object.  It shall not race `destroy_provider` and shall not be freed by the
borrower.

`create_provider` succeeds only for an empty Owner.  `destroy_provider`
succeeds only when all of the following are true:

- no Runtime-acquired Provider usage reference remains
- no Display instance created by the Provider remains
- no Provider lifecycle transition is in progress
- no Provider lifecycle fault has quarantined the object
- no callback or task can still enter the Provider object

A duplicate create or destroy is a contract violation or invalid lifecycle
transition rather than a successful no-op.

A backend may still depend on process-global native facilities.  Distinct Cocoa
Provider Owners do not imply distinct AppKit or `NSApplication` process state.
Those facilities are external operating-system or vendor state; they do not
authorize mutable package-level or process-global Display state in Guiyom.  The
font-cache exception in `architecture-principles.md` does not apply to Display
Provider ownership or lifecycle state.

The explicit Owner contract governs Guiyom Provider object storage and does not
attempt to duplicate process-global operating-system state.  Any Guiyom-side
coordination shared by multiple Provider objects requires an explicit owner
passed through the ownership chain, not a hidden singleton.

## Runtime Contract

`Guiyom.Runtime.initialize` receives borrowed Display Provider and Rendering
Profile object accesses. Before acquisition it captures and validates the exact
Graphics, Font, and Text Layout Provider objects selected by that Profile. The
Runtime then owns one Display usage reference plus one limited Profile lease that
owns the acquired component-Provider references. The Rendering Profile object
access itself remains borrowed; stable Provider identity does not replace exact
object binding. Initialization rollback releases only successfully acquired
references in reverse order.

Runtime finalization releases its exact acquired references but does not destroy
Provider object storage. Failed release retains the corresponding ownership and
terminally quarantines the Runtime rather than publishing completed finalization
or silently retrying an already partially completed release sequence. The host
may share one Provider object deliberately between multiple Runtime contexts. The
last successful Runtime release finalizes Provider-scoped resources, while the
Owner remains responsible for object storage destruction.

Distinct Provider Owners may create distinct Provider objects that publish the
same stable Provider identity.  Stable identity describes compatibility and
implementation family; it does not imply process-wide object identity.

## Display Instance Contract

Each successful Factory `create_instance` increments the creating Provider's
live-instance count.  Each successful storage release decrements exactly that
count.  The final Provider usage reference cannot be released while the count
is nonzero.

A Display instance is bound to the exact Provider object that created it.  A
different Provider object shall reject preparation or storage release for that
instance even when both objects implement the same backend and publish the same
stable identity.  This prevents cross-owner counter corruption, wrong-factory
deallocation, and premature Provider destruction.

Failed allocation does not publish a live instance.  If storage release fails
after release begins, the Provider is faulted and retained rather than
pretending that ownership was consumed.

Factory `prepare_instance_release` is the sole Display release-preparation
authority. Session does not call `shutdown` speculatively before that operation.
The concrete Factory validates its exact live Provider/instance ownership before
any shutdown attempt, and captures final live diagnostics before storage release.
`Release_Retryable` is an explicit known-retained outcome permitting another
preparation opportunity; an exception is not such a receipt. `Release_Outcome_Unknown`
blocks storage consumption and dependent Provider/Runtime release and is contained
by the existing Session quarantine path. Original shutdown-exception logging is
bounded and best effort: formatter/logger failure cannot skip native diagnostic
capture, change the Unknown outcome, or authorize another cleanup attempt.

Successful preparation establishes one exact-instance receipt in the existing
Session release owner: a nonowning instance identity, the captured final
diagnostic snapshot, and whether that snapshot has been published. A known-retained
storage result retries storage release, not shutdown or diagnostic capture.
Initialization cleanup may first request no diagnostic publication and rollback
later request it; the saved snapshot is then published once. The receipt is
cleared with consumed/unknown storage and cannot authorize a different instance.

Factory `get_terminal_failure_policy` is an immutable, side-effect-free owner
fact for the acquired Provider lifetime. `Reconnect` retains ordinary owned
recovery; `Retire_Only` forbids recreation after terminal native loss. This is
orthogonal to Prepared/Retryable/Unknown cleanup outcomes and does not forbid
healthy snapshot publication. Runtime's exact Provider reference keeps the
Factory policy available after Display storage has been consumed.

The shared shutdown-preparation helper attempts shutdown once. An exception
reports an unknown release outcome to the existing owner; it does not authorize
an immediate retry of partially completed native destruction. Deferred Resource
Pool reclamation clears each completed owning slot before another fallible
release. Remaining entries retain their ownership when a later release fails.

## Borrowed native binding lifetime

A private borrowed Wayland Provider retains its immutable Retire_Only policy and
one-shot Context binding. Exact fixed-content Resource preparation does not
advertise Provider-wide auxiliary, mutable sizing or activation capability.
The host retains the connection, selected event queue, seat/compositor/wl_shm
factories and callback storage through retained child ownership and actual outer
returns. Observed SHM format support and trusted live proxy provenance are host
obligations, not ownership transfers. Guiyom creates no second dispatch/flush
owner and never destroys those borrowed globals.

Target return is not binding removal or Provider release. Native children,
callback settlement, exact source removal and the existing Factory receipt must
still complete before Display storage and acquired Provider references can be
released. Connection loss without terminal lifetime authority is known retained,
not permission to consume proxies or break buffer holds. See the
[fixed-content contract](runtime-model.md#private-fixed-content-target-integration)
for the Resource-specific admission and retirement ordering.

## Teardown Order

The required normal order is:

```text
stop Session submissions
stop and join managed renderer and backend execution flows
destroy Session Display instances
release Session Leases
shutdown and finalize Runtime contexts
release the last Provider usage reference
destroy the Provider through its Owner
```

Native cleanup completion and an execution-stop acknowledgment do not by
themselves establish task termination. Task and Display instance storage remain
owned until backend execution has actually terminated; deallocation is not a
substitute for joining that execution.

Session finalization does not imply Runtime finalization, and Runtime
finalization does not imply Provider object destruction.  Any future backend
loading or unloading mechanism is outside this ownership contract.

## Concurrency and Performance

Provider lifecycle synchronization covers only acquire, release, instance
creation accounting, instance storage release accounting, diagnostics reset,
and destruction.  It is not part of rendering, event dispatch, display command
consumption, or Resource Lease hot paths.

Lifecycle transitions are serialized.  Provider destruction first establishes
an irreversible destroying state before object storage is released, preventing
a check-then-free race within the valid ownership contract.

## Required Validation

Validation shall cover independent Owners, one Provider shared by multiple
Runtime contexts, active-reference destruction rejection, live-instance final
release rejection, foreign-Provider instance destruction rejection, duplicate
destruction rejection, initialization rollback, and complete teardown followed
by successful Owner destruction.
