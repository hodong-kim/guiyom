# Software Rendering Optimization and Introduction of GPU Acceleration

## Current Checkpoint

- Status: **RO-01a–j automated baseline established. RO-02a/b X11(XCB) SYNC duplication removal and WM atom batching verified. Current bounded pass complete, GPU introduction HOLD.**
- Draft baseline: 2026-10-07, Guiyom HEAD `28315c5`.
- 2026-10-09 user instruction: defer GPU introduction until software rendering work is complete.
  The subsequent instruction approved proceeding with the software roadmap after the documentation cleanup commit.
  RO-01 instrumentation followed documentation cleanup commit `bc1a6d4`. CPU improvement implementation is also covered by the existing continuation approval. The initial RO-02 removal of redundant XCB SYNC requests was verified in matching-source debug/release.
- Prerequisites to lift GPU HOLD: verification of the RO-01 baseline and the
  [RO-02 CPU Exit Gate](#cpu-exit-gate-before-gpu-implementation) below, and
  approval of the CPU exit review. This does not mean indefinite optimization or elimination of all CPU costs.
- Execution sequence: establish CPU baseline → measurement-driven CPU optimization and exit review →
  GPU/presentation design review → limited opt-in GPU implementation and validation →
  GPU-preferred policy for verified combinations.
- Permanent maintenance requirement: CPU-only execution and forced software selection remain fully supported paths.
  Maintain independent CPU performance, memory, and long-duration regression gates after GPU introduction.
- Established RO-01a–j raster/Window coalescing/List/Text Editor viewport and edit/selection,
  single-Context raster pressure/cancel, shared-Runtime paired progress, resize/scale/theme churn, same-owner bounded soak, cooperative blocking shutdown, and semantic caret/composition baselines.
  Automated verification of maintained reproduction targets is complete. No separate absolute performance threshold is required;
  software exit validation and GPU support combinations are not yet complete.
- **Exact resume:** Close the current bounded XCB pass with the RO-02a/b results below. Physical WM resize/presentation verification remains; subsequent CPU improvements proceed in narrow units backed by new bottleneck evidence.
  The user requires no separate absolute threshold; assess same-condition before/after improvement, correctness, safety, existing bounds, regressions, and memory trade-offs. Maintainability is mandatory; do not add complex branches, duplication, hidden state, or new owners for small gains.
  Skip Widget work without evidence of a significant bottleneck. Font/IME and Wayland are separate follow-ups, not prerequisites for this XCB work.
  The font experiment below is follow-up evidence for the shared Typography/Fontconfig path, not XCB presentation validation. GPU HOLD remains.
- Do not alter existing roadmaps' completion/deferral status or operator-only native gates.

## Goal and Non-Goals

To prevent GPU introduction from obscuring unnecessary CPU-path work or weakening software support,
instrument and improve the CPU path first, making its results prerequisites for GPU introduction.
The eventual policy is to attempt an available, verified GPU path first, and safely
fall back to software when GPU is absent, incompatible, or an explicitly recoverable external failure occurs.
A CPU-only configuration must not require a GPU device or successful
initialization. This policy does not describe the current implementation state.

Eliminating all CPU costs is not a prerequisite for GPU work. Actual improvements must be verified using equivalent representative workloads,
the causes of major costs and remaining limitations must be explained, and subsequent regressions
must be independently detectable. GPU performance gains are not justification for offsetting CPU regressions.

This plan does not preselect Skia Ganesh/Graphite or any platform-specific graphics
API. Do not preemptively create a general GPU framework, plugin loader, registry, global cache,
new scheduler, or worker hierarchy.

## Current Evidence and Contract Owners

Guiyom's currently confirmed usage paths are Skia raster surfaces and host-raster presentation.
`SkSurfaces::Raster` in `src/bindings/skia/skia-bindings.cpp`, Wayland's
`wl_shm` presentation, Cocoa bitmap presentation, and
[DRM Backend](../drm-backend.md) host-raster → dumb-buffer copy/page-flip are
the starting points for this plan. This does not mean the Skia library itself lacks GPU capabilities.
The absence of an explicit GPU disable flag in the current Rakefile Skia settings is likewise
not evidence of Guiyom GPU-path implementation or support. RO-01 records exact current source locations
and build settings again. The initial 2026-10-07 draft contained no new benchmark results; subsequent RO-01 measurements are recorded below.

This document owns only work sequence and exit criteria. Current contracts belong to the following documents.

- [Architecture Principles](../architecture/architecture-principles.md) and
  [Package Boundaries](../architecture/package-boundaries.md)
- [Runtime Model](../architecture/runtime-model.md),
  [Display Provider Ownership](../architecture/display-provider-ownership.md),
  [Renderer-Visible Resource Ownership](../architecture/render-resource-ownership.md)
- [Failure Model](../architecture/failure-model.md),
  [Guarded Transition Protocol](../protocol/transition-protocol.md),
  [Boundary Target Lifetime](../protocol/boundary-target-lifetime.md)
- [HiDPI Model](../architecture/hidpi-model.md),
  [Raster Allocation Budget](raster-allocation-budget.md),
  [Testing Policy](../policies/TESTING-POLICY.md) and [Build System](../build-system.md)

DCTR is **Display Command Transport & Recovery**, LCBS is **Logical-State
Cached-Boundary Synchronization**, and EBRA is **Execution-Boundary Runtime
Architecture**. Optimization must not merge transport, logical-state authority, or execution
authority or duplicate them under separate owners.

**2026-10-09 owner consistency confirmed:** Current source implements process-wide `SkFontMgr` and
per-Provider `FontCollection`/bounded rotation. The outdated global collection description in Architecture Principles
§3.2 was corrected to align with actual source links and current Package Boundaries
contracts. This change did not introduce a new global collection, and
the input-history bound is not interpreted as a hard bound on native font RAM.

## RO-01. CPU Baseline and Measurement Contract

Status: **RO-01a–j fixed automated baseline and reproduction-target verification complete. Out-of-scope native/follow-up evidence is specified below.**

The first experiment directly uses the existing Skia Profile/Renderer Factory and draw_batch.
At 1280×720/scale1 and backing3840×2160/logical1920×1080/scale2, separate clear,
256 rounded rectangles, and 100 paints of an already shaped paragraph.
Each fresh process records cold creation/first raster and separate paragraph layout costs,
retaining 240 raw timings after 16 warmups across 5 repeated processes. These counts are experimental
parameters, not an application performance budget or a reliable p99 exit gate.
Completion is verified via synchronous raster draw return plus frame generation; pixel oracle/checksum
are checked outside the timed interval. Native presentation, Session scheduling/layout,
full text/list workloads, fairness, pressure, and long-duration verification remain separate RO-01 items.
Experimental source and raw receipts are maintained in `build/tmp/cpu-rendering/`.
Do not count failed cleanup as normal termination; verify profile/lease/resource ownership.


### RO-01a component evidence (2026-10-09)

Source `bc1a6d4`, FreeBSD15.1 amd64, Ryzen5 PRO4650GE, release, explicit Skia
host-raster Renderer with no Display connection. Thirty fresh-process runs
(6scenes ×5), each16warmup+240samples, completed with unchanged Guiyom/Clair/Cim
source manifests. Draw completion, exact frame generation/buffer dimensions,
known pixels, stable first/last checksum and empty profile cleanup passed.
DejaVu Sans resolved to `/usr/local/share/fonts/dejavu/DejaVuSans.ttf`.

| Backing / scale | Clear | 256rounded rectangles | 100paragraph paints |
| --- | ---: | ---: | ---: |
| 1280×720 /1 | 0.042ms | 0.557ms | 0.367ms |
| 3840×2160 /2 | 2.406ms | 3.771ms | 3.445ms |

Values are the median of the five per-process p50 draw_batch durations. The 4K
clear per-process medians ranged2.385–2.417ms; worst observed4K rectangle sample
was4.872ms. These are descriptive samples, not a tail-latency acceptance gate.
Cold profile/renderer creation was about3.5ms; separate first paragraph layout
about5.0ms. Fresh process does not imply cold OS filesystem/font caches.
Text paints reuse one shaped paragraph; they do not measure100 shaping operations.
Process CPU/maximum-RSS accounting includes initialization, pixel verification and
cleanup, separately from timed raster work. No native present, input-to-present,
Session fairness, idle, pressure, long-run or total-native-memory conclusion follows.

Reproduction: `python3 build/tmp/cpu-rendering/run.py` performs normal release
prepare-dependencies/build, then the fixed experiment. That directory retains
`cpu_raster_probe.adb`, `cpu_raster_probe.gpr`, `build.py`, `run.py`, per-run raw CSV
and accounting, `results.json`, `summary.json`, `environment.json`, source before/
after/drift manifests and dependency artifact hashes. Probe source SHA256:
`44b23417453a05f36c1fabe4054214f28ca33f35dc9e3b9e3b4dba5582d02476`.
These are local experiment artifacts, not a maintained benchmark target yet.

The measured full-surface clear is a substantial part of these 4K scenes. Current
Window on_paint/on_draw rebuilds all visible content and emits Clear+Scale for each
admitted paint; Theme's focus-overflow contract relies on full-frame reconstruction.
Next: measure actual Window idle/local-repaint/coalescing work and preserve full-frame,
slot-generation and removed-overflow correctness before proposing any optimization.
No damage-region shortcut or RO-02 completion is justified by this component result.

A real Window snapshot probe with sixteen existing activity-probe children then
confirmed:100idle visual opportunities produced0additional child draws;100repaint
requests from one child coalesced into one accepted snapshot visiting each of the
16visible children once. Pending paint settled without a forced-completion hook.
The synchronous visual dispatch/snapshot-and-handoff took0.115ms in that single
mechanism check; it is not a statistical snapshot CPU or presentation latency.
The reference backend and synthetic renderable observation do not establish native
idle CPU or Session fairness. `cpu_window_probe.adb`, `build-window.py`,
`run-window.py` and `window-probe.log` retain the exact fixture and result.
Next component: actual List_View visible-row work across small/large model counts,
then Text_Editor viewport work; preserve existing whole-frame/overflow semantics.

- Identify the actual Renderer/Display path selected by forced software, ensuring automatic environmental selection
  cannot change the benchmark path. Measure the CPU baseline even in environments with a device.
- Distinguish release performance measurements from debug correctness/fault-injection results.
  Record source/dependency revisions, build profile, OS/backend, CPU/GPU/driver,
  compositor, output size/scale, font/input data, run duration, and repetition count.
- Separate startup/cold and steady-state/warm. Repeat measurements with identical inputs/environment,
  recording variance and instrumentation overhead. Do not declare differences smaller than noise to be improvements.
- Record input-to-present latency, frame-time distribution (p50/p95/p99 and worst case), deadline misses,
  idle/active CPU time, and throughput. If actual presentation completion cannot be observed,
  distinguish values up to submission from end-to-end latency.
- Divide costs into layout/shaping, snapshot/command generation, raster draw, copy/format conversion,
  backend presentation, synchronization/wait, and allocation.
  Measure at actual ownership boundaries; do not create global instrumentation owners or hot-path logs.
- Distinguish allocation count/bytes, live/peak RSS, Guiyom budget reservations, retained native
  font/image/raster resources, and residual quantities after release. Do not infer leaks from RSS alone.

### Representative Workloads

- Idle Windows, small local updates, and fair progress across multiple Windows/Sessions
- Representative scenes at physical output 3840×2160, display scale 2x:
  record both logical extent and actual backing extent to avoid confusing 4K/2x
- First viewport of a large Text Editor document, continuous scroll, edit/selection, IME preedit/commit,
  document replacement and arrival of stale asynchronous results
- Large-list viewport movement, fast scroll, repeated opening/closing
- Resize storm, maximize/restore, integer/fractional scale and text-scale changes
- Light/Dark, mixed text/font fallback, image/SVG and selection-area visual correctness
- Long-duration repetition, creation/retirement/recreation of many objects, queue/resource pressure, and teardown

Record measurement run duration, data size, repetition count, completion oracle, and safe stop conditions before comparison.
The user requires no separate absolute latency threshold. Preserve existing resource limits and failure contracts;
when native observation is impossible because of environmental permissions, leave it unverified.

Exit gate: reproducible CPU baseline and raw evidence, equivalent before/after comparison criteria,
bottleneck ranking, and instrumentation limitations must have been reviewed.

### RO-01b List viewport evidence (2026-10-09)

Measured actual `List_View` + `Label` + Skia at 640×480/scale 1/default selection 0 with
1,000 and 1,000,000 items in 5 fresh processes each. Each process performed
16 warmup + 240 equivalent offset transitions. Observed model index and 14
row binds were checked every time; separate untimed near-tail/return checks passed.
Created/peak rows were 14 for all runs, total binds 3,624, and final pixel hash
`8716234722724075784` was identical. After teardown, confirmed adapter reference 0,
live row 0, released=created, and empty fixture.

| Model count | Scroll/rebind/arrange p50 | Draw-command p50 | Raster p50 |
| --- | ---: | ---: | ---: |
| 1,000 | 0.323234 ms | 0.132587 ms | 0.066522 ms |
| 1,000,000 | 0.322523 ms | 0.132001 ms | 0.066577 ms |

The table shows medians of per-process p50s. `Batch.clear` and Clear command allocation are excluded from all three timing
buckets; their sum is not total frame CPU cost.
Native presentation, Session scheduling, arbitrary text/fallback, and general complexity
proof are outside this experiment. Only bounded row reuse and identical output at the actual specified counts/offsets
were confirmed. There was no Guiyom/Clair/Cim source drift.

In all runs, scroll/rebind/arrange at samples 57/130/203 increased to about 11.8–12.1 ms.
Because 73×14 is close to the existing Provider's 1,024-construction rotation boundary,
a separate existing Provider experiment confirmed the cached_attempts 1,024→1 transition.
The first compute with identical sans/14/width640 after rotation was about 11.3–11.6 ms; one sample
was 13.1 ms. Retaining pre-rotation paragraph references and measuring final release separately
did not eliminate the compute delay; that release was about 0.095–0.108 ms.
DejaVu Sans comparison yielded rotation compute of about 1.3–1.5 ms. This supports
rotation plus first sans compute as a substantial cost in this environment, not the explanation
that prior resource release is the main cost. A single fresh Layout path differs from actual Label reuse;
it does not establish internal font matching/shaping causes or behavior of every font.
Each condition used 3 processes, 3,073 constructions; create/compute/destroy/retained
release raw data are in `rotation-*.csv`, summaries/probe hashes in `rotation-summary.json` and
`rotation-sans-summary.json`. The original DejaVu source was separately retained.
Existing 1,024-operation/1MiB history bounds remain; do not relax them to hide latency.
Record this cost as an RO-02 candidate but first establish remaining RO-01 workloads.

Raw samples, per-process accounting, source/probe/executable hashes, and summaries are in
`build/tmp/cpu-rendering/list-results.json`, `list-receipt.json`,
`list-source-before.json`, `list-source-after.json`, and `list-*-r*.csv`.
Experiment source is `cpu_list_probe.adb`, `cpu_list_adapter.ads/adb`; execution uses
`python3 build/tmp/cpu-rendering/run-list.py`. The full component RO-01 exit gate
remains open; next is isolating the rotation-boundary cause and actual Text Editor viewport path.

### RO-01c Text Editor viewport evidence (2026-10-09)

Actual POSIX files of 1,048,524 / 67,108,842 bytes repeated the same 58-byte mixed UTF-8 line,
measured in 5 processes each. File creation was outside measurement; OS cache
was neither flushed nor checked. Using actual Skia at a 640×480 viewport,
16 warmup + 240 equivalent explicit line-anchor moves were performed.

| File bytes | Viewport staging p50 | Draw-command p50 | Raster p50 |
| --- | ---: | ---: | ---: |
| 1,048,524 | 4.027988 ms | 0.015971 ms | 0.250446 ms |
| 67,108,842 | 4.017167 ms | 0.015920 ms | 0.250892 ms |

The table shows medians of per-process p50s. The first explicit anchor-call typically took about22 ms;
the first process took52.4 ms. The maximum repeated staging time,17.44 ms, was retained in raw data.
Creation/arrange does not shape the current viewport, but provider setup/file open/
Widget creation are excluded from first anchor timing. Repeated timing likewise excludes batch clear,
Clear command allocation, observation, hashing, and teardown.

All runs had peak26 paragraphs / 1,482 staged bytes; actual first-line and
segment offset, request/published generation, document revision, and existing staging
bounds were checked. Separate untimed tail/return and re-raster of an identical snapshot also passed.
Final pixel hash was identical, `2633523937528971582`. In the initial experiment, batch→
Editor/root→document→renderer→profile cleanup passed; the maintained harness adds
Hold inactive/Context closed checks. There was no Guiyom/Clair/Cim source drift.

Raw data/file hash/probe hash are in `build/tmp/cpu-rendering/editor-results.json`,
`editor-receipt.json`, `editor-source-before.json`, and `editor-source-after.json`.
This result is synchronous viewport staging, not evidence of completion for edit/selection, Session async fairness,
IME, or physical presentation.

### Maintained reproduction and open baseline gates

To repeat temporary experiments from fresh checkouts, maintain an
[explicit CPU baseline target](../../tests/performance/README.md) under the existing test-build owner.
`GUIYOM_BUILD_PROFILE=release rake cpu-rendering-baseline` retains actual source/input/
executable hashes and raw samples in a new output directory. Ordinary unit tests do not
automatically execute long-running benchmarks. The target was verified alongside full automated debug/release gates.
Each profile had 120 suites / 1,238 cases / 90,287 assertions, 0 failures; SDK,
Theme/C ABI, demo, C/shared-Ada smoke, systray, and cleanup/IME probes also passed.
Additional benchmarks passed debug 1 repetition (15 processes) and release 5 repetitions (71 processes);
source/dependency/executable hashes matched before and after execution. Relative paths and paths with spaces,
output-path smoke, and failure receipts for timeout/missing required observations were checked.

Maintained release-target medians were 4K clear 2.404 ms, List staging about0.324 ms,
TextEditor staging about3.96 ms, reproducing the initial experiment's cost scale. These are not
before/after optimization improvements; all raw samples were retained separately.
Final evidence is in `build/tmp/cpu-rendering/final/validation-receipt.json`,
`maintained-summary.json`, and `release-measurements/run-1r4eausa/receipt.json`.
The single Python import bytecode in the validation manifest was explicitly identified and excluded
as a non-input generated artifact; both original and final source manifests are retained.

Initial RO-01a–c covers raster component, Window idle/coalescing, fixed List viewport,
actual-file Text Editor viewport, and Provider rotation boundary. RO-01d–e below
added edit/selection and single-Context pressure/cancel. Caret/IME,
stronger fairness across multiple Windows/Sessions, blocked shutdown, and
long-duration lifetime/native physical gates remain open. Do not declare full RO-01 exit or CPU completion;
sans rotation cost remains an RO-02 candidate limited to verified conditions.

### RO-01d edit/selection through the existing Session owner

Status: **Partial baseline and maintained-target extension automated validation complete.**
Attached Editor to an actual Window and used normal Widget focus requests. Measured the same
approximately1MiB/64MiB files 5 times each through the actual Skia profile of the existing Reference Session.
In 16 warmup +240 transactions, odd operations replaced the first ASCII byte and selected 6 characters,
even operations were 3-character selection-only. Statistics were separately preserved for both workloads.

| File / operation | Transaction p50 | Observed publication p50 | Raster p50 |
| --- | ---: | ---: | ---: |
| ~1MiB edit+selection | 0.174231 ms | 6.257559 ms | 0.303577 ms |
| ~1MiB selection-only | 0.169011 ms | 6.254288 ms | 0.301463 ms |
| ~64MiB edit+selection | 0.175018 ms | 6.256497 ms | 0.303948 ms |
| ~64MiB selection-only | 0.170318 ms | 5.788814 ms | 0.301854 ms |

Values are medians of per-process p50s. Maximum observed publication of18.461 ms was also recorded.
Transaction is synchronous call wall time. Observed publication runs from that call to
observation of Session restage settlement, including immediate scalar checks, event opportunities,
1ms polling, and maintenance. Document readback/final semantic checks,
draw-command generation, and raster were performed separately afterward. This is not latency of physical input
or visible-frame completion.

No manual viewport reconstruction followed transactions. Immediately checked document/input revision,
selection and activation, then after automatic restage verified the entire first line58bytes and document length,
new input snapshot, viewport generation/revision, and 6→3-character selection-width changes.
All runs verified26paragraphs/1,482 staged bytes, identical final pixel hash
`12734364286753490011`, and normal Window/Session/document/profile cleanup.
Success was not inferred merely from `pending=False` or worker idle. The fixture uses a Reference Display rather than native
Display, so evidence does not extend to compositor/IME/caret-navigation or
multi-Session fairness.

Raw data and per-operation summaries are in `build/tmp/cpu-input/input-results.json`,
`input-receipt.json`, and `input-*-r*.csv`; no source/dependency drift.
Added this scenario to maintained `cpu_input_probe.adb` and existing explicit runner.
The final maintained release target also passed 10 input processes. As in the first experiment,
the separated final p50s were edit transaction 0.176 ms, selection-only 0.171 ms, and
observed publication including 1ms polling about 6.255–6.259 ms. Maximum was 19.418 ms.
All raw data are retained in the run directory identified by the final receipt below.

### RO-01d–e matching-source validation

The aggregate of 816 source files is
`f70f1d2e30ad58db3ed14c64ed81ec5aa28e1bbcf53a1c9fc88507e2471f07f2`.
Debug/release each had 120 suites / 1,238 cases / 90,287 assertions, 0 failures;
existing SDK/Theme/C ABI/demo/C/shared-Ada/systray/cleanup/IME gates passed.
Explicit baseline target passed debug 18 processes, release 86 processes.
Guiyom/Clair/Cim source and each executable binary hash matched before and after.
5 runner checks for required pressure/input oracle omission, pressure sample omission, timeout partial-output preservation,
and fontconfig setup positive control, plus relative/absolute/space-containing path checks for 12 launchers,
also passed. No production source changes.

Final receipt and measurement summary are
`build/tmp/cpu-input-pressure/final/validation-receipt.json` and
`measurement-summary.json`. Reproduction source/runner are included in the existing maintained target;
reproduction does not rely on temporary logs alone. Do not declare full RO-01 exit, RO-02
optimization, or GPU commencement.

### RO-01e: bounded real-raster pressure component (2026-10-09)

The maintained explicit target now includes a real Skia factory through the
existing Display.Resource_Pool budget owner. A harness-owned Budget_Control and
Waiter use existing internal binding; no second reservation authority is added.
The fixed 100-cycle sequence admits two 400×400 resources at a 5,120,000-byte
capacity, rejects and later grants a third, rejects/gains 401×400 growth, then
checks mixed old/new slots through 200×200/300×300 resize and concrete reuse.
Exact ledger checkpoints include 2,566,400→2,084,800→2,284,800→640,000 bytes.
Two additional untimed cases cancel an actually queued request and an unconsumed
provisional grant. The first run passed 202 expected rejections, current target
generations, zero final reservations/waiters/grants and empty profile cleanup.

The maintained release target passed five processes/500 cycles plus ten untimed
cancellation observations. Median of process p50 cycle times was 0.138493 ms;
first cycles were 0.572408–0.589260 ms and the observed maximum was 0.589260 ms.
These are experiment observations, not application budgets or an optimization
comparison. Matching debug/release validation is recorded below. CYCLE_SECONDS includes scalar
checks and the whole fixed allocation sequence, 100 samples with no warmup; it is
not native presentation or a memory-footprint bound. Single-Context fixture
accounting does not close multi-Session fairness, sleeping-worker shutdown,
long-run pressure or physical native gates. Ambiguous destructive failure is
source-reviewed containment by stopping dependent cleanup in this isolated
process, not injected-failure recovery. See tests/performance/README.md.

### RO-01f: shared-Runtime paired Session progress (2026-10-09)

Observed independent executors of two Sessions sharing one explicit Runtime/Skia profile and the same
raster budget identity. After submitting transactions to each Window/Editor,
processed host opportunities alternately. Submission and first-observation order varied in a 4-round pattern
to avoid coupling the 6/3-character selection shape with fixed order. Workers can execute even before the second submission,
so the experiment does not enforce or guarantee concurrent execution itself.

Each of the two combinations ran in 5 fresh processes. After 16 warmup, retained statistics for 128 paired rounds
per owner. Values are medians of per-process p50s.

| File sizes | Owner 1 commit | Owner 2 commit | Owner 1 observed publication | Owner 2 observed publication |
| --- | ---: | ---: | ---: | ---: |
| ~64MiB / ~64MiB | 0.162013 ms | 0.161893 ms | 6.329200 ms | 6.329325 ms |
| ~1MiB / ~64MiB | 0.162289 ms | 0.161878 ms | 6.328995 ms | 6.329816 ms |

Maximum observed publication was 19.725 ms. Each owner timer starts just before its own transaction.
The first submitter's interval includes the peer's second submit,
while the later owner's timer excludes the earlier submit. Includes immediate scalar checks,
host opportunities, and 1ms polling, but not final document/geometry checks or physical presentation
completion time. This value is not a guarantee of global scheduler fairness or native latency.
No new shared scheduler was introduced into Runtime.

Every run checked the document's entire first line/length, document/input revision and selection, exact
viewport publication generation, and 6→3 selection geometry changes.
Each owner remained within 26 paragraphs / 1,482 staged bytes. After normal cleanup of the first Session's
Window, Session, and document, the peer published 16 new transactions;
completion counts were 144/160. Runtime lease count 2→1→0, final shared budget 0, and empty profile were
also verified. Median normal peer cleanup interval was about 1.36 ms, consisting of
Window destroy+Session finalize+Hold release+Document close after all work settled. This is not extended to in-flight cancellation,
blocked shutdown, or renderer contention budget pressure verification.

The final gate of maintained workload version 3 had debug/release each
120 suites / 1,238 cases / 90,287 assertions, 0 failures; existing downstream gates
also passed. Explicit target passed debug 20 / release 96 processes.
The aggregate of 817 source files
`99148d7052820d6521893b6f5bf2e10e070cc0aad2443452222a6b5f0dac0948`
and Guiyom/Clair/Cim source and executable binary hashes matched before and after.
Runner checks for paired semantic/timing omission, timeout partial-output preservation, normal setup, and
12 launcher relative/absolute/space-containing paths also passed. Source changes are limited to the test-side reproduction
harness. Raw data and final receipt are
`build/tmp/cpu-paired/final/validation-receipt.json`,
`measurement-summary.json`, and `release-measurements/run-swrne6u8/receipt.json`.

Caret/IME, native resize/theme/fractional-scale acceptance, stronger contention/long-duration progress,
blocked shutdown, and native physical gates remain open. Do not yet declare full RO-01 completion or RO-02
commencement; maintain GPU HOLD.

### RO-01g: resize/scale/theme churn component (2026-10-09)

Cycle logical size, display/text
scale, and Light/Dark state through the existing Window Resize observation test path and set_theme.
Check inherited List scale/theme, logical layout, and explicit physical extent retained by Window;
verify the corresponding transformation and actual raster generation/output in a separate Skia Renderer component
batch. Clear/Scale required by List.draw are explicitly added by the harness, so do not claim capture of the actual full Window snapshot or native
presentation.

Use a finite state set including integer and fractional display scales, odd logical extents, up to 4K backing, and text scale.
Distinguish existing purpose-specific rounding contracts; do not extend explicit
physical observation to a universal native rounding policy. After resize, verify other frame slots retain previous extent
and a new generation completes after each slot reuse.
Do not attribute Runtime budget accounting to this direct Renderer experiment; distinguish it from RO-01e
Resource_Pool ledger evidence.

Status: **Partial baseline and maintained-target verification complete.** Cycled 8 states through 16 warmup +240 iterations.
Checked each state's logical/physical extent, inherited theme/scale, current frame generation, and retention of previous extent/generation
for 3 unselected slots. Per-state output hashes matched across 5 release processes and each iteration;
release of 29 pooled rows and profile cleanup completed. The first temporary probe row-count
oracle failed because it used ceil; corrected to floor(viewport/row)+2, the actual List contract.
This was a harness error; production code was unchanged.

Values below are medians of per-process p50s in ms. Each process/state has 30 samples.

| State | Logical / physical | Display / text scale | Theme | Transition | List snapshot | Raster |
| --- | --- | --- | --- | ---: | ---: | ---: |
| 1 | 640×480 / same | 1 / 1 | Light | 0.283144 | 0.159243 | 0.121261 |
| 2 | 801×601 / 1002×752 | 1.25 / 1 | Light | 0.308811 | 0.178890 | 0.295852 |
| 3 | 1920×1080 / 3840×2160 | 2 / 1 | Light | 0.528745 | 0.262108 | 2.694982 |
| 4 | 640×480 / same | 1 / 1 | Dark | 0.345877 | 0.161566 | 0.132036 |
| 5 | 801×601 / 1002×752 | 1.25 / 1 | Dark | 0.305792 | 0.178830 | 0.421942 |
| 6 | 1920×1080 / 3840×2160 | 2 / 1 | Dark | 0.536019 | 0.262895 | 7.328628 |
| 7 | 640×480 / same | 1 / 1.25 | Dark | 0.358132 | 0.161742 | 0.629101 |
| 8 | 640×480 / same | 1 / 1.25 | Light | 0.026546 | 0.251358 | 0.076676 |

Transition is theme/resize observation and logical layout; snapshot is List.draw.
Separate logical renderer resize p50 was 0.000061–0.000746 ms; actual slot allocation/replacement
is included in raster time. State differences result from changes to previous state/slot history and workload together;
do not interpret them as independent costs of Light/Dark itself. Maximum raster was 8.360257 ms;
maximum transition was 12.560249 ms. Hash/semantic observations, batch clear/initial command construction, and cleanup
are outside timing. This experiment is not evidence of purpose-specific rounding, native scheduling/presentation, or actual DPI transitions.

With the aggregate of 818 source files
`86f9b48d5160d1afdcf8741bd0f8b60826a9f291e0edcdb4ddd48bbd2bc7318b`,
debug/release each passed 120 suites /1,238 cases /90,287 assertions and existing downstream gates.
Explicit baseline target passed debug21/release101 processes, 5 runner-contract fixtures, and 12 launcher
relative/absolute/space-containing path checks. Guiyom/Clair/Cim inputs and executable binary hashes matched.
Raw data and exact run paths are in `build/tmp/cpu-churn/final/validation-receipt.json` and
`measurement-summary.json`; reproduction source/commands are retained in the
[maintained target](../../tests/performance/README.md).
Next RO-01h performed a bounded soak retaining the same owners. Do not declare full RO-01 exit, RO-02 commencement,
or lifting GPU HOLD.

### RO-01h: same-owner bounded soak (2026-10-09)

This experiment retains the existing paired probe's same Runtime, two Sessions, and two 64MiB document contexts.
After 16 warmup, perform 65,536 paired rounds and 16 peer rounds after first Session shutdown.
Keep the existing 128-round baseline default; restrict only the optional argument to 128..65,536.
Allocate measurement arrays after that admission; record raw output in files.
Every 1,024 rounds and after warmup, observe revision/generation, paragraph/staged byte,
pending/worker-idle, and shared budget ledger after exact publication. A separate host runner records the same child PID's
RSS at 1-second intervals. RSS is a whole-process observation including allocator retention,
not itself a native heap bound or leak determination. This path does not generate raster contention.

Experiment safety conditions stop execution upon a 15-minute wall deadline, child RSS of 1GiB or more, abnormal child exit, or
semantic oracle failure. These values are finite execution/resource protection conditions, not application SLAs.
On stop, reap the direct child using bounded waits of 5 seconds after terminate and, if needed, 5 seconds after kill;
do not record reap failure as normal termination. Retain partial stdout/stderr/RSS and failure receipt.
Normal success requires all exact publications, expected completion counts, surviving peer, Runtime count0, and cleanup oracle.
Forced exit is not evidence of normal cleanup/recovery; this single bounded run does not establish general
long-term absence of leaks or scheduler fairness. Record source/binary/dependency inputs alongside
post-warmup RSS by time interval, resource ledger, and progress.

#### RO-01h observed result

One release process completed 65,536 paired rounds normally in 437.975 seconds.
Owner completion counts including warmup were 65,552/65,568, with 16 further peer completions after first Session shutdown.
Verified Runtime lease2→1→0, strict cleanup, and direct child reap. Source/Clair/Cim and binary
hashes matched before and after. At 130 checkpoints, each owner's revision/request/published progressed exactly
17→65,553, retaining paragraphs26/staged1482, pending=False/worker-idle=True,
and shared reserved/waiter/grant0. This ledger0 is an observation of a path without raster contention.

| Owner | Commit p50 / p99 | Observed publication p50 / p99 / max |
| --- | --- | --- |
| 1 | 0.161627 / 0.182306 ms | 6.328039 / 19.553693 / 21.189962 ms |
| 2 | 0.161516 / 0.183359 ms | 6.327889 / 19.551839 / 20.988490 ms |

These are correlated repeated samples from one process, not a comparison of five fresh processes or a general tail SLA.
Publication includes existing polling/peer submission and scalar checks, not visible-frame completion.
Peer shutdown of1.375634ms is normal Window/Session/Document termination after all requests settled.

Of 437 total RSS samples, separately aggregated 435 starting after the host observed the warmup marker.
Host elapsed starts just before Popen; child checkpoint elapsed starts after initial Window/focus preparation.
The same PID association is maintained, but the two time origins are not treated as identical.

| Post-warmup sample quarter | First / last KiB | Min / max KiB |
| --- | --- | --- |
| 1 | 47,572 / 50,392 | 47,572 / 50,820 |
| 2 | 50,400 / 50,912 | 50,400 / 51,048 |
| 3 | 50,920 / 51,428 | 50,920 / 51,624 |
| 4 | 51,436 / 51,804 | 51,436 / 51,992 |

Observed RSS increased, but causes were not decomposed. Retention by allocator/native/runtime and gradual page use
of up to4×65,536 Duration timing array elements are also included in this process. This result is neither a leak determination nor
evidence of absence of leaks or an indefinite memory bound. The1GiB criterion in 1-second RSS polling is an observational stop condition,
not a hard memory limit.900 seconds is the stop-request threshold; ps up to2 seconds and terminate/kill waits of5 seconds each
may be additional.

Actual1024-round smoke and 8 runner-contract checks passed. Fake child fixtures checked checkpoint/timing omission/stale progress,
deadline/RSS stop, signal errors, and post-kill reap failure, verifying preservation of partial evidence and
failure receipts. This is not verification of recovery from actual native resource destruction failure.
The maintained reproduction command is in [performance README](../../tests/performance/README.md#same-owner-bounded-soak),
with raw data in raw.csv/rss.csv/receipt.json under `build/tmp/cpu-soak/measurements/soak-a2lfairn/`.
With the aggregate of 819 source files
`6124bed342237ea4be43be5e717ba7b1de4feb3f401b35aadcd3ccda5f6b9c6a`,
debug/release each passed120 suites /1,238 cases /90,287 assertions and existing downstream gates.
Default baseline debug21/release101 processes also passed unchanged, verifying existing128-round behavior.
Relative/absolute/space-containing paths for 12 launcher types and the 8 soak runner-contract checks above passed.
The new soak runner also passed an actual1024-round smoke with spaces in binary/output/input paths;
round127/65,537/non-numeric input was rejected before owner creation.
Guiyom/Clair/Cim inputs matched before and after validation; no production source changes.
Final corresponding evidence is retained in `build/tmp/cpu-soak/final/validation-receipt.json` and
`measurement-summary.json`. Next automated unit is observation of saturation/cooperative shutdown
of existing Session-local blocking work. Do not declare full RO-01 exit, RO-02 commencement, or lifting GPU HOLD.

### RO-01i: bounded Session-local blocking saturation/shutdown (2026-10-09)

Maintain an explicit component probe reusing the existing Blocking_Work_Continuation test's actual Session owner and protected gate.
Perform saturation and cooperative shutdown in each fixed50-iteration repetition, distinguishing
provider/Session creation costs from elapsed observation time after gate release. First verify that2 active workers
have actually paused, then fill8 pending slots, verify rejection of the11th request and retaining caller ownership,
and after release verify14step/10completion/0cancel and unrelated-before-repeat.
The shutdown scenario verifies the positive state where admission is closed by finalize after2 active workers pause,
but finalization has not yet completed. After gate release, check2step/0completion/2cancel, normal finalizer return, and
Session Closed.

Retain an external subprocess120-second limit and gate release on exception paths. Due to implicit join
of Ada dependent task scopes, do not claim a shutdown bound based only on internal polling. Finalize is performed only once
by a single owner; do not retry uncertain destructive outcomes. This result is a bounded observation of Session-local
FIFO/cooperative work, not evidence of forcible cancellation of OS/native blocking calls or global scheduler
fairness. Maintain source/test runner and associate it with matching-source results below.

#### RO-01i observed result

5 release processes each completed50 saturation+cooperative-shutdown cycles. In each process, confirmed100
fresh Session/Runtime shutdowns, caller ownership preserved across50 rejections, saturation700step/500completion,
and shutdown100cancel. Pause/observation points were verified using actual protected state and exact admission,
not inferred from arbitrary sleeps alone.

| Wall interval | Median of process p50 | Maximum |
| --- | ---: | ---: |
| Saturation fixture setup | 3.300171 ms | 3.837702 ms |
| Gate release → positive idle/counts | 1.007389 ms | 1.010600 ms |
| Finalizer start → return | 2.586830 ms | 2.780653 ms |
| Cooperative release → observed return | 2.012795 ms | 2.016180 ms |

All initial50 samples were retained with no warmup exclusion.1ms polling may dominate observed time.
Finalizer interval includes intentional gate pause and host admission observation wait;
release→return includes Done polling/task join/state checks. Do not interpret this as pure cleanup CPU or
forcible cancellation latency for a noncooperative OS call.

Review identified a test-side race where repeated reads of finalizer failure/completion state could obscure the original exception;
corrected it to one protected Require_Pending decision. The prior full-gate attempt was canceled by the writer,
and retained after confirming terminal state and absence of remaining build/Xvfb processes. Original exception preservation and
single-attempt uncertain cleanup were source-reviewed, not fault-injection verification of actual destructive failure recovery.

With the final aggregate of822 source files
`e0311745416d7facd9b35c98072590eb054be7a2d2493a5e19b33802deb5b5f9`,
debug/release each passed120 suites /1,238 cases /90,287 assertions and existing downstream gates.
Explicit baseline target passed debug22/release106 processes,5 runner contracts,
and relative/absolute/space-containing path checks for12 launcher types. Guiyom/Clair/Cim and executable binary inputs
matched before/after; no production source changes. Raw data/hashes/environment are identified by
`build/tmp/cpu-blocking/final/validation-receipt.json` and `measurement-summary.json`;
reproduction source/commands are in [performance README](../../tests/performance/README.md).
Next is RO-01 exit audit after a small caret/preedit commit/cancel unit. Do not retrospectively designate measured values as
application acceptance budgets. Subsequent user instructions removed the wait for absolute-budget approval;
RO-02 proceeds with same-condition comparisons. Retain GPU HOLD.

### RO-01j: caret/composition semantic publication (2026-10-09)

The maintained cpu_interaction_probe uses an actual Window/focus/Session and realSkia.
Ran16 warmup+64 measured cycles, each with10 phases, on the same64MiB-pattern document.
Fixed Right/Left and Shift selection, preedit update U+D55C→U+D55C U+AE00→cancel, and preedit→commit→original-text restoration.
No manual restage after initial setup. Every process verified800 operations/160 document edits,
exact bytes/extent/revision/selection, new caret/viewport generation and automatic projection,
maximum26 paragraphs/1,488staged bytes, and normal owner cleanup.

Values below are medians (ms) of per-process p50s from5 fresh release processes. Submit is the synchronous request/
transaction interval; Settle is from the same start to observation of automatic semantic publication.
Do not add the two values. Settle includes scalar checks/host opportunities/1ms polling.
Document readback, command checks, batch release, and cleanup are excluded.

| Phase | Submit ms | Settle ms |
| --- | ---: | ---: |
| 1. Right | 0.0077 | 5.0911 |
| 2. Left | 0.0067 | 1.0555 |
| 3. Shift-Right | 0.0062 | 5.1081 |
| 4. Shift-Left | 0.0062 | 5.1098 |
| 5. Preedit U+D55C | 0.2046 | 2.2668 |
| 6. Update U+D55C U+AE00 | 0.1958 | 2.2570 |
| 7. Cancel | 0.1566 | 4.2337 |
| 8. Preedit U+D55C | 0.2068 | 2.2728 |
| 9. Commit | 0.1447 | 5.2613 |
| 10. Restore | 0.1885 | 4.2687 |

Maximum observed Settle was18.379ms. This is not completion of native IME/OS candidate windows or
glyph pixels/visible frames. Verified the exact replacement range of the active composition,
local UTF8 selection, and advancing derived caret geometry.
Geometry unavailable after cancel is permitted by the existing contract. Each of these5 processes observed80
unavailable results, followed by a new generation/geometry from the next actual caret request.
The initial probe's cancel-always-available expectation was corrected as an erroneous oracle, not a production defect.

With the aggregate of823 validation source files
`0fe3b0fa97e37628ebcc4a37a1a26d16d4de9f9a09b362c4c95ca5a5502f5679`, debug/release each passed
120suites/1,238cases/90,287assertions,0failures, and13 build/downstream tasks.
Maintained baseline passed debug23/release111 processes,5 runner-contract fixtures, and
12launchers×relative/absolute/space path checks. Guiyom/Clair/Cim source and
executable binary hashes matched before and after. No production source changes.
Raw data/source/dependency/artifact provenance/summary/validation receipts are
retained in `build/tmp/cpu-interaction/final/`; fresh clone reproduction uses existing
`GUIYOM_BUILD_PROFILE=release rake cpu-rendering-baseline`.
Input/measurement boundaries are owned by the [maintained README](../../tests/performance/README.md).

### RO-01 exit review: fixed automatic scope and comparison policy

RO-01a–j is the bounded automatic component inventory for this pass. It covers
raster/Window coalescing, large List and Editor viewport work, edit/selection,
raster pressure/cancellation, paired independent Session progress, component
churn, same-owner soak, cooperative blocking shutdown and semantic caret/preedit.
Each result retains its actual completion oracle and exclusions. These components
are not combined into an end-to-end native latency or total-memory claim.

The maintained workloads and raw evidence satisfy reproducibility for their
recorded FreeBSD/CPU/font/profile conditions. Reproducible raw evidence, bottleneck ranking and measurement-limit review are
available for the fixed automatic scope. The user explicitly requires no separate
absolute performance threshold and authorizes autonomous optimization. This closes
the former budget-policy prerequisite: judge each slice by matching-condition
before/after improvement with correctness, safety, resource bounds and memory
tradeoffs reviewed. Separately, native presentation/IME/physical-scale
evidence and broader pressure/adversarial lifetime coverage remain open for the
applicable later validation and CPU Exit Gate. This list does not add an unlimited
new prerequisite to RO-01. Existing correctness tests supplement component evidence;
their pass counts are correctness evidence, not proof of a performance improvement.

The already-authorized RO-02 improvement work uses this measured FreeBSD environment,
fixed workload bytes and source-bound before/after runs as the first comparison
scope; keep actual application/native response targets distinct from polling-based
component observations. Do not promote observed medians/maxima or experiment
safety stops into application limits. Candidate comparisons require unchanged
semantic/ownership/failure oracles, existing resource bounds and retained-memory
accounting. The user does not require absolute application targets. Do not invent numerical
limits or retain changes with no useful measured gain or an unexplained regression.

Historical baseline candidate ranking (font/IME deferred by the later user scope):
1. Provider collection rotation plus first sans compute: roughly11–13ms in the
   isolated control, with old-resource release separately small. Inspect the exact
   public font-matching/setup path before choosing a change; preserve the existing
   1,024-attempt/1MiB history bounds and exact retained paragraph ownership.
2. Whole-surface4K raster cost, including roughly2.4ms clear. Current whole-frame
   reconstruction and overflow/slot correctness are requirements; no damage-region
   shortcut is justified without an independently valid design and measured gain.
3. Other components remain baselines rather than demonstrated production defects.
   Polling-limited publication and whole-process RSS do not isolate a hot function
   or prove a leak, so they do not justify speculative caches or scheduling layers.

The fixed RO-01 automatic baseline supports the already-authorized RO-02 slices.
Overall CPU acceptance remains open; baseline completion does not close the CPU
Exit Gate. Native/operator
evidence and CPU termination approval remain necessary before any GPU work.

### Deferred font investigation (2026-10-09)

Following user scope clarification, retain Font/IME as separate follow-up. No production font changes.
In the current FreeBSD public-Skia control, new FontCollection sans lookup+local release was
about10.42ms, and the manager family style-set (97styles) path also about10.42ms. Direct
matchFamilyStyle was about1.05ms, but across243 weight/stretch/slant combinations with the same manager,
serif105 and monospace172 Typefaces differed from prior family-set selection. Exclude simple replacement.
Agreement for sans/DejaVu is not evidence of general equivalence.

Temporary provider-local reuse of one family's entire StyleSet in 3 fresh processes
reduced the warm median for new collection lookup from10.43–10.46ms to0.121–0.123ms,
while cold lookup remained about13.7ms. For the owned32lookup process only, truss -c showed
total syscall20754→2712,open3204→197,mmap3358→351. This trace includes startup
and is separate from untraced timing. Family-mode count is the number of styles; collection mode counts
returned faces; Typeface IDs are process-local.

This is not an adopted implementation. Further verification is required for OS font file accessibility/update observation, native
retention of the last StyleSet, Provider replacement/failure/oversized cases, and existing paragraph lifetime.
Do not newly claim immediate live-font refresh or generalize to Windows/CoreText.
Raw data and temporary source are retained in lookup/compare CSV under build/tmp/cpu-font-rotation/,
lookup-summary.json,candidate-summary.json,collection-syscalls.txt,cached-syscalls.txt.
The existing maintained target's pre-change release5-run baseline and8192-round soak
also completed normally in before/; subsequent font production optimization was deferred.

### RO-02a XCB SYNC obligation and rejected transfer experiment (2026-10-09)

In the owned Xvfb/client PutImage component, compared existing 204,800-byte chunk and negotiated
maximum request at 720p/4K, each with 3 fresh processes, 16 warmup + 64 frames.
4K request count decreased from 167→2, but server fence completion median worsened from 8.25–8.55ms to
10.91–11.10ms. 720p also worsened from 0.775–0.793ms to 1.069–1.085ms.
Thus reject maximum-request merging and retain existing chunk arithmetic/transfer path.
First/last full RGB readbacks matched. A fence is not evidence that every asynchronous error
from preceding unchecked requests was collected, nor physical screen completion/WM/compositor latency.
Raw data: probe.c, run.py, summary.json, and CSV/log under build/tmp/xcb-upload/.

The narrow improvement adopted is removal of SYNC SetCounter that repeated for every valid frame without a new WM request.
Add one actual-request-obligation Boolean to existing Sync_State, handle repeated requests with 0/same value,
and preserve latest-request coalescing and counter lifetime. Consume the obligation only upon success of the same
flush after existing valid frame transfer; retain it on failure. No new retry owner.
This reduces redundant X protocol emissions; do not claim syscall/wall-clock improvement.
Preserve latest-request-value submission semantics of the [EWMH SYNC protocol](https://specifications.freedesktop.org/wm/latest-single/).
Successful flush is the request submission boundary, not server processing completion.
Only the regression's separate counter query verifies the actual server value.

First confirmed RED at the existing Tester boundary using a real Xvfb counter.
Regression checks 2,000 idle iterations, zero/repeated/latest requests, exact flush failure caused by
actual transport shutdown, and counter retirement reset. Cumulative request count is
[0, 1, 1, 2, 3, 3], and actual server counter values were verified by query. No separate timing/syscall
improvement was measured, so none is claimed. Add one Boolean to existing per-window state, without
adding locks/queues/caches/workers/owners.

With final aggregate of 824 source files
6f9cd9e2ad8213c5ea69dbdc675b68105a1272e9b72572cb5c8e024da3ec99a1,
debug/release each had 120 suites / 1,241 cases / 92,352 assertions, 0 failures.
Both profiles' prepare-dependencies/test/demo-build/text-editor-ime-probe,
SDK/theme/C ABI verification, C/Ada shared smoke, systray test/acceptance build, and
control-cleanup-failure-probe all succeeded. Guiyom source and Clair/Cim inputs matched
before and after verification. Receipt/logs are retained in build/tmp/xcb-sync/final/.
The maintained reproducer is the new Tests.Display_XCB scenario and test-owned C counter fixture.
Normative lifetime/submission contracts are in [Runtime Model](../architecture/runtime-model.md#xcb-repaint-synchronization).

This tail regression does not substitute for native display/WM resize acceptance or full connection recovery runs.
Creation/recovery initialization and omission of ack for an invalid frame were source-reviewed.
This does not mean all CPU work is complete or GPU HOLD is lifted. Next is a narrow investigation for simple,
measurable waste in actual XCB copy/buffer/duplicate-query/synchronization paths.

### RO-02a follow-up: copy and empty-flush audit

Final implementation commit is a33909f. Then inspected Resource_Pool.snapshot_present_frame,
Renderer.Skia.get_pixels, and XCB put_image_chunks. This path uses existing
slot Pixmap address and small metadata, with no additional Guiyom-side frame copy/heap
allocation. Generation/configuration/extent checks and present lease are
stale-frame rejection contracts; do not remove them as duplicates.

Compared 0 and 100,000 empty xcb_flush calls in owned Xvfb/client across 3 fresh processes each,
alternating order. All processes had identical 2 writev calls and 1 stdout write,
with no observed extra syscalls due to repetition. Loop time under tracing was
about 0.709–0.711ms, but is not used as evidence of general application latency improvement.
Small startup receive/poll differences are separate; internal XCB transfer copies were not measured.
Thus do not add state/branching to avoid empty flush. Every client exited 0 normally,
and owned Xvfb was reaped. Raw data and source/runner are retained in build/tmp/xcb-empty-flush/.
This follow-up is a narrow negative result without production changes, not a decision to close all CPU optimization.

### RO-02b WM atom startup batching (validated)

The follow-up scope audit confirmed get_geometry verifies actual initial size at native Window creation,
while modal property/map-state queries are necessary boundaries for Show policy and WM-owned state.
Skia resize is a no-op at the same size; storage is recreated only when each frame slot is actually reused.
end_frame Pixmap reset prevents exposure of previous descriptors upon failure.
PutImage stride/rows-per-chunk are already calculated outside the loop. Retain these paths.

Confirmed startup waste is serial request→reply processing of the independent 13/15 InternAtom requests
in initialize_wm_atoms. Use fixed enum/name tables and cookie/result arrays to
submit requests first, collect replies in order, then publish only complete results to existing fields.
The two atoms unsupported without SYNC remain 0. Reuse existing receive/free/error handling;
on failure, leave remaining replies with existing connection startup rollback owner.
Do not add a cache/global state/worker/drain or retry owner.

First added regressions checking actual native names, SYNC supported/unsupported, and result-state preservation
on a disconnected test-owned connection; confirmed pass before change. In the temporary C component's
3 process × 128 fresh connection comparison, the 15-atom warm median was serial 72.7–101.0µs,
batch 15.0–15.4µs. Separate truss showed writev decreasing from 4096→2304, by 14×128 calls.
That trace includes identical untimed GetAtomName verification and connection setup.
Actual Ada initialize_wm_atoms was also compared in 5 release processes × 128 fixture connections.
In each connection, first initialize the 15 SYNC-supported atoms, then the
13 unsupported atoms in the same connection. The 15-atom warm median was 76.1–104.3µs→11.5–15.9µs;
13 atoms were 65.6–89.8µs→10.0–14.4µs. Timing includes only the actual initialization function,
excluding setup/native-name verification/deliberate disconnection/cleanup. First reply failure on a pre-disconnected connection
is an actual regression; prevention of partial publication after intermediate reply failure was source-reviewed.
With final aggregate of 824 source files
0c104a8df96d3dbcea5ade53ca9d83a884b025ab78de9f836cdc8393d97b2946,
debug/release each had 120 suites / 1,242 cases / 92,353 assertions, 0 failures.
All 12 canonical tasks as in RO-02a passed; Guiyom/Clair/Cim inputs matched
before and after verification. Release measurement was repeated 5 times at final source; values are recorded above.
Receipt and raw-data hashes are in build/tmp/xcb-atom-batch/final/validation-receipt.json.
Maintained Tester WM_Atom_Observations provides the same native-name/failure oracle and actual
initialization interval in seconds, enabling the same boundary in subsequent comparisons.
No persistent cache/owner beyond fixed local arrays; at most15 uncollected native replies.
This is not new evidence of a native RAM/RSS byte bound or preservation of compound startup-cleanup failure. Do not extend startup results to frame FPS or entire application startup latency.
Raw data/runner are retained in build/tmp/xcb-atom-batch/.

This XCB-priority pass adopted SYNC duplicate removal and atom startup batching,
rejected maximum PutImage merging and empty-flush avoidance, and retained frame pointer/slot lifetime,
WM state checks, same-size reuse, and mandatory descriptor initialization.
There is no measured evidence to justify further small changes in reviewed paths, so close this pass.
Do not preemptively introduce a new transfer protocol/cache. Physical WM resize/presentation checks,
separate Font/IME and Wayland follow-ups, and overall CPU exit review remain incomplete; GPU is HOLD.

## RO-02. Profile-Guided Software Optimization

Status: **Approved / RO-02a/b X11(XCB) bounded pass verified. Font/IME and Wayland are separate follow-ups.**

Address major measured costs one small slice at a time. Candidates for review include
unnecessary layout/shaping/snapshot/full repaint, excessive pixel copy/conversion,
allocation churn, offscreen work, lock waits, and unnecessary wakeups.
Do not implement merely because something is a candidate. Introduce damage/partial redraw, caching, buffer reuse,
and visible-range processing only when measured benefit and compatibility with current invalidation/lifetime contracts
are proven. Do not create mechanisms duplicating existing Text Editor viewport and font-cache owners.

Close each slice by cause → change → matching-condition before/after measurement → correctness/regression review.
Caches must specify key/invalidation, owner, retention/eviction, and pressure failure.
Reuse ignoring scale/theme/resource revision, displaying stale snapshots, unbounded caches,
and batching that increases input latency are prohibited.

### CPU Exit Gate Before GPU Implementation

- Confirm actual improvement in matching-condition before/after comparisons of fixed representative CPU workloads,
  explaining regressions in other workloads and memory trade-offs. No separate absolute numerical threshold is required.
- Major costs and remaining bottlenecks are explained by profiling; operation without GPU is acceptable.
- Pass full correctness and applicable native visual/input verification.
- Explain retention during long-duration operation, pressure, resize, and teardown, verifying
  bounds/reclamation paths. Distinguish allocator high-water mark from live ownership.
- Keep forced-software benchmarks and regression gates reproducible.
- Do not hide unresolved CPU defects or unexplained performance/memory regressions behind GPU gains. If the gate cannot be passed,
  present the causes and proposed scope/target adjustments to the user, deferring GPU implementation.

Exit gate: CPU exit review approval. Do not skip this stage merely because FPS increased
or GPU design is ready.

## RO-03. GPU and Presentation Contract Study

Status: **HOLD — do not commence before RO-01/RO-02 software verification and exit review approval.**

Investigate current pinned Skia public APIs and maintenance/build/platform requirements to select Ganesh/Graphite
and the applicable native API. Availability of library features, cross-build success,
and actual native support are distinct evidence. Selection is based on small actual workloads and backend combinations;
unsupported combinations retain the CPU path.

Compare the following two paths between Renderer and Display.

- GPU native presentation: may avoid host readback, but requires native surface,
  device/context compatibility, format/color/alpha, ownership transfer, and completion synchronization.
- GPU render → CPU readback → existing presentation: even if feasible as a transitional path, account for readback,
  copy, CPU wait, extra buffers, and latency together. Without evidence of improvement over CPU,
  do not declare success for the accelerated path.

Do not promise zero-copy for all backends. Compare output correctness, end-to-end latency,
memory peak, and maintenance cost together.

Minimum contract review items:

- Preserve existing Graphics Provider/Renderer Factory/Display and Rendering Profile roles;
  choose capability without breaking exact Provider binding or resource-family compatibility
- Execution owner of device/context, Surface/target, command submission, and GPU completion;
  native thread/host-loop constraints and resource borrowing/transfer/final release points
- Finite bounds on in-flight work/fences/retired resources, cancellation, and bounded teardown
- Separate budget scope of host raster and GPU allocations and dual-residency peak:
  do not represent all GPU memory as accounted for by existing CPU raster reservations
- Resize/scale/theme changes, target-generation fencing, stale rejection of late completion
- Method of retaining resources through GPU completion; do not equate CPU submission completion with
  end of GPU usage or arbitrarily remove existing execution guards of shared paragraphs
- If a new contract is necessary, first examine minimal expansion of existing owner/handoff, updating applicable normative owner.
  Demonstrate why a new common abstraction is necessary and the minimum irreducible scope

Exit gate: design approval for selection rationale, support scope, ownership/synchronization, resource bounds,
fallback classification, and validation plan. This does not automatically become implementation approval.

## RO-04. Opt-In GPU Slice and Safe Recovery

Status: **HOLD — software completion prerequisite, RO-03, and explicit implementation approval required.**

Initially implement as an explicit opt-in capability only in combinations selected for verification.
Software remains the default verified path, and forced-software selection must bypass GPU initialization.
Separately verify environments without GPU and validity of software-only build/runtime.
Configuration names or public API shape are set in RO-03; this document does not reserve them.

### Fallback Eligibility and Recovery

GPU absence, unverified API/driver combinations, absent compatible capability, explicit native
initialization failure, and device/Surface loss are candidate external failures. Actual fallback is permitted
only when valid state of the relevant owner and CPU resource budget are secured.

Do not swallow `Program_Error`, incorrect generation/resource identity, invariant/ownership violations,
memory corruption, or unclassified exceptions as ordinary GPU failures.
Distinguish allocation exhaustion/`Storage_Error` from capability absence. Determine separately
whether a valid allocation failure is recoverable by software fallback;
if additional CPU allocations worsen the budget, terminate with controlled failure.

Runtime fallback requires the following evidence.

1. Stop GPU admission of the narrow failure domain and retain cause and selection result in bounded diagnostics.
2. Establish completion/cancellation/isolation of existing in-flight work and resource ownership.
   Do not treat ambiguous release as success or free prematurely.
3. Prepare a CPU candidate satisfying exact Provider lease/resource-family constraints.
   Do not silently change a live Runtime Provider. If impossible under existing contracts, first specify
   required transition boundaries in RO-03 and select safe reinitialization or controlled failure.
4. Reconstruct a complete snapshot from latest logical state and publish only with new target provenance.
   GPU workers do not directly modify LCBS state.
5. Distinguish stale frame/completion from new resize/close by generation,
   preserving coherence of input/IME/selection/scroll state.

Do not retry GPU every frame after falling back to CPU. Define finite retry/cooldown or reinitialization
conditions limited to existing owners; new Window state and teardown must be able
to cancel stale retry. State failure explicitly if recovery is impossible.

Exit gate: complete verification of CPU/GPU visual/input semantic equivalence, device loss/initialization failure/pressure/
late completion/resize/teardown fault injection, native presentation, and CPU fallback.
Support determinations are limited to the actually verified OS/backend/device combinations.

## RO-05. GPU-Preferred Rollout and Permanent CPU Gates

Status: **HOLD — software completion prerequisite, RO-04 pass, and approval of default policy change required.**

Roll out GPU-preferred gradually starting with verified combinations. Initialization selection rationale and fallback cause
must be observable, and GPU-unsupported combinations start on the normal CPU-only path.
Before changing defaults, compare same-workload results of software-only, opt-in GPU, and GPU-preferred.
Retain a policy that can immediately revert to software.

Maintain the following independent permanent release/regression determinations.

- Forced-software correctness, performance/tail latency, memory/retention, and long-duration stress
- GPU correctness, native presentation, synchronization/device-loss, and resource pressure
- Software fallback after GPU absence/rejection/initialization failure and runtime loss
- Light/Dark, 4K/2x, fractional scale, IME, large documents/lists, multiple Windows/Sessions
- Apply CPU gates even to shared-code changes; do not offset CPU failures with GPU results

Record changes to comparison workloads or existing resource bounds as explicit decisions after reviewing rationale and evidence.
Synthetic pass results in CI/automated environments do not substitute for physical desktop/driver acceptance.
Distinguish native verification requiring permissions as operator evidence; do not bypass security boundaries.

## Completion and Scope Review

After establishing the RO-01 baseline, proceed with narrow RO-02 XCB backend improvements. Each package's
checkpoint records change scope, matching-source evidence, unverified combinations, and exact resume point.
Move actual surviving contracts to the applicable architecture/API/build/testing owner;
after completion, this roadmap follows repository cleanup policy.

Currently excluded/deferred scope is general-purpose GPU framework, separate plugin infrastructure, speculative API selection,
global rendering state, and cache additions without evidence. Do not mark existing raster budget deferred
native gates as completed by this work or reactivate them arbitrarily.
