# Architecture Documentation Map

This file is a navigational index.  It does not replace or weaken the contracts
listed below.  Each normative rule has one owning document; specialized documents
reference and refine that owner instead of copying a parallel rule set.

## Repository-Wide Contracts

- [`architecture-principles.md`](architecture-principles.md) defines mandatory
  library-embedding and future-backend-plugin readiness, the font-cache-only
  global-state exception, platform neutrality, extreme-scale, safety,
  reliability, maintainability, and extension-admission rules.
- [`failure-model.md`](failure-model.md) owns common failure classification,
  result preservation, cleanup, retry, fallback, and quarantine rules; concrete
  subsystem recovery procedures remain in their subsystem documents.
- [`diagnostics.md`](diagnostics.md) defines bounded, owner-local Session
  diagnostic state and snapshots.
- [`package-boundaries.md`](package-boundaries.md) defines package roles,
  dependency direction, concrete implementation boundaries, and prohibited core
  dependencies.

## Runtime, Provider, and Execution Ownership

- [`runtime-model.md`](runtime-model.md) defines Runtime ownership and lifecycle,
  Session leases, Provider roles, Rendering Profiles, Session teardown and
  recovery ordering, and execution-boundary rules.
- [`display-provider-ownership.md`](display-provider-ownership.md) specializes
  the Runtime and Provider contracts for Display Provider storage and Display
  instance lifetime.

## UI, Rendering, and Output Models

- [`layout-model.md`](layout-model.md) defines the proposed minimum layout and size
  contract.
- [`theme-model.md`](theme-model.md) defines the implemented Window-owned,
  backend-neutral Theme contract.
- [`../widget-lifecycle.md`](../widget-lifecycle.md) owns Widget and Window logical
  finalization, storage reclamation, boundary pins, and Window retirement.
- [`window-size-control.md`](window-size-control.md) defines native client-size,
  application placement, creation decoration, usable-area observation, and recovery
  without conflating those contracts with Widget layout.
- [`render-resource-ownership.md`](render-resource-ownership.md) defines
  renderer-visible resource ownership and release ordering.
- [`hidpi-model.md`](hidpi-model.md) defines the implemented minimum HiDPI
  and output-metrics contract.

## Related Protocol and External-Boundary Contracts

- [`../protocol/transition-protocol.md`](../protocol/transition-protocol.md)
  defines guarded transitions and cross-boundary publication rules.
- [`../protocol/boundary-target-lifetime.md`](../protocol/boundary-target-lifetime.md)
  defines storage-safe boundary target acquisition and release.
- [`../C-API-OWNERSHIP-AND-LIFETIME.md`](../C-API-OWNERSHIP-AND-LIFETIME.md)
  defines public C API ownership, callback, and lifetime rules.
- [`../policies/TESTING-POLICY.md`](../policies/TESTING-POLICY.md) defines
  deterministic regression, fault-injection, and architecture-test expectations.

## Document Responsibility Rules

When adding or changing an architecture document:

1. Identify the single document that owns the semantic rule.
2. Put subsystem-specific procedure and state-machine detail in the subsystem
   document, not in a repository-wide principle document.
3. Reference an existing rule instead of restating it unless local specialization
   is required.
4. State whether a target contract is implemented, proposed, optional, or
   deferred when that distinction affects support claims.
5. Update this index when a primary architecture contract is added, renamed,
   merged, moved, or deleted.
6. Report and resolve conflicts explicitly; do not silently select the more
   convenient document.
7. Delete or defer a document or section whose scope exceeds current validated
   requirements, and do not preserve speculative text merely because it exists.
8. Before adding a document, prove that an existing owner cannot absorb the
   contract without mixing independent responsibilities.
9. Classify overlapping documents as keep, merge, or delete; do not preserve both
   merely to avoid editing references.
