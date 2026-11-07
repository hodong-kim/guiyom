# CPU rendering component baseline

This is an explicitly invoked experiment, not part of the ordinary unit-test run.
It uses existing test fixtures and real Skia raster resources. It does not create a
native Display or measure compositor/driver presentation latency.

From the repository root, with the documented dependencies/toolchain available:

```sh
GUIYOM_BUILD_PROFILE=release rake cpu-rendering-baseline
```

The task uses the existing dependency/build configuration and builds
`guiyom_cpu_rendering_baseline.gpr`. It writes a fresh `run-*` directory below
`build/tmp/cpu-baseline`; it never overwrites an earlier run. Override
`GUIYOM_CPU_BASELINE_OUTPUT` and `GUIYOM_CPU_BASELINE_REPEAT` if needed.
The repeat count is admitted in 1..20, default 5. A count of 1 is a correctness
smoke run, not a tail-latency study. Debug runs are correctness evidence only.

To run already-built probes, use the target/profile-specific binary directory:

```sh
python3 tests/performance/run_cpu_baseline.py \
  --bin-dir build/bin/x86_64-unknown-freebsd15.1/release \
  --profile release --output "build/tmp/cpu baseline" --repeat 5
```

Use the actual `BIN_DIR` reported by the build configuration; the path above is
only the FreeBSD target example. The file workload currently uses POSIX paths.
FreeBSD is the measured platform. Linux/macOS compilation and native behavior are
not established by these results; Windows file-path support is not claimed.

## Workload version 5

- Raster: 1280×720 at scale 1 and 3840×2160 at scale 2, with clear only,
  256 rounded rectangles, or 100 draws of one pre-shaped paragraph. The common
  logical scene fits both viewports. Paragraph layout is timed separately.
- Window: 16 counter-observed children. Positive initial drawing, 100 idle
  visual opportunities, and 100 local invalidations coalesced into one snapshot.
  This uses the real synchronous Window visual callback and observes pending
  state; it never forces completion. A deferred handoff fails the fixture's
  settle expectation and requires interpretation, not a repaint-bug claim.
- List: 640×480, 40-unit rows, selection 0, 1,000 versus 1,000,000 model items.
  The same offsets and text are presented; actual bound indices, 14-row reuse,
  untimed near-tail/return, and complete adapter/row cleanup are checked.
- TextEditor: real files close to 1MiB and 64MiB, truncated only to whole
  58-byte UTF-8 lines. The repeated line contains Latin, Hangul, Japanese,
  Arabic and an emoji. Actual source offsets, publication generations,
  document revision, paragraph/staging bounds and tail/return are checked.
  Files are freshly written; OS cache is not flushed or verified.
- Input: a real Window and Reference Session with actual Skia. Normal Widget
  focus establishes input authority. Alternate 128 single-byte edits+selection
  and 128 selection-only transactions (16 warmups, 240 timed operations); verify
  exact document line/extent/revision, input revision/selection, automatic
  viewport/input projection and 6-to-3-character selected geometry. There is no
  manual viewport repair after transactions. Split odd/even samples by operation.
- Churn: a million-item List under a Window follows eight repeated size/display-
  scale/text-scale/Light-Dark states. Existing Window observation dispatch and
  logical layout are observed; a separate real Renderer consumes a component
  batch with manually supplied Clear/Scale. This is not a captured full Window
  snapshot or native queue/presentation timing. The List pool remains 29 rows.
  Completed old frame slots retain extent/generation across logical resize and
  other-slot reuse; the drawn slot must complete at its new generation/extent.
  Repeated state pixels match, themes/text scales differ, and non-background
  pixels plus the expected clear-color corner are checked.
- Paired Sessions: one explicit Runtime/Skia profile and shared budget identity,
  with two independently owned Session executors and Window/Editor documents.
  Compare 64MiB/64MiB and 1MiB/64MiB. Submit both transactions before host pumping;
  use a four-round first-owner pattern independent of 6/3-character selection.
  After 16 warmups, record 128 paired edit+selection rounds per owner. Verify exact
  input/document/viewport revisions, full first-line/extent, changed selection
  geometry, then close owner 1 and require 16 new peer publications. Runtime leases
  settle 2→1→0 and the shared budget/profile settle empty. Workers may execute
  between submissions; simultaneous execution or scheduler fairness is not assumed.
- Pressure: a real Skia factory bound to the existing Display Resource Pool,
  with a harness-owned Runtime-style Budget_Control/Waiter through the existing
  internal wiring. Repeat 100 fixed three-resource admission/mixed-slot cycles at
  5,120,000 bytes; verify 202 intentional rejections including two untimed queued
  and granted cancellation cases, exact target generations and final zero
  reservations/waiters/grants. This is single-Context accounting, not multi-Session
  fairness or a blocked worker shutdown test.
- Rotation: 3,073 real Text Layout constructions with sans and DejaVu Sans.
  Existing cached-attempt observations prove the 1,024-attempt boundary.
  The pin variant retains the last old paragraph across rotation and times its
  final reference release separately. No cache limit or production hook changes.

Raster/List/Editor use 16 warmups and 240 measured opportunities per process.
Repeat count, sizes and durations are experiment parameters, not application
performance budgets. Five processes and 240 samples give descriptive percentiles;
they are insufficient by themselves for a robust worst-case latency guarantee.

## Timing and correctness

`ARRANGE_SECONDS` means scroll/rebind/arrange for List, and synchronous
`set_viewport_anchor` staging for TextEditor. `SNAPSHOT_SECONDS` is each
Widget's draw-command construction. `SAMPLE_SECONDS` is synchronous
`Renderer.draw_batch`, qualified by exact target generation and pixel oracles.
Their sum excludes batch release, Clear-command allocation, observation,
hashing, setup and teardown; it is not total frame CPU time.

TextEditor's `FIRST_VIEWPORT_SECONDS` measures its first explicit anchor call
after creation/arrangement. Those current operations do not stage a viewport,
but file open, provider setup and Widget creation are excluded.
Input's COMMIT_SECONDS is synchronous transaction wall time.
PUBLICATION_SECONDS spans the transaction through observed Session restage
settlement, including immediate scalar checks, event opportunities, 1ms polling
and maintenance. Document readback, final semantic/geometry oracles, draw-command
construction and raster are outside that span. Positive new-revision/selection
geometry supplements pending/idle observations; this is not native input latency
or visible-frame completion. No IME composition or caret-navigation claim is made.

Churn uses 16 warmups and 240 samples, 30 per state. TRANSITION_SECONDS covers
set_theme, Window resize observation dispatch and pending logical layout.
SNAPSHOT_SECONDS covers List.draw. RESIZE_SECONDS covers only the separate
Renderer's logical target resize; SAMPLE_SECONDS covers draw_batch, including
concrete slot replacement when required. Clear/Scale construction, batch release,
all observations/hashing and cleanup are excluded. These wall-time components
are not summed into a native frame or a Runtime raster budget claim.
The manually supplied Scale uses the List's actually inherited Scale_Set.

| State | Logical extent | Explicit physical extent | Display scale | Text scale | Theme |
| --- | --- | --- | --- | --- | --- |
|1|640×480|640×480|1|1|Light|
|2|801×601|1002×752|5/4|1|Light|
|3|1920×1080|3840×2160|2|1|Light|
|4|640×480|640×480|1|1|Dark|
|5|801×601|1002×752|5/4|1|Dark|
|6|1920×1080|3840×2160|2|1|Dark|
|7|640×480|640×480|1|5/4|Dark|
|8|640×480|640×480|1|5/4|Light|

The odd fractional state proves independent logical/physical observation retention
and component transformation. It does not prove a native backend's ceil/nearest
calculation because physical dimensions are explicit input. Direct Renderer slot
checks are separate from the Resource_Pool pressure ledger experiment. Per-state
30-sample percentiles are descriptive; no robust tail guarantee is inferred.

Paired OWNERn_COMMIT_SECONDS is each synchronous transaction wall time;
OWNERn_PUBLICATION_SECONDS ends when that owner's exact input and viewport
publication is observed. It includes intervening second submission, immediate
checks, alternating host opportunities and 1ms polling. Final document/geometry
verification is untimed, and no raster/native frame timing is claimed.
PEER_CLOSE_SECONDS includes Window destruction, Session finalization and document
hold/close after all paired work has settled. It is normal teardown, not in-flight
cancellation or blocked shutdown. Shared budget identity is not budget-pressure
or fairness evidence. The isolated destructive-failure fence has the same
source-only, no-recovery qualification as the pressure probe.

Pressure's CYCLE_SECONDS includes the complete fixed allocation/rejection/grant/
resize/draw/free sequence and its scalar ledger assertions. It has 100 samples,
no warmups; preserve the first cycle separately when interpreting setup effects.
The two cancellation observations and final resource/profile cleanup are untimed.
This measures reservation ownership and real raster work, not pixel/present
correctness or total native memory. Its ambiguous-destruction fence is reviewed
source only: an isolated failing process stops dependent cleanup and exits,
without claiming reusable quarantine or recovery.

Window's inline snapshot timing includes visual dispatch, snapshot/handoff,
cleanup and after-layout delivery. No sample is native-present completion.

All successful processes require `CLEANUP,OK`. Cleanup preserves the first
error and does not retry uncertain destructive release. Pixel hashes complement
semantic extent/ink/state oracles; they do not prove complete typography,
fallback-font identity or native visual correctness.

The runner records all samples/stdout/stderr, executable hashes, file pattern and
hashes, profile/platform, available fontconfig matches, and before/after source
manifests for Guiyom and present sibling Clair/Cim repositories. Fontconfig
matches are observations, not proof of the exact Skia fallback used.
A source change makes the run fail, so compare only stable, matching builds.
Use the ordinary build receipts to establish dependency artifact provenance;
the runner does not rebuild or infer dependencies from timestamps.

Remaining operator/native and broader stress gates are listed in the roadmap.
Synthetic caret/composition, bounded soak and cooperative shutdown evidence do not
establish native IME, all-workload fairness or indefinite lifetime guarantees. The current source-level
resource counts do not measure total native RSS. See the
[rendering roadmap](../../docs/roadmaps/rendering-optimization-and-gpu-acceleration.md)
for results, remaining gates and the GPU hold.


## Same-owner bounded soak

After the existing `cpu-rendering-baseline-build` task, run explicitly on FreeBSD:

```sh
python3 tests/performance/run_cpu_soak.py   --bin-dir build/bin/x86_64-unknown-freebsd15.1/release   --profile release --output build/tmp/cpu-soak/results
```

This reuses `cpu_paired_probe` with the same Runtime, two Sessions, and two document
contexts over one freshly written 64MiB-pattern file. It retains 16 warmup rounds,
then performs 65,536 paired rounds and 16 positive peer transactions after closing
the first Session. The ordinary baseline invocation remains 128 paired rounds.
An optional third probe argument is admitted in 128..65,536 before timing arrays
are allocated (four bounded Duration series). A shorter explicit smoke can use
`--rounds 1024`; it does not establish the default soak duration.

Each 1,024-round checkpoint, warmup completion, and final round follows exact
publication and semantic checks. It records document revision, requested/published
viewport generation, paragraphs/staged bytes, pending/worker idle, shared ledger
and per-owner completion count. The runner checks ordering and exact revision
increments. Normal success also requires peer progress, Runtime session count0,
strict cleanup, unchanged source/dependency/executable hashes and all raw samples.
The raw time series goes directly to files, so output pipe backpressure cannot
block the child. Input/publication timing retains the paired probe's documented
polling and interleaved-submission qualifications; checkpoint/RSS observations
perturb the process and are not a native frame-latency measurement.

The host samples `/bin/ps -o rss= -p CHILD_PID` each second. FreeBSD ps defines RSS
in KiB. The unreaped owned child establishes PID identity throughout sampling.
RSS is whole-process resident retention, including allocator/native/runtime work;
neither a peak nor a slope alone proves a leak or a provider-owned memory bound.
A bounded prefix read detects the settled warmup checkpoint; the first host
observation of that checkpoint records a monotonic marker; only RSS samples started
after that marker enter the post-warmup subset. Detection follows actual warmup
with sampling/ps/scheduling delay. Raw child elapsed checkpoints and
host process-relative RSS times are retained separately. Child time starts after
initial Window/focus staging; host time starts before Popen, so their origins differ.

The predeclared experiment safety stops are a 900-second process wall stop threshold
and an observed RSS at or above1,024MiB. Both may be lowered by CLI options but not
raised. RSS polling is not a hard memory cap and can miss between-sample peaks.
These are experiment protection limits, not application performance budgets.
Any oracle/nonzero exit/observation failure also fails the run. On failure the
runner preserves partial files and the receipt, terminates its exact child, waits
5seconds, then if necessary kills and waits5seconds. Reaping failure is recorded;
signal delivery alone is not reported as completed cleanup. The threshold is not
a strict total900-second bound: ps may take up to2seconds and settlement adds the
two5-second waits. Signal errors are retained while a later kill/wait is attempted. Forced exit does not
prove normal provider/Session cleanup or in-process recovery.

This workload has independent Session executors, no forced concurrent execution
and no raster-budget competition. The observed zero shared ledger is an ownership
and settlement oracle. A successful bounded soak does not close native/IME,
blocked shutdown, all-workload fairness or indefinite lifetime gates.


## Session-local blocking saturation and cooperative shutdown

The explicit baseline target includes `cpu_blocking_probe`, whose library-level
test workload package reuses the existing continuation test's real Session owner
and protected pause gates. Each process performs50 cycles, each containing one
fresh Session/Runtime saturation scenario and one separate fresh shutdown scenario.
This is repeated lifecycle evidence, not another same-owner soak. There is no
warmup exclusion; first and subsequent cycles remain available in raw output.

Saturation positively observes two active workers paused, admits eight pending
items, and verifies that the eleventh is rejected without consuming caller ownership.
After release,14 steps,10 completions,zero cancellations and unrelated work before
continuation repeat are required. Shutdown positively observes closed admission
while the finalizer remains unfinished, then releases both cooperative workers.
Two steps,zero completions,two cancellations, successful finalizer return and
Session Closed are required. Every admitted item transfers its exact pointer.

SETUP_SECONDS measures fixture initialization for the saturation Session.
SATURATION_SECONDS measures gate release through positive idle/counter checks,
including up to1ms observation polling. FINALIZE_SECONDS is the finalizer's own
wall interval, including its intentional gate wait and host admission observation.
RELEASE_TO_RETURN_SECONDS covers gate release through Done polling, dependent-task
join and failure-state check. None is pure cleanup CPU or forced native cancellation
latency. They do not measure a global Runtime scheduler.

Every exception path releases borrowed gates before dependent-task implicit join.
A single owner attempts finalization once, and retained finalizer exceptions are
reraised as the primary cause. The existing runner's120-second subprocess timeout
is the outer safety bound; internal polling alone cannot bound Ada task join.
Isolated-process stop after an uncertain cleanup is not reusable quarantine or
fault-injection recovery evidence. Normal output is emitted only after all100
Sessions have returned from successful finalization and are Closed.

## Caret and composition semantic publication

The explicit target includes cpu_interaction_probe with a real Window, focused
Editor, Session and real Skia over the same 64MiB-pattern file. It performs16
warmup cycles and64 measured cycles of ten phases:
1. Right from byte0 to1.
2. Left back to0.
3. Shift-Right selecting bytes0..1.
4. Shift-Left collapsing to0.
5. Preedit Hangul "한" at document range0..0, local selection3..3.
6. Update preedit to "한글", local selection6..6.
7. Cancel composition without editing the document.
8. Preedit "한" again.
9. Commit its three UTF-8 bytes at0.
10. Delete those bytes, restoring the exact original line and extent.

Each caret request requires a new published generation, exact offset/selection and
valid geometry. Composition checks exact global replacement range and local UTF-8
selection, active projection and advancing derived caret geometry. Cancellation
requires inactive composition/projection and a newly published committed viewport.
Derived caret geometry may legitimately be unavailable after cancellation; when
available its origin must match. The next actual caret request proves fresh
geometry publication. No stale rectangle is substituted for unavailable geometry.

Every phase checks exact document revision, complete first-line bytes and extent,
matching automatic viewport publication and existing owner staging bounds.
There is no manual restage after setup. Normal completion requires800 operations,
160 document edits and strict Window/Session/document cleanup. Paragraph commands
are inspected but preedit glyph pixels and native IME behavior are not established.

PHASEn_SUBMIT_SECONDS measures synchronous request admission or transaction wall
time. PHASEn_SETTLE_SECONDS starts at the same point and ends at positive semantic
publication, including scalar checks, host opportunities and1ms polling. It is not
an additional interval to sum with submission. Transaction construction, document
readback, command inspection, batch release and cleanup are outside both timings.
The64 samples per phase are descriptive; repeats use fresh processes. Unavailable
cancel geometry is recorded separately in0..80 rather than required as an outcome.
