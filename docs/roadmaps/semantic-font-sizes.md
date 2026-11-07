# Semantic Font Sizes Roadmap

## Current Checkpoint

- Status: **SF-01, SF-02 and SF-03 complete for the selected Label contract;
  SF-04 automated FreeBSD acceptance complete, native visual acceptance open**,
  as of 2026-10-03. The independent Skia binding review completed at `46d9da6`;
  the [portfolio checkpoint](README.md#active-execution-order) owns its final
  evidence. That closure does not close the font visual gate.
- Label retains one default/named/numeric request, supports replacement, reset
  and live requested/resolved queries, and applies text scale once. Equal
  requests are strict no-ops. Existing About title size 20 remains numeric;
  no C API expansion was needed.
- Replacement preparation shapes the candidate before retiring the active
  Layout or publishing a fresh Theme key. Initial shaping remains lazy until
  measure/draw. Existing active/pending slots and exact factories retain
  ambiguous cleanup ownership without pointer reuse or destructive retry.
  Old render batches keep independent resource ownership.
- Required detach integration now prepares fallible cleanup/input work before
  committing base-vector ownership under both boundaries. Tab_View precommit
  failures preserve page metadata/selection; direct child finalization balances
  the parent retain. Separately owned Window overlays retain their original
  direct transition and cleanup obligation.
- FreeBSD 15.1-RELEASE-p4, x86_64, GNAT 16.2.0: canonical warning-as-error
  test/demo builds pass in debug and release. Full native suites under isolated
  Xvfb/XCB pass in **each profile: 117/117 suites, 1,062 cases,
  6,745/6,745 assertions**, zero failures/errors/diagnostic failures and normal
  process exit 0. These final runs supersede earlier interrupted/failing runs.
- The maintained Label stress runs **100,000 mixed updates and 100 lifetimes**:
  debug 2.687920739 s; release 2.112007943 s. Both peak at 2 Layouts and
  3 Paragraphs and finish with zero live Layouts, Paragraphs, provider
  references or failures. Attached quarantine preserves parent/vector/factory
  and parent active references 0 to 0. Fault matrices cover preparation,
  consumed/nonconsumed destructor failure, subtree rollback and retry after
  known-safe preparation failure.
- Both profiles pass Skia pixel smoke (80 rounded shapes/640 probes and
  80 triangles/16,000 coverage pairs), shared Ada Label smoke, unchanged
  static/shared C smoke and ABI verification. Forced fresh Ada consumer
  compilation passes with 10 dynamic Guiyom Ada imports, no defined
  Guiyom/Clair/Cim implementation symbols (including local symbols), no provider
  elaboration in its binder, and only libguiyom plus the compiler runtime on
  its link line. The corrected compiler source view reuses provider GPR
  metadata without importing duplicate provider library owners.
- Theme/SDK boundary guards, Ruby syntax and whitespace checks pass.
  Production Label/Skia, structural detach and shared-consumer changes received
  scoped independent review. Accepted contracts live in their existing owners
  linked below rather than duplicate roadmap specifications.
- Evidence: canonical Rake tasks `test-build demo-build`,
  `ada-shared-smoke verify-c-api-abi c-smoke` in both profiles, plus
  `verify-theme-boundaries verify-ada-sdk-interface`; maintained
  `guiyom-unit-tests` and `test-skia` executables ran natively.
  Detailed run output is under `build/tmp/semantic-font/final-*`.
- **Not accepted:** physical/native visual review and other platforms.
  Xvfb does not prove monitor transitions, native HiDPI or desktop text-scale
  integration. The generated Windows compiler-support view's nonstandard
  Clair naming mapping also needs validation before Windows SDK acceptance.
- Scope limits: this work does not establish universal construction or detach
  failure containment. Preexisting Label construction plus cleanup double
  failure can lose its local owner; Tab_View postcommit effect failure can
  precede returning the detached page. These are distinct from the tested
  already-owned font replacement and precommit detach guarantees; no rollback
  or successful-finalization claim covers them.
- Font next resume: the operator performs the SF-04 native visual procedure
  below and records OS/backend/profile/display and text scales. Until then,
  font visual acceptance remains open. The 2026-10-03 autonomous-roadmap
  direction activated independent nonhuman work; the Skia review below is now complete.
  Broad lifecycle/RAII audit and removal remain explicitly deferred.

## Goal And Limits

Allow applications to select a familiar, bounded size name without freezing
that choice into a numeric override. All seven names are part of this goal.
They use one resolution path; seven alternatives do not require seven
mechanisms. The [minimum sufficient design](../architecture/architecture-principles.md#2-minimum-sufficient-design)
gate applies to ownership, state, failure behavior, and testability as well as
API size.

This is a Guiyom semantic-size vocabulary, not a claim of CSS compatibility.
It adds no CSS parser, selector/cascade engine, parent-relative `Larger` or
`Smaller`, `XXX_Large`, arbitrary-name registry, style tree, provider, cache,
task, queue, or new Theme owner. Text roles such as body, title, and caption
remain distinct from size and are outside this work.

Positive numeric logical-size capability remains useful for exact application
needs; preserving an old signature or representation is not a goal. This
unreleased project makes no API backward-compatibility promise. Change existing
APIs and migrate maintained consumers when a coherent design requires it, rather
than retaining aliases or adapters solely for compatibility. This work is not
a whole-font replacement or a general cross-Widget styling API.

Performance, safety, reliability, and maintainability at large scale, over long
runs, and at supported extreme values are stage-entry constraints. Where source
validation exposes a structural or architectural defect, correct the owning
structure and refactor within the required slice; do not add a parallel path or
suppress failures to make the named sizes appear to work. A scope-changing defect
must be reported and resolved before the dependent stage proceeds. The checks
below are completion gates for these constraints, not optional later polish.

## Contract Owners

The implemented seven-name policy, integer rounding/range, one request and
Label query/reset behavior are owned by
[Theme model](../architecture/theme-model.md#331-semantic-font-sizes).
[HiDPI](../architecture/hidpi-model.md) owns text/display scale separation;
[Widget lifecycle](../widget-lifecycle.md#3-logical-finalization),
[Failure model](../architecture/failure-model.md) and
[Render resources](../architecture/render-resource-ownership.md) own cleanup,
publication and retained-batch lifetime. Existing Editor staging remains with
[Runtime](../architecture/runtime-model.md#text-editor-staging-ownership).
This roadmap records acceptance work, not a second normative contract.

## SF-01. Validate The Contract And Consumer Surface

Status: **complete**.

Selected exactly seven semantic values, fixed Theme ratios, one discriminated
request and Label's class-wide numeric/named setters, reset and intent/logical
queries. The existing backend-neutral Fonts/Theme owners suffice; no new
registry, scale domain, mutable policy or C operation was justified. Accepted
contracts are in the owners above; Git history retains the selection probes.

## SF-02. Implement Font Values And Theme Resolution

Status: **complete; value/resolver and final integration gates pass**.

The maintained Font_Values, Theme_Model, Theme_Window and Theme_Observation
suites pass in both complete profile runs. Earlier focused arithmetic probes
remain supporting evidence; the final full runs close integration acceptance.

Acceptance:

- exhaustively resolve all seven names against at least two valid Medium
  baselines and the selected mapping policy;
- prove Medium identity, ordered results, documented rounding, and minimum and
  maximum valid boundaries, including intermediate overflow and invalid factors;
- reject zero/negative, out-of-range, and non-finite inputs where applicable
  without partial Definition/Revision/dirty-state publication;
- preserve equal-Definition no-op, Typography measurement classification,
  Window isolation, and constant-time mapping;
- prove Theme revision exhaustion and invalid candidate publication preserve the
  prior committed state, including under concurrent setters;
- prove a large/deep inactive tree is not traversed or eagerly rebuilt by a
  baseline update (and configurable mapping update if admitted), and independent
  Windows retain independent Theme state; and
- use no new global state, provider lookup, subtree traversal, or scale owner.

## SF-03. Retain Intent In The Concrete Consumer

Status: **complete for the selected Label contract; final profile gates pass**.

Integrate the validated size-request surface first with Label's existing
numeric override path and the concrete consumers selected in SF-01. Other
text consumers retain existing defaults unless their integration is explicitly
part of that validated slice. Do not resume Text Editor development to obtain
a demonstration.

Acceptance:

- default, each named value, explicit number, replacement in both directions,
  reset, and requested/resolved queries match the contract;
- theme/baseline/mapping changes re-resolve names while preserving numeric size
  and all independent non-size overrides;
- equal requests schedule no work; actual size changes invalidate measurement
  and paint through existing paths;
- detached-to-attached and cross-Window moves refresh correctly, including
  equal numeric Theme Revisions in different Windows;
- text scale 1 and 2 and a supported fractional scale are each applied once;
  display-only scale changes preserve logical measurement;
- paragraph replacement failure preserves ownership and retained intent,
  allows the existing later refresh, and does not invalidate resources retained
  by old render batches;
- concurrent Theme/request updates expose no mixed observation; affected
  existing staging rejects stale font/scale results and refreshes dependent
  geometry without changing focus/input authority. Retirement rejects new
  mutations without reviving a dead owner; and
- a bounded 100,000-update stress sequence covers repeated Theme, size, and text
  scale changes plus repeated consumer lifetimes. Report the count, duration,
  peak/live resource observations, and any diagnostic failures. Retained request
  state stays O(1); resources return to their expected baseline after existing
  pending render ownership drains. Per-mutation work and per-consumer retained
  state must not grow with mutation history, unrelated Window count, or inactive
  subtree size.

Use existing deterministic fixtures, fault injection, and resource/lifecycle
observations for these checks. Do not build a new stress or telemetry framework.

## SF-04. Verify SDK Use And Close Acceptance

Status: **automated FreeBSD gates complete; native visual acceptance pending**.

Compile a small maintained Ada example demonstrating all seven names, numeric
replacement, reset, and live Theme changes. Use an existing demo surface where
possible rather than adding an independent application.

If SF-01 establishes C demand, expose only the required value/operation surface
through the existing C owner. Use explicit fixed-width semantic tags rather
than Ada enum ordinals. Do not overload numeric `font_description.size` with
magic values. Specify foreign-tag/range rejection before Ada conversion, record
layout, error/output behavior, and ownership; no font handle or allocation
protocol is needed merely to carry a size name. Update the public function
manifest only if actual functions are added, and follow
[C API ownership](../C-API-OWNERSHIP-AND-LIFETIME.md).
If no C consumer requires expansion, record that decision and verify the
existing header/value/ABI surface remains unaffected.

Acceptance:

- focused font/Theme/Label/Text Layout tests and the complete applicable
  debug/release regression suite pass; focused results alone are not a full pass;
- warning-as-error test/demo builds, `rake verify-theme-boundaries`,
  `rake verify-ada-sdk-interface`, and `git diff --check` pass;
- run the affected Ada shared-consumer gate; for C changes run static/shared
  `rake c-smoke`, `rake verify-c-api-abi`, and relevant header/value tests,
  following [Build System](../build-system.md);
- native Light/Dark review checks all seven sizes, live Theme changes,
  localization/fallback fonts, clipping/wrapping, and essential content at
  200 percent text scaling under supported window constraints;
- record actual OS/backend/profile and native display/text scale evidence.
  Headless tests, Xvfb, or cross-link success do not establish physical
  HiDPI/monitor-transition or another platform's native acceptance; and
- synchronize owning documents and this checkpoint, review the scoped diff, and
  commit one validated unit at a time. Record blocked/not-run gates accurately;
  do not bypass dependency ownership, ACL, or native-session boundaries.

### Remaining native visual procedure

Run the built `guiyom-demo` in the operator's real desktop session and open
the existing Theme page. Record the actual OS, backend, build profile, display
scale and text scale; do not infer them from a successful headless run.

1. Review Light and Dark presets with all seven multilingual samples. At Medium
   14, logical queries must show `8, 11, 12, 14, 18, 21, 28`; the
   `Medium 14 / 20` control changes them to `12, 15, 18, 20, 25, 30, 40`.
2. Use the named-cycle, numeric-20 and reset controls on the independent sample.
   Query after each baseline change: numeric 20 stays 20, named follows Medium,
   reset reports Theme default, and independent bold/underline remain.
3. Check Latin, Korean and Arabic fallback/localization, clipping and wrapping.
   Constrain the window and review the vertically scrollable page at 200-percent
   desktop text scaling, including essential controls/content and no double scale.
4. Record any observed defect before closure. No native permission or desktop
   setting change is implied by these operator instructions.

The existing demo and shared Ada smoke are the maintained examples. C
header/record/function/symbol surfaces remain unchanged.

## Independent Skia Public API Boundary Review

The independent review completed at `46d9da6`; the
[portfolio checkpoint](README.md#active-execution-order) owns its final evidence.
The normative binding rule and exception process remain in
[Package Boundaries](../architecture/package-boundaries.md#skia-binding-boundary).
That closure does not close SF-04 real-desktop visual acceptance.
