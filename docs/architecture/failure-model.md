# Failure Model

Status: normative repository-wide failure-classification contract.

## 1. Scope

Guiyom distinguishes internal contract violations from external failures.  This
document owns their common classification, result preservation, cleanup, retry,
fallback, and quarantine rules.

Subsystem documents own concrete recovery state machines, task names, lock order,
and teardown sequences.  They reference this model instead of copying their
procedures into a repository-wide contract.

## 2. Failure classification

### 2.1 Internal contract violations

An internal contract violation means that Guiyom code or its caller has broken a
documented invariant, precondition, ownership rule, lifetime rule, or impossible
state assumption.

Examples include an unexpected null value, duplicate or wrong-owner release,
stale-generation use, use after reclamation, an impossible lifecycle transition,
or ambiguous internal ownership.

An internal contract violation shall not be silently converted into success, a
successful no-op, unsupported capability, ordinary stale-work rejection,
external failure, retry, fallback, or a fabricated valid default.

A null value, duplicate release, or idempotent cleanup is valid only when the
operation explicitly documents that input and its result.

### 2.2 External failures

An external failure originates outside the trusted internal contract or from a
resource limit that the contract explicitly permits to fail.

Examples include operating-system or display-server failure, external protocol
failure, device or Surface loss, allocation or configured-budget exhaustion,
unavailable external capability, and a vendor operation failure reported through
a valid boundary.

An external failure does not authorize ambiguous internal state.  Its owner
preserves valid ownership, invalidates only affected state, and selects an
explicit recovery, teardown, fallback, or controlled-failure path.

Capability/observation APIs may expose expected external outcomes as typed values when
the distinction is part of their contract. For example, a current usable-area
observation distinguishes unavailable evidence, unsupported backend capability, and
native query failure. Such result values do not weaken lifecycle or ownership
invariants. Likewise, an unsupported creation-time Window policy is rejected before
logical/publication admission; if the same unsupported state reaches EBRA after admission,
that is an internal contract violation rather than a second unsupported outcome.

## 3. Result publication and cleanup

An operation publishes success only after all state required by that success is
committed.  Partial construction or a failed transition does not publish a usable
object, capability, generation, or completed state.

When more than one failure occurs:

- the first causative failure remains the primary result;
- cleanup continues where ownership is known;
- cleanup failures are retained separately in bounded diagnostics;
- a cleanup failure does not overwrite the primary failure; and
- successful cleanup does not convert the original operation to success.

Construction failure releases only successfully acquired components in reverse
ownership order unless a stronger subsystem contract defines another safe order.
Release and teardown detach ownership exactly once before physical reclamation.
A failed release does not pretend ownership was consumed, and
ownership-ambiguous storage is retained or quarantined rather than freed.

Cleanup does not use borrowed references, callbacks, code, or resources after
their supplying lifetime has ended.  An unexpected null resource is not a
successful release unless null is a documented already-empty state.

## 4. Retry, fallback, and quarantine

Retry, recovery, and fallback are explicit state transitions, not generic error
suppression.  Each mechanism defines its owner, failure domain, target state,
resource and work bounds, cancellation conditions, interaction with newer state,
and final diagnostic result.

Internal contract violations are not retryable external failures.  Fallback is
never silent and does not advertise the failed stronger capability as provided.

Quarantine is permitted when safe progress or release cannot be proven.  It
closes incompatible admission, preserves ownership required for diagnosis or
controlled teardown, does not free ambiguous storage, and remains isolated to
the narrowest owner that can contain the failure.

## 5. Subsystem ownership

Concrete procedures remain in the document that owns the subsystem:

- `runtime-model.md` owns Provider acquisition and release, Rendering Profile
  rollback, Session finalization, and Display reconnect or restoration ownership;
- `display-provider-ownership.md` owns Display Provider and instance teardown;
- `render-resource-ownership.md` owns renderer-visible resource detachment and
  reclamation; and
- `../protocol/transition-protocol.md` owns guarded publication transitions.

Those contracts may strengthen this model, but shall not reclassify an internal
contract violation as an external failure or discard the primary failure.
