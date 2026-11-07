# Boundary Target Lifetime Closure

Status: normative storage-lifetime contract for cached Widget boundary targets.

## Scope

This contract closes the gap between observing a cached Widget boundary target
and acquiring that target's recursive mutex.  It specializes Widget storage
lifetime and LCBS boundary acquisition; it does not redefine Theme, rendering,
Display, or external API contracts.

## Race being closed

A cached raw target address alone permits this race:

```text
T1: read cached target
T2: replace the cached publication during detach or reparent
T2: destroy and reclaim the old target storage
T1: enter the old target mutex through a stale address
```

A later liveness retain cannot close the interval because establishing that
retain already requires safe access to the target.

## Required design

Each Widget boundary target owns embedded generational publication and pin
control.  A cached publication owns one target-local publication reference.  A
Boundary Lease converts that already-owned publication into an independent pin
while the source publication mutex still protects the cached target and
generation.

This design is target-local.  It introduces no Session-wide boundary table,
global epoch, hazard-pointer registry, or separately allocated lifetime-control
object.  Those mechanisms are not part of the current contract.

The publication rule is:

1. Publishing `(target, generation)` first acquires a publication reference on
   that exact target generation.
2. The source stores and replaces the pair only under its publication mutex.
3. Acquisition holds that mutex while validating the generation and acquiring a
   target lease pin.
4. Reparent cannot remove the publication reference until it owns the same
   source publication mutex.
5. Reclamation cannot commit while a publication reference or lease pin remains.

Therefore target storage remains valid from cached publication observation
through successful pin acquisition.

## Source object precondition

This contract protects the delegated target.  It does not make an already-stale
source Widget pointer valid.  The caller already owns a valid source reference
through tree ownership, a Session snapshot barrier, or another explicit lifetime
contract before boundary acquisition begins.

Boundary acquisition uses `Boundary_Lease`.  An address-only lock/unlock pair
that cannot carry a target-generation pin is not a valid acquisition contract.

## State and ownership

Each target owns:

```text
state: Uninitialized | Live | Retiring | Retired
generation: nonzero, stable while this target Control storage is allocated
publication_refs: cached target publications
lease_pins: acquiring or active Boundary Leases
reclaim_holds: owner-to-GC or final-reclaimer authority
```

A Boundary Lease owns:

```text
target
target_generation
state: Inactive | Acquiring | Active | Releasing
```

`Acquiring` owns target lifetime but is not yet logical mutation authority.
Logical authority begins only after the exact target mutex has been acquired and
the source Widget publication has been revalidated against the token target and
generation and that pinned generation is still `Live`.

`Retiring` rejects new publications, pins, and ordinary reclaim holds.  Existing
references and pins may only drain.  `Retired` is entered under the target
publication mutex only when publication references and lease pins are zero and
one completing reclaim hold owns final authority.

## Acquire order

```text
validate Inactive lease
begin Acquiring
lock source publication mutex
snapshot cached target and generation
validate generation and acquire target lease pin
unlock source publication mutex
acquire exact target recursive mutex
lock source publication mutex again
revalidate cached target and generation against the pinned token
verify the pinned target generation is still Live
unlock source publication mutex
commit Active
```

A reparent after pin acquisition may make that staged acquisition stale.  Such
an acquisition releases the exact old mutex and pin and retries from the current
publication instead of becoming `Active`.  A lease that already committed
`Active` keeps its exact target and generation pinned until release.

## Acquire rollback

- Publication or generation failure publishes no pin and returns the lease to
  `Inactive`.
- Target-lock failure releases the exact pin and returns to `Inactive`.
- A post-lock publication mismatch or target retirement releases the exact
  target lock and pin, returns to `Inactive`, and lets the normal acquire path
  retry from the current publication.
- Commit failure after target-lock acquisition releases the exact target lock,
  releases the exact pin, clears target and generation, and returns to
  `Inactive`.

Rollback preserves the first causative failure and releases only ownership that
was acquired successfully.

## Release order

```text
validate Active lease and matching pin
begin Releasing
release exact target recursive mutex
release exact target-generation pin and observe whether reclaim became ready
clear lease target and generation
commit and validate Inactive
complete that now-ready reclaim, if any
```

The pin is released after the target mutex. It protects storage during the
unlock-to-unpin interval. Release never recomputes the current cached target.
Pin consumption settles the lease to `Inactive` before final reclamation may
fail. Acquire abort follows the same order; a late reclaim failure is not a
second acquire-abort attempt. The consumed lease is empty and reusable even
when physical reclamation reports failure. This does not authorize retry of
ambiguous physical reclamation, whose ownership follows Widget lifecycle.

## Reparent safety

Publication replacement acquires the new target publication reference before
publishing the new pair.  It swaps the pair under the source publication mutex
and releases the old publication reference afterward.  An acquisition that has
already converted the old publication into a lease pin keeps the old storage
alive, but the pin alone does not grant logical mutation authority.

Structural boundary propagation holds both the old and new logical authorities
until every affected cached publication has moved.  A non-boundary subtree that
is detached uses the detached subtree root as its new boundary; it does not open
one independent self-boundary per descendant.  Because `update_lock_target` may
publish the subtree sequentially, holding both authorities is what keeps every
intermediate publication state non-mutable from outside the transition.

After the exact target mutex is acquired, the acquisition revalidates the source
publication and confirms that the pinned target is still `Live`.  A staged old
acquisition can therefore survive reparent or retirement as a lifetime pin, but
it cannot commit stale logical authority after the handoff or after retirement.

## Destroy and reclaim safety

Logical destruction remains separate from physical reclamation.

Session GC ownership propagates through an ordinary subtree only up to its
explicit child boundaries. Each explicit boundary and its ordinary descendants
retain their established GC owner, just as when that explicit boundary is
attached directly. Detachment preserves the existing owner. Root construction
sets its owner before initializing the boundary. This rule does not establish
support for arbitrary cross-Session Window lifetime migration.

- A Session GC entry owns one reclaim hold while carrying a target between
  maintenance passes.
- A standalone destroy owns a reclaim hold until it commits reclamation or
  transfers final completion to the last publication or pin releaser.
- Retirement begins only after ordinary active references reach zero.
- After retirement, no new ordinary reclaim hold is admitted.
- A lease pin acquired before retirement may keep target storage alive, but it
  cannot commit new logical mutation authority after the target enters
  `Retiring`.
- Physical reclamation commits under the target publication mutex only after all
  publication references and lease pins drain.
- Deferred GC transfers the same reclaim authority; it does not expose an
  unprotected raw pointer between passes.
- Session finalization rejects an undrained Widget GC queue rather than freeing
  storage beneath outstanding reclaim authority.

## Capability closure before physical reuse

Generation is not a process-wide allocation identity.  Physical address reuse is
safe because every admitted operation that may later dereference a boundary target
owns target-local lifetime authority until that operation has discharged its last
use:

- every cached `(target, generation)` pair owns one publication reference;
- every acquiring, active, or releasing lease that can still use its target owns
  one lease pin; and
- Session GC and standalone final reclamation own one reclaim hold while carrying
  raw target storage between reclamation steps.

The final release paths remove the externally usable target capability before
physical storage can disappear.  Publication replacement clears or replaces the
source pair before releasing the old publication reference.  Final lease unpin
clears the lease target and generation before completing a reclaim that became
ready because of that unpin.  A Session GC queue entry is admitted only after a
reclaim hold is acquired; retry transfers the same hold, and completed processing
consumes it.

`Retired`/physical reclaim therefore requires a quiescent capability population:
no publication reference, no lease pin, and no reclaim hold remains, and no valid
publication or lease token remains admitted for future target use.  A raw address
bit-pattern that has already discharged its authority, or an arbitrary stale raw
pointer outside the source-object precondition, is not a valid target capability.

This closure permits a later allocation to reuse both the same physical address
and the same nonzero generation value.  No valid capability from the prior
incarnation survives far enough to authenticate against the new one.  The design
therefore requires no process-global generation allocator, Session-wide provenance
table, hazard-pointer registry, or allocation-history registry.

## ABA and address reuse

Within one allocated target Control lifetime, cached publications, leases,
releases, and reclaim operations validate both address and the stable nonzero
generation.  Address equality alone is insufficient for a current-lifetime
publication or lease, so a corrupted or mismatched generation cannot acquire a
pin.

Across physically disjoint incarnations, safety does not depend on generation
non-reuse.  Address reuse is admitted only after the prior incarnation reaches the
capability-closed reclaim state described above.  The later incarnation may use
the same generation because no valid prior publication, lease, or reclaim
authority remains.  This rule does not make arbitrary stale source pointers valid;
source storage still requires its independent lifetime contract.

## Lock ordering

The initial acquisition order is:

```text
source publication mutex
  -> target lifetime mutex
  -> release both
  -> target recursive mutex
  -> source publication mutex for post-lock revalidation
  -> release source publication mutex
```

No path holds the source publication mutex while waiting for a target recursive
mutex.  The post-lock revalidation therefore does not introduce a lock-order
cycle with the initial observation-to-pin step.

Structural reparent/detach may hold the old and new recursive boundary
authorities together while it replaces subtree publications.  It does not hold
a target lifetime mutex while entering another target lock.  No global lock,
Session-wide boundary table, epoch registry, or O(N) subtree lock-set is
introduced.

## Related contracts

- `../widget-lifecycle.md` owns Widget logical destruction and storage reclaim.
- `transition-protocol.md` owns the common guarded transition pattern.
- `../architecture/failure-model.md` owns failure classification and rollback rules.
