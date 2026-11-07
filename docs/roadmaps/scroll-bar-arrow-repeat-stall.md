# Scroll Bar Arrow Repeat Stall Investigation Roadmap

## Purpose

This roadmap owns the intermittent native timing defect observed after SB-06
press-and-hold repeat became functionally usable.

The provisional bug name is **Scroll Bar Arrow Repeat Stall**.

The observed behavior is narrow and user-visible:

- holding an endpoint arrow performs the intended immediate line step;
- after the intended initial pause, line stepping normally continues at an apparently
  steady rate;
- during repeated manual holds, a rare mid-stream hesitation can occur even though the
  pointer remains held on the same arrow;
- after the hesitation, repeat continues normally;
- the symptom is intermittent rather than reliably reproducible by a single manual
  hold.

The **final objective of this roadmap is the root-cause, principled, durable elimination
of that intermittent stall** while preserving the accepted Scroll_Bar interaction,
ownership, failure, and DCTR/LCBS/EBRA contracts.

This roadmap is not satisfied by hiding the symptom, weakening timing assertions,
adding compensating retries, adding arbitrary sleeps, replaying missed work without a
proven contract, or tuning constants until the problem is merely harder to notice.

## Roadmap Evolution Contract

The **final objective above is fixed for the lifetime of this roadmap**. Investigation
results may broaden or narrow the understood fault domain, but they must not redefine,
weaken, substitute, or prematurely declare completion of that objective. The roadmap
closes only when the intermittent stall has been traced to its actual cause and resolved
by a principled, durable correction with the required evidence.

Everything below that fixed objective is a living investigation plan. As work proceeds,
update this roadmap from evidence rather than from speculation:

- revise the current checkpoint after every meaningful measurement or hypothesis cycle;
- add, refine, reorder, or remove investigative steps when evidence justifies it;
- record rejected hypotheses clearly so later work does not rediscover them as if new;
- record newly discovered constraints, boundaries, or required validation when they are
  demonstrated;
- do not preserve an obsolete planned step merely because it was written earlier;
- do not add a concrete production remedy until root-cause evidence is strong enough to
  justify Phase E; and
- before each commit in this investigation, leave this roadmap with the current state,
  completed evidence, unresolved questions, validation status, and exact resume point.

Thus, the destination is immutable while the route is deliberately expected to evolve.
A future conversation must be able to resume from repository state and this roadmap
without relying on unwritten reasoning from prior chats.

## Project Mandates For This Investigation

The following requirements apply throughout every investigation and repair phase:

- Always consider performance, safety, reliability, and maintainability under
  large-scale, long-running, and extreme operating conditions.
- Follow the minimum-design principle and the repository failure model.
- This project is still in development; API backward compatibility is **not** a
  requirement and must not block a correct internal redesign.
- Prefer the orthodox, principled solution over a temporary workaround. If evidence
  reveals a structural defect, solve it structurally.
- Refactoring is permitted when needed to remove the demonstrated root cause cleanly.
- DCTR/LCBS/EBRA architecture and ownership boundaries must be considered explicitly in both
  investigation and final repair.

These mandates do not authorize speculative redesign. They constrain how evidence is
collected, how hypotheses are evaluated, and how the eventual root-cause repair is
chosen.

## Governing Rule: Investigation Before Remedy

No concrete remediation is selected in advance.

Do **not** encode a presumed root cause or preferred implementation into this roadmap.
The work proceeds empirically:

1. make the symptom observable without requiring a human to repeatedly hold the mouse;
2. establish measurements and reproducibility sufficient to distinguish normal timing
   variation from the reported stall;
3. form one bounded hypothesis from evidence;
4. design the smallest test or instrumentation change that can falsify or support that
   hypothesis;
5. record the result;
6. discard disproved hypotheses rather than preserving them in production design;
7. repeat until the causative mechanism is demonstrated with enough confidence to
   justify a structural correction;
8. only then design and implement the minimum principled fix;
9. verify that the fix removes the demonstrated cause, not merely the current visible
   manifestation.

Each investigation cycle must leave a durable checkpoint in this file: observation,
measurement method, hypothesis, falsification criterion, result, and exact next
question. A new conversation must be able to resume from repository state and this
record without reconstructing unwritten reasoning.

## Non-Negotiable Constraints

- Preserve the large-scale/long-running/extreme-environment requirements for
  performance, safety, reliability, and maintainability.
- Follow the repository failure model and minimum-sufficient-design rule.
- Development-stage API compatibility is not a reason to preserve a flawed internal
  structure.
- Prefer a structural correction when evidence demonstrates a structural defect.
- Do not introduce a workaround solely to smooth the visible animation.
- Do not add per-Scroll_Bar tasks, timers, queues, registries, caches, or global mutable
  timing state without evidence that the existing ownership model itself is the root
  cause and that such a design is the minimum correct replacement.
- Do not weaken the accepted immediate-step, initial-delay, repeat, endpoint, release,
  track-page, thumb-drag, capture, or lifecycle semantics merely to make timing tests
  pass.
- DCTR remains transport-only, LCBS remains the logical interaction/ownership authority,
  and EBRA remains execution/rendering infrastructure without semantic timing authority,
  unless investigation proves that an existing boundary is itself structurally wrong.
- Never turn scheduler or backend nondeterminism into an excuse for an unbounded or
  flaky test. Separate deterministic contract tests from real-time measurement tests.

## Investigation Method

The roadmap deliberately defines **how to investigate**, not **what the fix will be**.

### Phase A — Automated Observation

Replace repeated human observation with automated execution and measurement.

The test harness must be capable of exercising long arrow holds repeatedly and
recording enough timing/state evidence to determine whether a hesitation occurred.
Manual testing remains useful only as final experiential confirmation; it must not be
required for routine reproduction or diagnosis.

The first checkpoint is complete only when the repository can answer, from an
automated run:

- how many repeat actions occurred;
- the monotonic time of each relevant repeat action or equivalent bounded event;
- the distribution of intervals relevant to the visible cadence;
- whether outlier pauses occurred;
- whether the run stayed within the intended interaction state throughout the sample.

The measurement mechanism itself must have bounded overhead and must not materially
change the scheduling behavior it is trying to observe.

### Phase B — Baseline Characterization

Run the automated observation across enough iterations and relevant build/runtime
conditions to establish a baseline.

Do not label an interval as a bug merely because it is not exactly the nominal repeat
period. Establish an evidence-backed definition of the reported hesitation that
separates expected quantization/scheduling variation from a perceptible anomalous
pause.

Record both successful and anomalous runs. Preserve raw-enough evidence to compare
later investigation cycles without relying on memory.

### Phase C — Hypothesis Cycles

After baseline evidence exists, investigate one hypothesis at a time.

For every hypothesis, record:

- the evidence that motivated it;
- the exact layer/boundary it concerns;
- the observation that would support it;
- the observation that would falsify it;
- the smallest instrumentation or controlled test needed;
- the result;
- whether the hypothesis is retained, narrowed, or rejected.

Do not accumulate speculative fixes. A hypothesis may justify additional measurement,
but production behavior changes wait until a causative mechanism is demonstrated.

Investigation may cross Scroll_Bar, Widget, Window, Session, event delivery, backend,
or operating-system scheduling boundaries as evidence requires. Scope follows the
measured cause rather than an assumed ownership layer.

### Phase D — Root-Cause Proof

Before changing production behavior, obtain a causal explanation that accounts for:

- why normal holds are usually smooth;
- why the stall is intermittent;
- why it occurs at the observed frequency/range;
- why repeat resumes afterward;
- which state/timing boundary actually introduces the anomalous delay;
- why the existing deterministic tests did not expose it.

A correlation alone is not enough if competing explanations remain plausible.

### Phase E — Principled Repair

Only after Phase D may the roadmap adopt a concrete solution.

At that point, update this roadmap **before implementation** with:

- the demonstrated root cause;
- the minimum structural correction;
- ownership and failure-model implications;
- DCTR/LCBS/EBRA implications;
- performance and long-run implications;
- regression strategy;
- rollback/failure behavior if applicable.

The fix must remove the demonstrated cause. Do not merely reduce the probability of
the visible pause unless the underlying platform contract proves that elimination is
impossible and the remaining bound is explicitly justified.

### Phase F — Closure

Closure requires evidence that the principled repair survives both deterministic and
real-time validation.

At minimum:

- the original automated reproducer/measurement no longer exhibits the demonstrated
  defect over a materially stronger sample than the pre-fix baseline;
- deterministic timing/state tests still prove the accepted Scroll_Bar semantic
  contract;
- long-run repeat/lifecycle/ownership tests show bounded resource and reference
  behavior;
- debug/release warning-as-error builds and relevant repository gates pass;
- relevant native backends are checked when the root cause crosses backend/runtime
  boundaries;
- a final human native hold check confirms that the repaired behavior is perceptually
  smooth, but human repetition is not part of the ongoing test burden;
- documentation records the root cause and surviving contract rather than obsolete
  investigation guesses.

## Current Checkpoint — 2026-09-20

### Phase A Result — Automated Observation Is Working

A dedicated real-time observation harness now exists in the work tree:

- `guiyom_scroll_bar_repeat_cadence.gpr`
- `tests/stress/tests-scroll_bar_repeat_cadence.*`
- `rake scroll-bar-repeat-cadence[-build]`

The harness uses the reference Runtime plus the real Clair Event Loop,
`Session.Event_Source`, Session temporal-pulse task, Window capture path, and production
Scroll_Bar repeat logic. It performs repeated synthetic held-arrow cycles without human
input. A test-only root observer records `Ada.Real_Time.Clock` synchronously from Scroll
offset notifications into fixed-capacity caller-owned storage. Measurement work is O(1)
per semantic offset change, allocates no per-sample storage, and does not modify
production timing behavior.

The existing forced-deadline contract tests remain separate; this harness measures real
elapsed cadence and therefore covers the gap that those deterministic tests
intentionally do not.

### Phase B Initial Baseline

Two independent 40-cycle / 1.5-second-per-hold runs reproduced the reported class of
hesitation automatically.

Debug baseline:

- 836 sustained-repeat intervals;
- mean 50.199 ms, p50 51.852 ms, p95 60.503 ms, p99 67.956 ms;
- maximum sustained interval 110.359 ms;
- distribution: 788 <=60 ms, 41 in 60-75 ms, 5 in 75-100 ms,
  2 in 100-150 ms, 0 >150 ms;
- first-repeat delay mean 411.760 ms, range 401.602-482.558 ms.

Release baseline:

- 818 sustained-repeat intervals;
- mean 51.629 ms, p50 51.739 ms, p95 64.222 ms, p99 118.918 ms;
- maximum sustained interval 243.775 ms;
- distribution: 738 <=60 ms, 63 in 60-75 ms, 7 in 75-100 ms,
  4 in 100-150 ms, 6 >150 ms;
- first-repeat delay mean 408.698 ms, range 400.749-417.832 ms.

The release run contained multiple individual holds with maximum sustained gaps between
110 ms and 244 ms, followed by normal cadence. That matches the defining native
symptom closely enough to remove repeated human holding from routine diagnosis.

The current **investigation band** for the next diagnostic cycle is a sustained action
gap above 100 ms. This is not yet a normative UX failure threshold; it is only a
convenient separator because both profiles show a dense ordinary population below
roughly 75 ms and a sparse, clearly separated tail above 100 ms.

### Hypothesis H1 — Host Event-Loop Service Gap

Evidence motivating H1:

- the semantic state remains held and repeat resumes after the anomalous interval;
- the same logical repeat path can produce both ordinary and long gaps;
- the reference Runtime reproduces the symptom, so a native display backend is not
  required for reproduction;
- current action timestamps alone cannot distinguish an upstream Event Loop/process
  service gap from a timely UI opportunity that Scroll_Bar/Session fails to convert
  into an action.

H1 states: **a >100 ms Scroll_Bar action gap coincides with a comparable service gap on
the owning Clair Event Loop, rather than occurring while the Event Loop continues to
dispatch independent work normally.**

Falsification/support method:

- add one bounded test-only heartbeat timer to the same Event Loop during each measured
  hold;
- timestamp its callbacks independently of Scroll_Bar/Session;
- for every action gap in the investigation band, report the largest overlapping
  heartbeat gap;
- if heartbeat callbacks continue at their ordinary cadence through an action stall,
  H1 is falsified and the fault domain moves inward toward Session temporal delivery or
  Scroll_Bar repeat handling;
- if the heartbeat itself has a comparable gap spanning the action stall, H1 is
  supported and the next cycle must distinguish Event Loop internals from host task/OS
  scheduling.

The heartbeat is diagnostic only. Do not change production scheduling or timing
constants during H1.

### H1 Result — Supported, Fault Domain Moves Upstream

The bounded 10 ms heartbeat was added to the same Clair Event Loop and the 40-cycle
debug/release runs were repeated.

Debug H1 run:

- 839 sustained Scroll_Bar intervals, max action gap 115.092 ms;
- one action gap exceeded 100 ms;
- that gap overlapped an 85.022 ms Event Loop heartbeat gap;
- heartbeat global maximum was 98.092 ms.

Release H1 run:

- 835 sustained Scroll_Bar intervals, max action gap 260.809 ms;
- two action gaps exceeded 100 ms;
- 107.523 ms action gap overlapped an 82.106 ms heartbeat gap;
- 260.809 ms action gap overlapped a 223.978 ms heartbeat gap;
- heartbeat global maximum was 223.978 ms.

Across both H1 runs, every >100 ms action gap coincided with an Event Loop heartbeat
gap above 50 ms, and none occurred while the independent Event Loop heartbeat stayed
below 30 ms. This supports H1 and makes a Scroll_Bar-only skipped-deadline explanation
substantially less plausible for the reproduced stalls.

H1 does **not** yet prove whether the Event Loop owner thread is delayed by Clair/Event
Loop work, by another callback, by Guiyom Session work, or by host/OS task scheduling.
No production fix follows from H1 alone.

### Hypothesis H2 — Event Loop Owner Stall vs Process/Task Scheduling Stall

H2 asks whether the long Event Loop heartbeat gaps reflect a stall of the Event Loop
owner thread specifically, or a broader scheduling delay that also affects an
independent Ada task.

Falsification/support method:

- add one bounded independent Ada task heartbeat using the same monotonic clock but no
  Clair Event Loop, Session, Window, or Scroll_Bar path;
- start/stop it around each measured hold and store timestamps in fixed-capacity
  caller-owned memory;
- for each >100 ms action gap, compare the overlapping same-Event-Loop heartbeat gap
  with the largest overlapping independent-task heartbeat gap;
- if the independent task continues at ordinary cadence while the Event Loop heartbeat
  stalls, narrow the fault domain to the Event Loop owner/callback path;
- if both heartbeats stall comparably, retain a broader host/process scheduling
  explanation and design the next hypothesis to distinguish runtime task scheduling
  from external host load.

The independent heartbeat is diagnostic only and must not alter production timing
behavior.

### H2 Result — Broader Than the Event Loop Owner

The independent Ada-task heartbeat was added with fixed-capacity storage and no Clair
Event Loop, Session, Window, or Scroll_Bar calls in its sampling path.

Debug H2 run produced no >100 ms action gap in that 40-cycle sample. Its maxima were
87.270 ms for Scroll_Bar actions, 40.562 ms for the Event Loop heartbeat, and
44.301 ms for the independent task heartbeat.

Release H2 run reproduced two investigation-band gaps in one hold:

- 266.119 ms action gap / 229.944 ms Event Loop heartbeat gap / 230.702 ms
  independent-task heartbeat gap;
- 132.672 ms action gap / 115.183 ms Event Loop heartbeat gap / 112.058 ms
  independent-task heartbeat gap.

The release run's global heartbeat maxima were 463.558 ms on the Event Loop and
462.295 ms on the independent Ada task. Both >100 ms action gaps overlapped
independent-task gaps above 50 ms; neither occurred while that task continued below
30 ms.

H2 therefore rejects an Event-Loop-owner-only explanation for the reproduced tail.
The measured pause can affect an unrelated Ada task at the same time. This narrows the
next question to a broader process/runtime/host scheduling domain, but it does not yet
show whether Guiyom workload induces that broad pause or whether the same pause exists
without Guiyom/Clair activity.

### Hypothesis H3 — Minimal Ada/Host Control

H3 states: **the rare long heartbeat gap can occur in a minimal process that performs
only monotonic Ada task delay/heartbeat recording, without an initialized Guiyom
Session, Clair Event Loop, Window, Scroll_Bar, renderer, or temporal pulse.**

Falsification/support method:

- add a bounded control mode to the existing cadence executable;
- in that mode, do not initialize Guiyom or Clair Event Loop state;
- run one independent heartbeat task for a duration comparable to the cadence sample
  and record the same interval distribution/maxima;
- if >100 ms gaps occur in the minimal control, H3 is supported and the automated
  Sonbal reproduction includes host/Ada-runtime scheduling noise independent of
  Guiyom; the next investigation must separate that environmental tail from the native
  user-observed defect before changing production code;
- if the minimal control remains tightly bounded while the Guiyom cadence run stalls,
  H3 is falsified and the next hypothesis must identify what Guiyom/Clair activity
  broadens scheduling delay across tasks.

The control must remain bounded and diagnostic. It must not add a production mechanism
or alter Scroll_Bar behavior.

### H3 Result — Supported; Sonbal Tail Is Environmental Evidence, Not Root-Cause Proof

The release H3 control ran the same 40 cycles / 1.5 seconds per cycle with only the
independent Ada heartbeat task active. It initialized no Guiyom Session, Window,
Scroll_Bar, temporal pulse, renderer, or Clair Event Loop.

Observed control distribution:

- 3,921 heartbeat intervals;
- mean 15.023 ms, p50 11.997 ms, p95 26.407 ms, p99 60.479 ms;
- maximum gap 286.078 ms;
- 3,770 intervals <=30 ms, 90 in 30-50 ms, 51 in 50-100 ms, and 10 >100 ms;
- individual control cycles also contained 171.974 ms, 250.795 ms, 282.162 ms,
  and 286.078 ms maxima.

H3 is therefore supported. The Sonbal execution environment can pause an unrelated Ada
task for the same order of magnitude as the automatically reproduced Scroll_Bar/Event
Loop stalls even when Guiyom and Clair runtime activity are absent.

This **does not dismiss the native Scroll_Bar symptom**. It changes the evidentiary
meaning of the current automated timing tail: a >100 ms stall observed under Sonbal is
not by itself evidence that `UI_Update_Tick`, Scroll_Bar repeat logic, Clair Event Loop,
or Guiyom workload caused that stall. The diagnostic harness remains valuable for
correlation and regression, but host scheduling noise must be separated from any
Guiyom-internal latency before production behavior is changed.

### Investigation Pivot — Exhaustive `UI_Update_Tick` Architecture Audit

The operator independently requested a complete audit of every `UI_Update_Tick`
producer, coalescing rule, queue/fallback path, Session consumer, Window fan-out path,
animation/repeat path, paint path, maintenance use, snapshot-recovery use, public ABI
exposure, and existing test/document contract.

This audit is the next evidence-gathering step. Its purpose is not to assume that
`UI_Update_Tick` caused the native hesitation. It must determine whether the current
multiplexed tick architecture contains a structural correctness, latency, or scaling
defect that can causally delay held-control repeat or otherwise violates the project's
large-scale/long-running/extreme-environment requirements.

The audit must specifically answer:

- which semantically independent obligations currently share `UI_Update_Tick`;
- which producers set Session visual-dirty state and which enqueue a tick directly;
- when coalescing preserves work and when it merely preserves a processing hint;
- whether temporal repeat can be delayed behind unrelated FIFO work or global Window
  fan-out in a way that is intrinsic to Guiyom rather than host scheduling noise;
- whether one held control causes work proportional to Session Window count, overlay
  count, or unrelated visual state;
- whether maintenance/recovery/bootstrap ticks can accidentally exercise semantic
  temporal work;
- whether external/public listeners can observe implementation scheduling events that
  should instead remain internal;
- whether DCTR/LCBS/EBRA authority is still correctly separated when one event represents
  visual dirtiness, timing opportunity, maintenance wakeup, and recovery retry;
- which existing tests prove these contracts and which important boundaries remain
  untested.

Only after that audit is recorded may the roadmap formulate the next production-facing
hypothesis or structural repair.

### `UI_Update_Tick` Exhaustive Audit Result

The production and test references to `UI_Update_Tick` have now been traced end to end.
The audit found that the name currently covers several independent responsibilities,
not one homogeneous frame event.

#### Producers and admission

- Window invalidation calls `request_visual_update`, which reaches Session `mark_dirty`.
  `mark_dirty` sets one Session-wide `is_visual_dirty` bit and, on the clean-to-dirty
  transition, attempts to append one `UI_Update_Tick` to the ordinary Session FIFO.
- Renderer handoff/cancel/retry paths and `Input_Reset` also reach the same `mark_dirty`
  path.
- `Temporal_Pulse_Task` wakes at approximately 16 ms intervals while armed and calls
  the same `mark_dirty`; animation and captured-control repeat therefore enter the
  visual-dirty admission path even when no Window paint is newly required.
- Session bootstrap appends a `UI_Update_Tick` directly without setting visual dirty.
- `request_maintenance_wakeup` also appends a `UI_Update_Tick` directly, even though
  maintenance itself is processed after every Session processing opportunity and does
  not require Window dispatch.
- Renderer replacement already demonstrates a different valid pattern: it can preserve
  visual ownership and request a signal-only opportunity without manufacturing a queued
  `UI_Update_Tick`.

The Session queue has capacity `MAX_EVENTS_PER_CYCLE * 4 = 256` with one lifecycle
reservation, so ordinary producers may occupy 255 entries. The queue is strict FIFO;
`UI_Update_Tick` receives no temporal priority or deadline-aware admission.

#### Coalescing and fallback

The queue itself does not coalesce ticks. Coalescing occurs only in the Session-wide
`is_visual_dirty` bit before the first visual tick is queued. Once that tick is accepted,
it may sit behind every older FIFO item. Session deliberately processes at most one
queued event per host Event Loop callback.

If the ordinary queue is already full, however, `mark_dirty` cannot append the tick. In
that case it preserves `visual_fallback_pending`; after one queued callback the Session
can give the signal-only visual fallback the next turn before another FIFO event.
Therefore the current latency policy is discontinuous: a visual/temporal request that
**successfully** enters a nearly full FIFO may wait behind hundreds of older events,
while the same request made after full saturation can be serviced after one queued
event plus one fallback turn. This is a structural scheduling property, not host jitter.

#### Session consumption

A queued `UI_Update_Tick` runs `process_frame_event`:

1. clear Session visual-dirty/fallback ownership;
2. retry pending snapshot recovery if `is_snapshot_pending`;
3. snapshot the complete Session Z order and dispatch the tick to every live Window.

The signal-only visual fallback constructs a synthetic `UI_Update_Tick` and performs the
same all-Window dispatch, except snapshot-recovery retry intentionally remains attached
to a queued tick.

Independent of event kind, the end of every Session processing opportunity also runs
bounded maintenance, Clipboard completions, terminal-failure observation, and control
publication. Consequently a maintenance wakeup needs a Session opportunity but does not
semantically require a Window-wide UI tick.

#### Window consumption

Every Window reached by the global tick performs, in order:

1. animation-subtree advancement when its private animation hint is active;
2. one captured-pointer temporal opportunity down its retained capture chain;
3. `on_paint`, which is cheap only when no paint obligation exists and otherwise may
   perform layout, tree drawing, overlay snapshotting, Render Batch construction and
   render submission;
4. ordinary root listener dispatch for `UI_Update_Tick`.

The pointer-overlay router itself ignores this non-pointer event, but root listeners do
not. `UI_Update_Tick` is part of the public Ada event enumeration and C ABI
(`GUIYOM_EVENT_UI_UPDATE_TICK`), and listener registration currently accepts it. Thus an
implementation scheduling event can invoke arbitrary application callback code on every
global tick.

Prior TS-05 evidence already established that one Session callback can spend substantial
time in `Session.dispatch_event -> Window dispatch -> on_paint ->
draw_visible_children` under extreme LCBS contention. The current temporal design puts
held-control repeat behind that same globally serialized execution path.

#### ScrollBar temporal semantics

ScrollBar owns a monotonic 400 ms initial deadline and 50 ms repeat deadline, but it has
no deadline-aware Session scheduling capability. It can only ask the root for a bounded
**pulse span**. The Session pulse task samples at approximately 16 ms and requests generic
visual ticks. The Window then invokes the captured ScrollBar, which checks whether its
private deadline is due.

This has four important consequences:

- normal repeat cadence is quantized by a generic 16 ms visual opportunity rather than
  scheduled at the 50 ms semantic deadline;
- one held control can cause approximately frame-rate global Window fan-out even though
  only one capture chain owns the repeat action;
- unrelated older FIFO events and unrelated Window work can delay the semantic repeat
  opportunity; and
- every repeat renewal synchronously rendezvous-calls the Session pulse task while the
  caller holds the Session temporal-pulse mutex, so pulse-task scheduling latency can
  also become caller latency even though the task owns no GUI authority.

Animation and auto-repeat do not have identical timing semantics. Expander animation
computes presentation from elapsed monotonic time and can tolerate dropped frames by
advancing to the correct elapsed state. ScrollBar repeat represents discrete semantic
actions; a missed processing opportunity is intentionally coalesced rather than replayed,
so an upstream delay is directly visible as a pause in action cadence. Sharing one
untargeted frame-like pulse therefore gives the two workloads different failure
manifestations.

#### Ownership and DCTR/LCBS/EBRA findings

- LCBS still owns Widget/Scroll logical mutation, and the background pulse task does not
  directly mutate Widget state. That part of the existing authority boundary is sound.
- DCTR's bounded Session FIFO is being used both for externally observed/native event
  transport and for several internal scheduling hints. Durable visual/maintenance state
  generally survives queue failure, but the transport order becomes an accidental timing
  policy for control repeat.
- EBRA remains downstream of immutable Render Batches, but one global UI tick can force
  unrelated LCBS Window dispatch and render-snapshot work before another Window's semantic
  repeat action. This couples semantic latency to unrelated presentation cost.
- The all-Window fan-out is O(live Windows) per pulse; with `MAX_WINDOW_HANDLES = 1024`,
  one held control can make temporal overhead proportional to the complete Session Window
  population. This violates the desired locality for large/extreme scale even though the
  bound is finite.

The audit therefore identifies a genuine structural defect independently of the noisy
Sonbal real-time measurements: **captured-control repeat is using a global visual/FIFO
processing mechanism whose latency and cost are governed by unrelated queue and Window
work rather than by the control's semantic deadline and owner.**

This finding does not yet prescribe the replacement architecture. It is sufficient to
justify a falsifiable causal test before Phase E design.

### Hypothesis H4 — FIFO Burial And Global Tick Coupling

H4 states: **with a held ScrollBar deadline already due, an otherwise unrelated backlog
that precedes a successfully queued `UI_Update_Tick` delays the repeat action in direct
proportion to FIFO depth; if the visual enqueue instead fails at full saturation, the
existing fallback services the same repeat much earlier.**

The deterministic test must use the real Session/Window capture path and production
ScrollBar deadline logic, but no wall-clock scheduler assumptions:

- prepare a held ScrollBar and force its private repeat deadline due;
- enqueue a known bounded number of unrelated FIFO events, then request a normal visual
  update while capacity still exists;
- prove that each older event consumes one Session opportunity and the ScrollBar does not
  move until the tail `UI_Update_Tick` is reached;
- repeat with ordinary admission fully saturated so `mark_dirty` takes the signal-only
  visual fallback path;
- prove that fallback fairness services the due repeat after one queued turn rather than
  after the saturated FIFO depth;
- preserve all queue contents and existing fairness/lifecycle invariants.

If this test passes with the described latency inversion, H4 is supported and the
roadmap may enter Phase D/E for this demonstrated Guiyom-internal defect. If it does not,
the audit finding must be narrowed before any production redesign.

### H4 Result — Supported; Root-Cause Defect Proven

The deterministic H4 regression passes in both debug and release with the current
production scheduling path. It removes OS/task timing from the question and proves the
latency inversion directly:

- with 32 unrelated ordinary FIFO events already queued, a visual request that still
  has capacity successfully appends its `UI_Update_Tick` at the tail;
- the already-due held ScrollBar repeat remains unchanged through all 32 older Session
  processing opportunities and executes only on opportunity 33;
- with ordinary admission fully saturated, the same visual request cannot append the
  tick and instead retains `visual_fallback_pending`;
- fallback fairness gives one older FIFO event its turn and executes the already-due
  repeat on opportunity 2, while unrelated FIFO contents remain present.

Thus a *less saturated* queue can impose dramatically worse repeat latency than a full
queue. The result follows entirely from Session admission/fairness policy and is
independent of wall-clock jitter. H4 is supported.

### Phase D Root-Cause Proof

The demonstrated Guiyom-internal root defect is the use of the generic global visual
tick path as timing authority for a discrete captured-control action.

The current chain is:

`ScrollBar deadline` -> Session pulse task -> `mark_dirty` -> ordinary FIFO or fallback
-> global `UI_Update_Tick` -> all-Window fan-out -> captured chain -> ScrollBar action
-> visual invalidation -> generic visual scheduling.

This architecture explains the required observations:

- normal holds are usually smooth because a lightly loaded FIFO and cheap Window fan-out
  provide opportunities near the requested cadence;
- stalls are intermittent because unrelated FIFO depth, all-Window LCBS/presentation cost,
  host scheduling and renderer work vary independently of the ScrollBar deadline;
- repeat resumes because ScrollBar ownership/deadline state is preserved and the next
  eventual global processing opportunity reaches the capture chain;
- the existing deterministic repeat tests did not expose the defect because they forced
  deadlines and directly injected temporal ticks without placing the tick behind
  unrelated Session FIFO work;
- H4 proves that the FIFO/fallback policy alone can delay an already-due repeat by an
  arbitrary bounded queue depth and that saturation paradoxically improves latency;
- the audit independently proves O(live Windows) temporal fan-out and coupling to
  unrelated paint/listener work.

The Sonbal H3 result remains relevant: real-time outliers in that environment cannot be
used to assign every observed native pause to Guiyom. H4 supplies the missing causal
proof for a distinct structural Guiyom defect that is capable of producing visible
repeat stalls under legitimate load.

### Phase E Selected Structural Correction

The minimum principled repair is to stop using `UI_Update_Tick` and ordinary visual
FIFO ordering as the execution authority for captured-control timing. The correction
must preserve the existing Session execution boundary and LCBS ownership rather than
moving Widget mutation into a timer task.

The selected design constraints are:

1. **Targeted one-shot temporal deadlines.** A Window requests a Session temporal
   opportunity for its own `Window_Identity` and a monotonic delay/deadline. The
   Session owns one bounded scheduler task, not one task/timer per Widget. Requests for
   the same Window coalesce to the earliest outstanding deadline.
2. **No GUI authority in the scheduler.** The scheduler stores only bounded identity/
   deadline values. When a deadline becomes due it publishes Session-local pending work
   and wakes the existing Session processing source; it never touches Window/Widget/
   Scroll state.
3. **Targeted Session dispatch.** A due temporal opportunity acquires the existing
   Window Registry call lease for exactly that identity and invokes a private Window
   temporal callback. It does not take a Z-order snapshot, visit unrelated Windows,
   call public event listeners, or paint unrelated state.
4. **Deadline renewal by the logical owner.** ScrollBar keeps the accepted 400 ms initial
   and 50 ms repeat semantics and rearms the next exact semantic deadline only while
   capture/region/range ownership remains valid. Expander animation rearms frame
   opportunities while elapsed-time animation remains active. Sharing the Session
   scheduler does not require sharing their timing semantics.
5. **Bounded FIFO-independent fairness.** Due temporal work is Session-local pending
   state, not an ordinary queue item. Under FIFO pressure it receives a bounded
   processing turn without waiting behind the complete queue, while FIFO input also
   retains bounded progress. No catch-up burst is introduced.
6. **Visible progress must not re-enter FIFO burial.** A repeat action that invalidates
   its Window must not make presentation wait behind the same ordinary event backlog
   just removed from semantic timing. Window visual obligations therefore need the same
   owner-state/signal model rather than successful tail insertion of a global
   `UI_Update_Tick`; Window paint remains LCBS-owned and renderer handoff remains EBRA.
7. **Remove accidental global work from the repeat path.** One held ScrollBar must have
   O(1) Window-targeted scheduling/dispatch cost with respect to unrelated live Window
   count. Fixed Session bookkeeping may use the existing `MAX_WINDOW_HANDLES` bound,
   but no per-frame all-Window LCBS traversal is permitted for one control.
8. **Retire implementation scheduling from the public event path.** Once all remaining
   internal users are migrated or given their own owner state, `UI_Update_Tick` must no
   longer be observable as an ordinary Ada/C Widget listener event. Bootstrap,
   maintenance and snapshot-recovery dependencies are migrated according to their
   actual owners rather than preserved merely to keep the generic tick alive.

Minimum-design choice: use the existing Session, Window Registry identity/generation
domain, fixed `MAX_WINDOW_HANDLES` bound, Queue/Wakeup source and Window LCBS boundary.
Do not add a public scheduler API, process-global state, per-Widget tasks, dynamic
timer registries, unbounded queues, or a second GUI authority.

### Phase E Implementation Order

Implement in evidence-preserving slices:

1. introduce the private targeted temporal Session/Window path and deterministic
   fairness tests while retaining old visual scheduling temporarily;
2. migrate ScrollBar repeat to exact one-shot targeted deadlines and prove H4 no longer
   delays semantic repeat behind FIFO depth;
3. migrate animation to the same targeted scheduler with elapsed-time semantics;
4. move Window visual obligations off ordinary FIFO-tail `UI_Update_Tick` admission so
   visible repeat progress cannot be re-buried;
5. migrate maintenance/snapshot/bootstrap uses according to their real owner contracts
   and remove public/internal `UI_Update_Tick` only after no semantic dependency
   remains;
6. run extreme-scale, lifecycle, fairness, debug/release and native acceptance gates.

Each slice must update this roadmap from measured results before the next structural
step. If a slice falsifies an assumption above, revise the route but keep the fixed
final objective.

### Phase E Slice 1 Result — Targeted Window Temporal Side Channel

Slice 1 is implemented and validated without migrating ScrollBar production scheduling.

The new private Session/Window path has these properties:

- Session stores already-due temporal work as one generation-bearing `Window_Identity`
  per fixed Window Registry slot; same-slot publication is bounded and coalesced;
- identity slot decoding remains owned by Window Registry rather than duplicating the
  identity bit layout in Session;
- due work is not appended to the ordinary event FIFO and is not represented by
  `UI_Update_Tick`;
- when FIFO work is also pending, Session alternates one FIFO turn with one targeted
  temporal turn, so neither side can consume the complete stream of host callbacks;
- an empty FIFO can dispatch one pending target directly from a signal-only processing
  opportunity;
- dispatch reacquires the existing generation/lifecycle-checked Window Registry call
  lease for exactly one Window and invokes a private temporal callback;
- the private callback advances only that Window's temporal subtree/capture path; it
  does not take a Session Z-order snapshot, visit unrelated Windows, invoke public
  Widget listeners, or paint merely because a temporal opportunity occurred;
- stale identities after Window retirement are consumed as harmless no-ops by Registry
  admission rather than redirected to a reused slot;
- Session finalization clears all pending targeted temporal state.

Deterministic coverage proves:

- with two older FIFO items present, the first Session opportunity preserves the
  targeted request while FIFO makes progress, and the second opportunity executes the
  target without consuming the next FIFO item;
- an armed but unrequested second Window remains unchanged, proving target locality;
- the targeted action may create a Window-local paint obligation but targeted temporal
  dispatch itself does not execute paint;
- admitted work for a Window retired before dispatch is discarded by generation-aware
  Registry admission and cannot dispatch through another Window;
- teardown clears an admitted target even if no later host opportunity is supplied.

This slice intentionally does **not** yet schedule monotonic deadlines and does not
change ScrollBar's current `request_temporal_pulse` production path. It establishes the
bounded execution side channel required by Slice 2.

### Slice 1 Validation

- Debug warning-as-error full `guiyom_tests.gpr` build passes.
- Release warning-as-error compilation passes for every changed Ada unit. Full release
  linking is currently unavailable because the local release Skia archives and release
  DRM callback object are absent; no third-party tree or generated Skia output was
  modified to work around that environment state.
- Full debug Xvfb executes 109 suites / 849 cases / 4,418 assertions.
  `Tests.Scroll_Contract` passes, including the new targeted temporal fairness/lifecycle
  scenario. The three failures are unrelated current environment/baseline cases:
  XCB native connection setup, Theme Button render geometry hardening, and native-size
  Thread_Stress.
- `rake verify-ada-sdk-interface` passes.
- `git diff --check` passes.

### Phase E Slice 2 Result — Absolute Targeted ScrollBar Deadlines

Slice 2 migrates captured ScrollBar repeat off the legacy frame-like pulse/global
`UI_Update_Tick` path.

#### Scheduler and ownership

- one lazy Session `Window_Temporal_Deadline_Task` owns scheduling only; no per-Widget
  task, timer, registry, dynamic queue, or process-global state was introduced;
- producers publish immutable full Window identity plus absolute `Ada.Real_Time.Time`
  into fixed protected storage and never rendezvous with the scheduler task;
- future deadlines are bounded to one second; a deadline already due bypasses the wait
  task and publishes directly into Slice 1 targeted Session state;
- same-identity requests preserve the earliest outstanding deadline;
- reused Window slots use modular generation ordering: newer generations supersede
  stale stored deadlines and late older generations are rejected;
- due-publication state is generation monotonic too, so a late old-generation task
  publication cannot overwrite already-pending work for a newer reused Window;
- finalization signals and joins the deadline task before clearing its fixed state.

#### ScrollBar migration

- the accepted immediate line/page action is unchanged;
- ScrollBar now publishes its own 400 ms initial and 50 ms steady **absolute semantic
  deadlines** through the Widget -> Window -> Session private path;
- the Session scheduler does not own or calculate ScrollBar cadence;
- a delayed deadline still executes at most one action; missed periods remain
  coalesced, not replayed;
- pointer re-entry republishes the current semantic deadline rather than starting a
  frame-like pulse;
- endpoint/thumb-stop, pointer departure, release, reset, disable, detach, and
  destruction stop renewal through the existing LCBS repeat state/lifecycle contracts;
- an early Window temporal callback performs no action and republishes the still-future
  deadline. This makes a stale earlier same-Window one-shot harmless if a rapid
  release/repress has already established a later current press deadline.

#### `UI_Update_Tick` separation

- global `UI_Update_Tick` no longer calls captured-pointer repeat;
- the private targeted callback now calls only the captured repeat chain and no longer
  advances animation;
- legacy `UI_Update_Tick` remains temporarily responsible only for animation/paint and
  its still-existing public listener behavior until later migration slices;
- one due ScrollBar action therefore no longer requires Session Z-order snapshotting,
  unrelated Window traversal, unrelated paint, or arbitrary application tick listeners.

#### Deterministic regression evidence

- a forced-due ScrollBar remains unchanged after a 32-item FIFO backlog and the
  following tail `UI_Update_Tick` are completely processed;
- the same due control action, published through targeted temporal state with another
  32-item backlog present, gives FIFO one bounded turn and executes on Session
  opportunity 2 while the remaining backlog stays queued;
- the real one-shot scheduler is exercised through a short absolute Window deadline;
  the test polls only for pending publication (not for an exact elapsed latency), then
  proves the same second-opportunity targeted execution under backlog;
- Window-slot reuse testing proves a newer generation admits its deadline while a late
  older-generation request for the same Registry slot is rejected;
- Session finalization before that future deadline joins the scheduler without waiting
  for the deadline or retaining Window authority;
- existing 10,000-repeat and lifecycle tests continue to prove one action per due
  opportunity, no catch-up burst, and bounded Widget/Scroll ownership.

#### Real-time observation after migration

The same automated cadence harness used for the pre-fix investigation was rerun for 40
held-arrow cycles (1.5 s each) through the migrated production scheduler:

- 841 sustained intervals;
- mean 49.991 ms, p50 49.997 ms, p95 53.041 ms, p99 54.718 ms;
- maximum 57.002 ms;
- all 841 intervals were <=60 ms; none fell in the 60-75, 75-100, 100-150, or >150 ms
  bands;
- first-repeat delay mean 401.916 ms, range 400.170-414.563 ms;
- same-Event-Loop heartbeat maximum 16.914 ms and independent-task heartbeat maximum
  20.023 ms.

This is materially stronger direct evidence than the ten-cycle smoke run and removes
the cadence tail seen in the earlier 40-cycle Guiyom baseline on this run. H3 still
stands: the Sonbal host itself can independently pause tasks for >100 ms, so this
real-time result is supporting evidence, not a claim that host scheduling jitter has
become impossible.

### Slice 2 Validation

- debug full warning-as-error `guiyom_tests.gpr` build passes;
- release full warning-as-error **compile** (`gprbuild -c`) passes for the complete test
  graph using the sibling Clair target's current canonical `x86_64-pc-linux-gnu`
  generated configuration; release linking remains unavailable because local release
  Skia archives/DRM callback objects are absent, and no third-party state was changed;
- full debug Xvfb: 109 suites / 861 cases / 4,456 assertions; `Tests.Scroll_Contract`
  passes, total is 107/109 suites and 4,455/4,456 assertions with only the unrelated
  Theme Button geometry and native-size Thread_Stress baseline failures;
- 40-cycle cadence harness: 1 suite / 1 case / 1,002 assertions, all pass;
- debug core and demo warning-as-error builds pass;
- `rake verify-theme-boundaries`, `rake verify-ada-sdk-interface`, debug `test-skia`,
  and `git diff --check` pass.

### Phase E Slice 3 Result — Scalable Targeted Animation

Slice 3 first re-evaluated the Slice 2 deadline structure at the full
`MAX_WINDOW_HANDLES = 1024` bound before migrating animation.

#### Scale audit

The Slice 2 deadline mailbox used a fixed 1,024-slot scan to discover the next
deadline. That was deliberately sufficient for one captured pointer, but it is not
acceptable for many simultaneously animating Windows: every frame rearm could wake the
scheduler and trigger another O(1,024) scan, producing an avoidable O(W^2)-like scan
pattern across W active Windows.

The scheduler state is therefore now a fixed-capacity binary min-heap:

- one heap entry per Window Registry slot, never per Widget or per temporal purpose;
- fixed Session-owned arrays only; no allocation after Context construction;
- O(1) next-deadline observation;
- O(log 1,024) insertion, same-identity decrease-key, newer-generation replacement,
  and due removal;
- full modular generation ordering remains authoritative for reused Window slots;
- the existing Session pending side channel remains generation checked and FIFO-fair.

A deterministic white-box scale regression fills **all 1,024 slots**, pops reverse
insertion order correctly, refills all slots and exercises same-identity decrease-key
rearming, then verifies newer-generation replacement with a later deadline performs the
required sift-down. This converts the extreme-scale requirement from an assumption into
a bounded regression.

#### One Window slot, multiple temporal purposes

No per-purpose timer table or manager was added. One Window retains only its earliest
outstanding scheduler deadline. The private Window callback gives animation and
captured repeat a local opportunity; each owner compares `Ada.Real_Time.Clock` with its
own LCBS deadline and rearms only itself. If one purpose wakes the Window early for the
other, the later owner is a no-op and republishes its deadline. This keeps the Session
scheduler purpose-neutral and bounded.

#### Animation migration

- Window now owns `animation_next_at` and a 16 ms presentation cadence;
- the initial animation request publishes the complete animation-subtree hint before
  scheduling the first Window deadline, bounded by the remaining requested span;
- a due targeted Window callback advances animation from elapsed monotonic time, marks
  the Window layout/paint obligation, and rearms the next frame only while active;
- a late animation opportunity coalesces missed frames by sampling elapsed time rather
  than replaying frame count;
- an early opportunity caused by another same-Window purpose performs no animation
  advancement and republishes the later frame deadline;
- scheduling failure settles only the animation subtree to semantic state through a
  dedicated animation failure hook; it does not clear ScrollBar capture/repeat state;
- Expander is the current concrete animated Widget and implements that settlement hook.

The legacy Session `Temporal_Pulse_Task`, pulse mutex/state, pulse bridge API, and
teardown stage have been removed completely. `UI_Update_Tick` no longer advances
animation and no longer executes captured repeat. The targeted Window callback now
owns both local temporal opportunities, while `UI_Update_Tick` remains only a
visual/paint path pending Slice 4.

#### Animation integration evidence

A new Expander integration scenario uses the real Session one-shot scheduler without a
host Event_Source. It repeatedly processes bounded Session opportunities while the
deadline task publishes Window-local work, and proves the 180 ms elapsed-time animation
reaches its semantic expanded endpoint, keeps content visible, and retires all deadline
state. Existing reversal, clipping, detach-settlement, tiny-geometry, and lifecycle
tests remain green.

#### ScrollBar cadence after heap/animation sharing

The 40-cycle / 1.5-second held-arrow cadence harness was rerun after the scheduler heap
and animation migration:

- 840 sustained intervals;
- mean 49.965 ms, p50 50.000 ms, p95 54.002 ms, p99 55.982 ms;
- maximum 58.008 ms;
- all 840 intervals were <=60 ms; no interval entered any higher stall band;
- first-repeat delay mean 402.619 ms, range 400.638-411.697 ms;
- same-Event-Loop heartbeat max 15.957 ms and independent-task heartbeat max 19.020 ms;
- 1 suite / 1 case / 1,001 assertions, all passing.

H3 remains part of the failure model: the Sonbal host can independently pause tasks, so
this run supports the migration but does not redefine environmental scheduling
guarantees.

### Slice 3 Validation

- debug full warning-as-error `guiyom_tests.gpr` build passes;
- release full warning-as-error compile passes for the complete test graph with the
  sibling Clair canonical `x86_64-pc-linux-gnu` target override used only for local
  validation;
- full debug Xvfb: 109 suites / 863 cases / 4,464 assertions; Scroll Contract and
  Theme Expander Metrics pass. Totals are 107/109 suites and 4,463/4,464 assertions,
  with only the unrelated Theme Button geometry and native-size Thread_Stress baseline
  failures;
- debug core and demo warning-as-error builds pass;
- `rake verify-theme-boundaries`, `rake verify-ada-sdk-interface`, debug `test-skia`,
  and `git diff --check` pass;
- no third-party source/build state was modified to obtain these results.

### Phase E Slice 4 Result — Targeted Window Visual Obligations

Slice 4 moves ordinary Window repaint progress off Session-global
`UI_Update_Tick` admission without moving paint authority out of the Window.

#### Visual ownership and bounded scheduling

- `Window.is_paint_pending` remains the durable LCBS paint obligation. Session stores
  only an exact generation-bearing `Window_Identity` processing opportunity.
- Session now owns fixed nodes for each `(Window Registry slot, targeted work kind)`
  pair. Temporal and visual work therefore have a hard combined bound of
  `2 * MAX_WINDOW_HANDLES`, allocate nothing after Context construction, and use O(1)
  enqueue/dequeue rather than scanning all Window slots.
- Same-generation publication coalesces in place. A newer generation supersedes stale
  same-slot work without increasing queue depth; an older late publication cannot
  overwrite a newer Window generation.
- Temporal and visual work use separate fixed O(1) FIFOs. Under sustained ordinary
  FIFO pressure, Session alternates ordinary work with targeted work; when both
  targeted kinds remain active, their turns alternate as well. Thus neither semantic
  deadlines nor visual progress can wait behind an unbounded ordinary backlog.
- An initial combined-kind FIFO design was rejected by the existing deterministic
  ScrollBar deadline regression: an older visual obligation could run before an
  already-due semantic repeat. Separate kind queues retain O(1) scheduling while
  preserving temporal timing authority and bounded visual fairness.
- Exact visual dispatch reacquires the existing Window Registry call lease and invokes
  only the Window paint callback. It does not take a Z snapshot, traverse unrelated
  Windows, route a public event, or invoke public listeners.

Window invalidation and animation settlement/advancement now publish this exact visual
opportunity. The now-unused Widget/Session `request_visual_update` bridge was removed;
the remaining global `mark_dirty` path belongs only to not-yet-migrated Slice 5 owners.

#### Renderer backpressure and LCBS/EBRA boundary

Renderer fairness remains EBRA-owned and still stores only generated `Window_Handle`
values. It does not learn `Window_Identity`.

- a handoff-available notification now returns the exact deferred generated handle;
- Session resolves that handle through Display `get_owner_identity` and republishes
  only the matching generation-checked Window visual opportunity;
- `retry_immediately` republishes only the render job's exact Window rather than
  globally dirtying the Session;
- renderer replacement returns its one deferred handle before the old Display is
  released, allowing Session to transfer that exact retry obligation back to LCBS;
- canceling a deferred target no longer starts a Session-wide repaint wave because any
  competing Window retains its own targeted visual obligation.

Render batch immutability, Window paint coalescing/rearm state, Display handle
generation authority, and Renderer slot ownership remain unchanged.

#### Deterministic evidence

The Scroll contract now separates semantic progress from visual progress under a deep
ordinary FIFO backlog:

1. one ordinary FIFO item progresses;
2. the due ScrollBar temporal target advances the offset;
3. the Window retains a distinct targeted paint obligation and no paint runs inside the
   temporal callback;
4. another bounded FIFO turn progresses;
5. the exact Window visual target paints while the remaining ordinary backlog stays
   queued.

The existing lifecycle/generation regression now admits both temporal and visual work,
retires the target before dispatch, and proves both stale obligations are consumed
without redirecting to another Window. A new full-bound regression publishes temporal
and visual work for all 1,024 Window slots, proving the 2,048-node fixed bound and
same-generation coalescing. Renderer fairness coverage now also proves each handoff
callback reports the exact deferred generated handle.

### Slice 4 Validation

- debug warning-as-error test graph compiles and links using the repository's canonical
  Rake external arguments while reusing existing generated Skia artifacts;
- full debug Xvfb: 109 suites / 864 cases / 4,474 assertions; Scroll Contract,
  Renderer Snapshot Races, Session Runtime, and Session Shutdown Races pass. Totals are
  107/109 suites and 4,473/4,474 assertions, with only the unchanged Theme Button
  render-geometry and native-size Thread_Stress baseline failures;
- 40-cycle real-time ScrollBar cadence: 1 suite / 1 case / 1,002 assertions, all pass;
- release full warning-as-error compile passes for the complete test graph;
- debug core and demo warning-as-error builds pass;
- `rake verify-theme-boundaries`, `rake verify-ada-sdk-interface`, debug `test-skia`,
  and `git diff --check` pass;
- canonical `rake test-build` still cannot regenerate the protected
  `third-party/skia/out/.../args.gn`; no third-party state was changed to bypass that
  local environment boundary.

### Phase E Slice 5 Result — Retire Global `UI_Update_Tick` Ownership

Slice 5 removes the generic frame/update event after every remaining producer and
consumer was reassigned to its actual durable owner. No replacement generic queue,
scheduler, manager, or task was introduced.

#### Signal-only Session work

Maintenance already owned a bounded pending/reschedule state. Its wakeup now uses
`Queue.signal_if_empty` only; no semantic event is enqueued. The old paired
"enqueue failure then signal failure" test hook collapsed to the one real failure
boundary: the signal itself. A failed signal records the existing maintenance
diagnostic and clears only the exact generation it attempted to wake.

Bootstrap likewise needs only one Session processing opportunity. Initialization now
signals the existing Session Queue without manufacturing an event payload. A bootstrap
callback with no FIFO event simply runs normal bounded internal opportunities and then
quiesces.

`Input_Reset` remains intentionally Session-wide semantic work because loss of input
continuity invalidates held state across live Windows. It still dispatches over the
current Z-order snapshot and preserves causality sequencing, but it no longer calls
Session `mark_dirty`. Every concrete reset owner that can change visible interaction
state already requests its own repaint when that state changes: Button/Expander,
Scroll_Bar, List_View, Split_Pane, Tab_View, and Combo_Box popup reconciliation were
re-audited. Thus reset semantics may be global while visual scheduling remains exact
per Window.

#### DCTR snapshot retry without polling

The remaining difficult owner was DCTR snapshot publication retry. Reattaching it to
"every Session opportunity" would have converted a blocked control channel into an
O(Window-count) snapshot polling loop. Instead the existing Command Channel
publication-resume contract now exposes the exact consumer-capacity-return edge:

- the Producer retains the existing one-bit `publication_resume_requested` request;
- when the Consumer actually claims the occupied ready token, it publishes one
  coalesced `publication_resume_ready` bit before signaling Session;
- Session consumes that edge under the existing control boundary and retries a pending
  current-state snapshot only when `is_snapshot_pending` is true;
- ordinary FIFO traffic, bootstrap, maintenance, Clipboard work, targeted Window work,
  and stale wakeups do not independently trigger snapshot rebuilding;
- a first failed staging-token scan records the resume request and rechecks once,
  closing the producer/consumer race without polling or waiting.

A deterministic Session Event Source regression fills the real bounded control path,
forces the first snapshot replacement to fail, proves the Event Loop quiesces before
consumer progress, returns one ready token, observes exactly one Session continuation,
publishes exactly one replacement `Snapshot_Recovery`, and proves post-resume
quiescence.

Display reconnect has one additional failure class: reconnect may succeed and the
subsequent snapshot construction/publication may raise. Without `UI_Update_Tick`,
that restoration cannot be abandoned. The existing single recovery task therefore
retains a bounded `snapshot_retry_on_recovery_tick` flag. Its next periodic recovery
opportunity retries only restoration and does **not** tear down the healthy replacement
Display again. If that restoration retry reaches ordinary publication backpressure,
ownership transfers to the Command Channel capacity-return edge above.

#### Global visual/event surface removed

After Slices 1-4, no ordinary Window paint or temporal work needed the global event.
Slice 5 therefore removes the remaining residue completely:

- Session `mark_dirty`, visual-dirty/fallback state, synthetic visual turn, and
  global Z-order paint fan-out are deleted;
- the obsolete rendering-protocol dirty/coalesce helpers and tests are deleted;
- Window event dispatch no longer has a global paint/listener branch;
- `Guiyom.Events.UI_Update_Tick` is removed from the Ada event enumeration;
- the public C event constant is removed and the still-unreleased following constants
  compact to `INPUT_RESET=17`, `RECOVERY_TICK=18`, `SYSTEM_ERROR=19`;
- queue/wakeup tests use ordinary inert payloads rather than depending on a semantic
  frame event;
- the historical ScrollBar H4 regression now proves directly that arbitrarily deep
  ordinary FIFO processing has no captured-control authority.

This leaves two deliberately global semantic traversals: actual `Input_Reset` and
explicit snapshot/Z-order operations. Neither is used as a generic repaint scheduler.

### Slice 5 Validation

- canonical `rake test-build` still stops before Guiyom compilation at the protected
  `third-party/skia/out/.../args.gn` write boundary; permissions and third-party
  state were not changed;
- direct debug warning-as-error `guiyom_tests.gpr` compiles and links the full graph;
- full debug Xvfb executes **109 suites / 861 cases / 4,463 assertions**. Totals are
  **107/109 suites** and **4,462/4,463 assertions**, with only the unchanged Theme
  Button Round_Rect baseline and Thread_Stress native-size prerequisite failures;
- the changed ownership boundaries all pass: Causality, Command Transfer Failures,
  Display DRM Provider, Renderer Snapshot Races, Scroll Contract, Session,
  Session Event Source, Session Runtime, Session Shutdown Races, Stress, and Window
  Control Races;
- release warning-as-error compilation passes for the complete test graph. After the
  Debian/GNAT upgrade, Clair's available generated configuration is named
  `x86_64-pc-linux-gnu`; that ABI-equivalent sibling target name was used only for
  this local compile validation, with no Clair source modification;
- debug core library and demo warning-as-error builds pass against the same existing
  generated dependency state;
- 40-cycle real-time ScrollBar cadence passes **1 suite / 1 case / 1,002 assertions**;
- `rake verify-ada-sdk-interface`, `rake verify-theme-boundaries`, the C public
  header manifest, C11 warning-as-error header smoke compilation, debug static C
  link/run smoke plus static public-symbol verification, and debug `test-skia` pass.
  The static smoke uses the same ABI-equivalent Clair `x86_64-pc-linux-gnu` archive
  path because the post-upgrade canonical-name archive is not currently generated;
- production/test grep contains no `UI_Update_Tick` or
  `GUIYOM_EVENT_UI_UPDATE_TICK` reference;
- `git diff --check` passes at this checkpoint and the pre-existing
  `third-party/skia` working-tree state remains untouched.

### Validation So Far

- Phase A/B and H1-H4 remain preserved as the evidence chain that proved the original
  global tick/FIFO architecture defect without confusing Sonbal host jitter with
  causality.
- Phase E Slice 1 established generation-checked Window-targeted due dispatch with
  bounded FIFO fairness.
- Phase E Slice 2 migrated ScrollBar semantic repeat to absolute Window deadlines and
  removed captured-control execution from `UI_Update_Tick`.
- Phase E Slice 3 replaces the scan scheduler with a full-bound fixed min-heap, migrates
  elapsed-time animation, and removes the legacy Session pulse task.
- Phase E Slice 4 moves Window paint opportunities to fixed generation-checked targeted
  owner state, makes targeted enqueue/dequeue O(1), preserves bounded temporal/visual/
  FIFO fairness, and returns renderer backpressure to the exact Window without global
  repaint fan-out.
- Phase E Slice 5 removes the generic `UI_Update_Tick` event entirely, makes
  maintenance/bootstrap signal-only, binds DCTR snapshot retry to the exact Command
  consumer capacity-return edge, preserves exceptional post-reconnect restoration with
  the existing bounded recovery owner, and removes Session-global visual fan-out.

### Exact Resume Point

Phase E architectural repair is complete. The original intermittent hold-repeat defect
is no longer reachable through the former global FIFO/tick ownership chain:

```text
Window absolute deadline
-> generation-checked targeted temporal opportunity
-> one Scroll semantic action
-> exact Window paint obligation
-> generation-checked targeted visual opportunity
```

There is no `UI_Update_Tick`, no Session-global visual dirty owner, and no all-Window
paint fan-out remaining.

The 2026-09-20 maintained GNOME Wayland operator pass accepts the current behavior,
including the SB-04 functional checklist and SB-06 hold-repeat semantics. The
maintainer intentionally did not force Xwayland/XCB, so that backend is not claimed
by this evidence.

Return only to the older **SB-04 Xwayland/XCB native/operator acceptance** in
`docs/roadmaps/scroll-bar.md`. Repository extreme-scale, lifecycle, fairness,
debug/release, cadence, Linux Wayland, and FreeBSD X11 gates are complete. Use the
existing demo for the remaining distinct-backend pass. SB-05 cosmetic micro-tuning
remains deferred; do not reopen architecture unless native evidence shows a distinct
defect.
