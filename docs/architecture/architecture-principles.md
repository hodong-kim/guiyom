# Architecture Principles

Status: normative repository-wide architecture contract.

## 1. Scope

These principles apply to architecture, implementation, review, testing, and
technical documentation throughout Guiyom.  Architecture-specific documents may
strengthen or specialize these rules, but shall not silently weaken them.

Library-embedding and future-backend-plugin readiness, platform neutrality, and
performance, safety, reliability, and maintainability at large and extreme scale
are mandatory design inputs.  They are not optional qualities to be considered
only after an implementation works.

A proposal that creates a material tradeoff among these qualities shall state the
tradeoff, its failure domain, its resource bound, and the evidence supporting the
decision.  Convenience for one backend, vendor, workload, or short-term patch is
not sufficient justification for weakening a long-lived contract.

### 1.1 Architecture terminology

1. **DCTR** — Display Command Transport & Recovery\
   → What **Display commands** carry and how they are transported and recovered
2. **LCBS** — Logical-State Cached-Boundary Synchronization\
   → How **GUI logical state** is safely synchronized and through which mechanism
3. **EBRA** — Execution-Boundary Runtime Architecture\
   → How **execution authority and boundaries** are divided across the runtime

## 2. Minimum Sufficient Design

A minimum sufficient design is the smallest design that fully satisfies the
defined goal and the engineering properties required to make that goal sound.
It is not the design with the fewest components, abstractions, checks, or lines
of code.

For a goal A, retain every structure, invariant, boundary, or capability needed
to achieve A with the required correctness, performance, safety, reliability,
maintainability, and testability under the intended operating conditions.  If
removing an element makes A brittle, weakens those properties, creates a known
architectural dead end for completing, operating, or safely evolving A, or
predictably requires redesign to complete, operate, or safely evolve A, that
removal is underdesign rather than simplification.

Do not add generality solely for hypothetical future goals B or C. Extensibility
is part of maintainability when it is necessary to complete, operate, or safely
evolve A without violating A's contracts or invariants.  Speculative extension
points, generic frameworks, and abstractions without such a requirement are
deferred until a demonstrated need exists.

Distinguish required structure from a particular implementation mechanism.
Required ownership, lifecycle, concurrency, failure, persistence, isolation, or
extension boundaries may need to be established up front, while the concrete
mechanism remains undecided until constraints, evidence, or implementation work
justify choosing it.

When deciding whether an element belongs in the design, ask whether omitting it
would compromise correctness, performance, safety, reliability, maintainability,
testability, or an extension path necessary for A.  If so, retain it.  If its
only justification is an uncertain future requirement unrelated to completing,
operating, or safely evolving A, defer it.

The following repository-specific rules apply this principle:

- Existing owners, contracts, and handoff objects are extended before parallel
  abstractions are introduced.
- Future flexibility alone does not justify a new package, hierarchy, task,
  queue, registry, cache, scheduler, state machine, or ownership graph.
- An extension point is a documented role, capability, value boundary, or
  lifetime boundary.  It is not dormant scaffolding or an unused interface.
- Optional capabilities do not enlarge the minimum implementation until a
  backend, product requirement, failure case, or measurement requires them.
- A temporary adapter identifies the invariant it preserves and the gap that
  remains.  It does not silently claim completion of the target architecture.
- Normative documentation is architecture surface.  Duplicate, speculative,
  historical, and explanatory material is removed, deferred, or linked instead
  of being retained as a second contract.

Extensibility means that a new implementation can be added behind a stable
contract without rewriting unrelated core ownership.  It does not mean that all
possible future implementations are predicted in advance.

## 3. Embedding and future backend plugin readiness

Two possible integration directions constrain current design:

1. Guiyom may be called by independently owned plugin or library code inside a
   larger host process.
2. Display and other backend implementations may later be packaged as plugins.

These are readiness constraints, not a current plugin-system design.  Guiyom does
not currently define a loader, registry, discovery protocol, private binary
plugin ABI, unload, or hot replacement.

Current code shall therefore:

- receive explicit Runtime, Session, Provider, or object context rather than use a
  hidden current context;
- allow independent hosts, Runtime contexts, Sessions, and backend objects to
  coexist without process-wide GUI authority;
- keep concrete backends behind backend-neutral role contracts and factories;
- select and validate Providers outside rendering, event, layout, and input hot
  paths;
- avoid deriving behavior from implementation names, module paths, or one assumed
  backend; and
- isolate backend failure to the narrowest valid owner or instance.

No speculative plugin infrastructure is required to satisfy these constraints.
Provider and factory ownership is defined by the Runtime and Provider documents.

### 3.1 Mutable global state

Mutable package-level, process-global, function-static, and hidden thread-local
state is prohibited except for the font-cache exception below.  In particular,
there is no hidden current Runtime, Session, Window, Display, Surface, Provider,
Rendering Profile, backend, scale, registry, retry owner, diagnostic owner, or
generation allocator.

An operating system or vendor library may expose unavoidable process-global
facilities.  Those external facilities do not authorize Guiyom to mirror them
with mutable global state.

### 3.2 Process-wide font-resource exception

The sole permitted mutable Guiyom global state is narrow process-wide font
resource state when sharing is required to avoid material repeated system-font
discovery or equivalent font-resource cost. The current Skia implementation in
[Guiyom.Fonts.Skia](../../src/typography/guiyom-fonts-skia.adb) retains one
process-wide `SkFontMgr`, a bounded share count, and the mutex protecting manager
creation, final destruction, and share accounting. Each acquired Text Layout
Provider captures its own native reference to that manager and owns its own
mutable `FontCollection` and construction mutex. Collections rotate under the
bounded history policy in [Package Boundaries](package-boundaries.md); they are
not process-global. This history bound is not a hard native-RAM limit.
It does not keep a Guiyom raw-font registry, raw metrics cache, or measurement
surface. The concrete collection owner is
[Guiyom.Text_Layout.Skia](../../src/typography/guiyom-text_layout-skia.adb).

The exception permits only the reusable font-discovery/fallback resource,
synchronization, and bounded share accounting required by the concrete font
subsystem.  It does not permit Runtime, Session, Window, Display, Surface,
Provider, Rendering Profile, backend selection, DCTR/LCBS/EBRA authority, GUI logical
state, retry, diagnostic, or generation state.  It does not own caller- or
backend-lifetime callbacks or tasks.  Resources whose validity is shorter than
the shared font-resource lifetime remain with their explicit Provider or backend
owner.

The shared state is thread-safe, failure-bounded, and isolated in the font
subsystem.  The exception is not precedent for any other global state.  Its
exact retained resource set and synchronization remain subject to profiling, stress
testing, and architecture review.

## 4. Platform neutrality

Backend-neutral code expresses Guiyom semantics rather than one platform's API
shape.

- Native handles, vendor records, platform enums, callback conventions, and
  implementation-defined ownership do not become backend-neutral contract types.
- A backend interprets native facts and publishes bounded Guiyom-defined values,
  immutable observations, explicit capabilities, or ownership-controlled
  resources.
- Platform-specific behavior is represented through a concrete implementation,
  capability, or explicit policy.  It is not inferred from implementation names
  in core code.
- One platform's main loop, threading model, coordinate system, DPI model,
  failure behavior, or resource lifecycle is not generalized without an explicit
  Guiyom contract.
- Platform neutrality does not mean lowest-common-denominator behavior.  A
  backend may expose a stronger capability while callers retain a defined
  unsupported or fallback path.
- A backend that cannot satisfy a required invariant reports unsupported or
  controlled failure.  It does not emulate success by silently weakening the
  contract.

Platform-neutral contracts remain testable with deterministic headless or fake
implementations without requiring native hardware or a vendor runtime.

## 5. Performance and extreme scale

Performance and scalability are architecture constraints, not late optimization
work.  Designs shall account for many Sessions, Windows, Surfaces, Widgets,
resources, events, failures, and repeated lifecycle transitions.

- Queues, retries, diagnostics, histories, pending work, retired resources,
  caches, and per-operation work are bounded.
- Arithmetic affecting coordinates, counts, strides, sizes, capacities, or
  allocation is checked before state publication or allocation.
- Hot paths avoid broad process-global or Session-wide locks, repeated Provider
  lookup, whole-tree mutation, and unbounded table scans.  Font-cache
  synchronization shall not serialize unrelated GUI work.
- Work is owned by the narrowest applicable object and scheduled with fairness so
  one hostile or overloaded owner cannot monopolize unrelated progress.
- Coalescing and latest-value replacement preserve lifecycle, protocol,
  acknowledgement, ownership, and terminal obligations.
- Resource budgets name their scope and failure behavior.  Capability success
  does not imply unlimited allocation.
- Recovery, cleanup, and reclamation perform bounded work per processing
  opportunity and retain durable progress when more work remains.
- Performance claims are supported by complexity analysis, measurement, stress
  testing, or fault injection appropriate to the affected path.

A faster path that introduces stale state, ambiguous ownership, silent data loss,
or unbounded failure behavior is not an acceptable optimization.

## 6. Safety and reliability

Every mutable state transition and cross-boundary resource has an explicit owner,
lifetime, validity condition, and failure path.

- Internal contract violations are not converted into success, no-ops, fallback,
  stale-work rejection, or ordinary external failure.
- External failures are classified and isolated to the narrowest valid failure
  domain.
- Generation, revision, identity, lease, or equivalent provenance is validated
  wherever an object can outlive or race replacement of its target.
- Logical invalidation, native retirement, and physical reclamation remain
  separate when their completion times differ.
- Cleanup preserves the first failure and does not release ownership that has not
  been detached unambiguously.
- Retry and fallback have explicit owners, bounds, cancellation conditions, and
  diagnostics.  Fallback is never silent.
- Cross-boundary data is immutable or transferred through an ownership-controlled
  object.  Borrowed mutable graphs do not cross execution boundaries.
- Teardown prevents new admission before draining or cancelling dependent work.

Reliability includes deterministic construction, rollback, repeated use,
shutdown, recovery, and test isolation; it is not limited to the normal running
path.

## 7. Maintainability

Maintainability is preserved by minimizing authority, state, coupling, and the
number of mechanisms that implement one concept.

- Each authoritative value has one documented owner.  Derived copies identify
  their source revision or lifetime where staleness matters.
- One semantic concern has one normative source of truth.  Specialized documents
  reference and refine that source rather than copying divergent rules.
- The normative document set is the smallest complete set needed for current
  contracts.  Obsolete, duplicate, speculative, book-outline, and implementation
  diary material is deleted or moved outside the normative architecture set.
- Package dependencies follow architectural roles and point from core contracts
  toward abstractions, not from core policy toward concrete implementations.
- Public and cross-package contracts use precise terminology for ownership,
  coordinate space, lifecycle state, failure class, and support level.
- Creation has a documented rollback path; destruction has a documented order
  and exactly-once ownership rule.
- New abstractions state why existing owners or contracts cannot satisfy the
  requirement.
- Compatibility code is localized, named, tested, and removable.  It does not
  establish a second hidden architecture.
- Diagnostics are bounded and owner-local so failures can be understood without
  retaining unbounded history.
- Architecture changes update affected documents and deterministic tests in the
  same change.

Code that is shorter but hides ownership, platform assumptions, or failure state
is not considered more maintainable.

## 8. Admission and review gate

A new architecture mechanism is admitted only when all applicable questions have
credible answers.

1. What current requirement, failure, or measurement requires it?
2. Why can the existing owner or contract not satisfy that requirement?
3. Is the boundary ready for library embedding and alternate backends, and is it
   platform-neutral?
4. What state and resources does it own, and how are they destroyed?
5. What are the queue, retry, allocation, cache, and reclamation bounds?
6. Which failures are internal violations and which are external failures?
7. What is the blast radius of failure, saturation, cancellation, and teardown?
8. Does it add mutable global state, a hidden current context, or a hot-path
   global lock?  If it is font-cache state, does it remain within the sole narrow
   exception defined above?
9. Can fake, headless, alternate, and independently owned host contexts satisfy
   the same semantic contract?
10. Which deterministic, stress, fault-injection, and lifecycle tests prove it?
11. Can any mechanism or normative text be deleted, deferred, or replaced by a
    reference without weakening a current invariant?

Missing evidence may justify deferring an optional capability.  It does not
justify speculative infrastructure or a silent weakening of an invariant.

## 9. Relationship to other contracts

This document defines repository-wide quality constraints.  More specific
contracts remain authoritative for their domains, including:

- `package-boundaries.md` for package roles and dependency direction;
- `runtime-model.md` for Runtime, Session, Provider, Rendering Profile, and
  execution ownership;
- `failure-model.md` for internal and external failure distinction;
- `diagnostics.md` for bounded diagnostic state;
- `transition-protocol.md` and `boundary-target-lifetime.md` for guarded
  transitions and storage-safe lifetime;
- `render-resource-ownership.md` for renderer-visible resource ownership; and
- `policies/TESTING-POLICY.md` for deterministic regression and fault injection.

When a specialized document appears to conflict with these principles, the
conflict shall be reported and resolved explicitly rather than selecting the more
convenient text silently.
