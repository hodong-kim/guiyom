# Testing Policy

## Purpose

Guiyom tests are not limited to ordinary unit checks. They also preserve
runtime assumptions, lifecycle contracts, concurrency invariants, regression
guards, and previously observed failure modes.

The testing system is intended to support long-term architectural stability,
especially for concurrency, lifecycle management, snapshot recovery, and
backend execution boundaries.

---

## Defect Reproduction

When a suspected defect is not proven directly from language semantics, ABI
rules, or documented API contracts, a test should reproduce the observed
failure before the production implementation is changed.

Regression tests should remain after the defect is fixed whenever practical.

---

## Regression Rule

When a concurrency or lifecycle defect is reproduced, the preferred workflow
is:

```text
1. reproduce the failure;
2. narrow the fault injection;
3. add diagnostics if the failure is asynchronous;
4. make the test fail deterministically;
5. fix the implementation;
6. keep the regression test.
```

---

## Test Order

The preferred order is:

```text
1. reproduce the defect with a test;
2. apply the production fix;
3. verify that the test passes;
4. keep the test as a regression test.
```

---

## Backend Selection In Tests

A test must own the backend semantics that its assertions require.

- Tests for target/environment selection or active native-backend integration
  may use the production Default Runtime selection path.
- A test that uses concrete-backend capabilities, native diagnostics, or a
  backend-specific tester package must create an explicit Runtime fixture for
  that backend. It must not rely on whichever backend the desktop environment
  happens to select.
- Backend-neutral tests must establish their required logical state explicitly.
  They must not depend on incidental native mapping, rendering, configure, or
  callback scheduling to make an assertion become true.

This separation keeps native acceptance meaningful while preventing a change in
the user's desktop protocol from silently changing the semantics of unrelated
unit or contract tests.

---

## Production Code Changes For Testing

Tests should use public APIs when the required behavior can be observed through
public behavior.

When public APIs do not expose the required state or failure condition, a
dedicated tester package may be added.

Tester packages should expose observation or fault-injection interfaces needed
by tests without changing normal production behavior.

Temporary production changes for testing may be used when a defect cannot be
reproduced through public APIs or tester packages. Such changes should be
removed or restricted to test builds after the test reproduces the defect.

---

## Tester Packages

Tester packages should be named after the package under test with a `.Tester`
child package suffix.

For a package `P`, the corresponding tester package is named `P.Tester`.
Examples:

```text
Guiyom.Session.Tester
Guiyom.Renderer.Tester
```

Tester packages may expose internal state, counters, lifecycle diagnostics,
or controlled fault-injection points required by tests.

Tester packages must not be used by production code.

---

## Fault Injection

Fault-injection interfaces should be as narrow as possible.

Prefer invalidating:

- one endpoint;
- one transition;
- one queue direction;
- one lifecycle phase;

instead of corrupting an entire subsystem.

Fault injection must not accidentally introduce unrelated backend crashes
unless the test explicitly targets crash propagation behavior.

---

## Lifecycle Policy

Guiyom uses explicit lifecycle protocols as the primary resource-management
model.

Preferred lifecycle order:

```text
initialize
-> start
-> shutdown
-> diagnostics snapshot
-> finalize/free
```

Controlled finalization may remain as a fallback path, but it should not be
the primary mechanism used to stop:

- tasks;
- event loops;
- native display backends;
- renderer workers;
- diagnostic-bearing resources.

---

## Runtime Assumptions

Runtime-level behavior relied on by Guiyom should be tested explicitly.

Examples include:

- controlled finalization ordering;
- unchecked deallocation behavior;
- lifecycle fallback safety;
- backend task crash propagation;
- snapshot recovery ordering.

If the implementation depends on runtime behavior that is not guaranteed by
ordinary application logic alone, that assumption should be documented and
verified through tests whenever practical.

---

## Backend Crash Diagnostics

Backend task crashes must be observable through diagnostics.

Asynchronous failures should not silently disappear merely because the main
test runner continues executing.

Lifecycle and command-ingress regression tests should fail when backend crash
diagnostics report unexpected task failures.

---

## Test Categories

### Lifecycle Contract Enforcement

Core session lifecycle tests must verify the documented lifecycle state
transitions.

Repeated initialize/finalize calls are valid only when the corresponding
operation explicitly documents that behavior.

Invalid or duplicate lifecycle transitions must not be silently converted into
success.

### Renderer Lifecycle

Renderer worker creation and destruction are tested independently from normal
session startup behavior.

Session initialization must create exactly one renderer worker and must not
destroy a renderer worker during initialization.

### Session Exception Safety

Session command ingress must release synchronization primitives correctly even
when command publication fails.

### Runtime Assumption Tests

Runtime-dependent behavior relied upon by the architecture should be validated
explicitly through dedicated regression tests.

### Stress And Causality Tests

Stress tests intentionally exercise:

- queue saturation;
- event storms;
- full-duplex traffic;
- swap-chain concurrency;
- popup races;
- modal routing;
- z-order recovery;
- thread-agnostic UI mutation;
- deferred destruction;
- snapshot recovery ordering.

---

## Running Tests

Use the canonical native `rake test` entry point described in
[Build System](../build-system.md#build-output-root). It owns the complete
output-root/profile path; direct executable runs do not replace this gate.

Expected successful ending:

```text
=== All Tests Executed Successfully ===
Result: [SUCCESS] All test cases passed.
```

---

## Deferred Resource Owner Evidence

Capacity tests must allocate real Resources and leases and verify each exact
pointer occurs once across active/deferred owners, not merely compare counts.
Exercise a full destination, actual terminal Destroy commands without prior
invalidation, physical replacement refusal before any owner/revision mutation,
and later capacity progress without relying on duplicate terminal commands.
Physical same-generation reconstruction remains a separate contract.

Inject pressure-notification failure after durable transfers and verify all
batch members remain reachable, with the original sticky pressure cause intact.
Test exact terminal commands in null-Resource replacement gaps, generation
exhaustion, stale receipts, low revisions after new-generation activation and
preserved ordering within one generation. Do not raise test revisions merely
to conceal an old-generation watermark leak.

Bounded repeated ownership campaigns require exact iteration and terminal
markers plus framework success and unchanged source manifests. They are not
long-duration or unrestricted extreme-environment acceptance.

---

## Borrowed Native Owner Evidence

The original private borrowed Wayland no-Window fixture uses real libwayland
wire objects and production Provider/Runtime/Session owners, but creates no
Guiyom Window or SHM content. Separate prepared-target/role probes use hidden
logical Windows without ordinary native realization or content. Its synthetic peer and explicit host dispatch are not compositor,
application-focus or active-IME acceptance. Native no-acquisition, known-retained
and Unknown outcomes must remain distinct; an expected containment exit is not
successful reclamation. Exact completion markers and unchanged source manifests
are required in addition to process exit codes.

Repeated fixtures must settle their own event sources before destroying the
server event loop and retain partial-initialization cleanup. Process descriptor
counts after warm-up and at campaign end are a bounded regression observation,
not universal resource/heap-leak proof. Maximum RSS and bounded repetition counts
must not be reported as long-duration or worst-case performance guarantees.
The disposal-only oracle may adopt real uncommitted SHM/native allocations into
existing private Resource/Renderer fields after raster-budget admission. It must
call production cleanup, distinguish each consumed/surviving field and exercise
both active and deferred containment locations. It is not proof of normal
borrowed Window construction, content commits or busy-buffer release.
Post-disconnect abandonment tests must destroy actual proxy allocations before
disconnect and preserve only stale addresses afterward; do not fabricate leak
freedom by assuming disconnect reclaimed those allocations.
Owned retirement tests must separate request-only sever from physical release.
Pure-field sentinel probes assert exact retained values and closed admission,
then clear synthetic fields without native calls. Real-proxy ordering requires
actual production helper interposition, exact-once expected-address consumption
and completed disconnect after callback/source quiescence. A terminated task
without cleanup proof must retain owners, not certify reclamation.
Optional locally constructed proxies exercise cleanup fields, not optional
protocol behavior. Terminal no-wire teardown observations require a server FIFO
boundary and completed client disconnect; they do not prove absence of unflushed
requests.
Process-isolated environment descriptor handoff and partial startup ownership
must remain explicit. Unknown probes use fail-stop containment, never forced
owner release. Generated protocol inputs/scanner belong in frozen evidence.

Live construction rollback uses separate proof: two bounded actual-executor
pauses, executor-only sync/flush watermarks, and an out-of-band exact ID/type
creation/destructor ledger while the connection remains alive. The observer must
not dispatch or flush the active client. Generated live destructors are not all
visible to the local wl_proxy_destroy interposer. Distinguish pre-call simulated
refusal from retained real acquisition, verify no partial realization and exact
commit counts, reject repeated/out-of-order stages before effects, and observe
the actual original command exception independently of cleanup failure.
Optional wire objects require real handlers from the selected protocol XML.
Typed control responses require exact discrimination/framing assertions; a
command collision invalidates affected fixture acceptance, not ownership
assertions. Pause/flush failure is isolated failure without a reclamation claim.

Committed-slot tests must retain exact Resource leases through native callbacks
and consume them only after return, before reuse. Normal release progress must
follow actual descriptor readiness; a separate injected wake-failure test must
observe the explicit stop obligation rather than hide failure with polling.
Live detach precedes waiting on slot holds; terminal authority, not timeout or
connection error alone, breaks the cycle. Test both active and deferred Unknown
locations before forced Renderer/pool cleanup. A physical four-slot oracle and
the actual three-role Renderer producer are distinct evidence.
Measure empty, sparse and highest admitted scan populations using real owners;
do not forge counts or disable circuit breakers. Mapping observations must
allocate OS result storage for the actual page count or use bounded single-page
queries. Mixed mapping is not complete reclamation; a corrupted observation run
is invalid evidence and must be preserved and rerun after repair.
The committed-buffer borrowed physical slice retires only at binding stop.
Separate exact prepared no-role/role-only targets support Running retirement
without admitting buffers, public Window/present or menu/IME integration.
The [build-system probe contract](../build-system.md#private-borrowed-wayland-test-fixture)
defines supported probe modes and older-ABI negative coverage.

---

## Structural Testing Philosophy

Tests should preserve architectural invariants, not merely local function
behavior.

Particularly important invariants include:

- main-loop ownership independence;
- backend execution boundary safety;
- thread-safe logical GUI state access;
- snapshot immutability after commit;
- explicit lifecycle ownership;
- deferred destruction ordering;
- asynchronous causality correctness.

Tests may therefore validate system-level sequencing, lifecycle ordering,
or concurrency contracts in addition to ordinary functional correctness.
