# Repository Instructions

## Scope

These instructions apply to the entire repository.

Do not inspect, search, format, edit, or otherwise traverse `third-party/`
unless the user explicitly asks for third-party work.

## Required Project Context

This project differs substantially from conventional GUI toolkits.

Before inspecting, analyzing, modifying, reviewing, or proposing changes to
any source code, agents and contributors shall read and understand all
documents under `docs/`.

Assumptions derived from common GUI frameworks, widget toolkits, event-loop
architectures, ownership models, lifecycle models, or threading models shall
not be applied without verification against the project documentation.

Failure to understand the documented architecture may lead to incorrect design
decisions, invalid bug reports, incorrect reviews, or harmful code changes.

The documentation under `docs/` is authoritative, but it is not assumed to be
perfect.

If an agent or contributor discovers a suspected contradiction, ambiguity,
omission, invariant violation, specification defect, or other potential issue
in the documentation, it shall be reported rather than silently ignored.

Do not ignore suspected documentation defects merely because the text is
documented.

## Mandatory Architecture Qualities

Every design, implementation, review, test, and documentation change shall
preserve the mandatory contracts in
`docs/architecture/architecture-principles.md`.

Architecture-critical work shall remain ready for library embedding and future
backend plugins, remain platform-neutral, and account continuously for
performance, safety, reliability, and maintainability at large and extreme
scale.  These are design inputs, not optional final-review criteria.  A change
shall not weaken them merely for one backend, vendor, workload, or short-term
convenience.

Plugin readiness currently means only that independently owned external plugin
or library code may call Guiyom and that Display or other backend roles may later
be packaged as plugins.  It does not authorize speculative loader, registry,
discovery, binary ABI, unload, or hot-reload infrastructure.

Every architecture and documentation review shall also check for excess.  Remove
or defer mechanisms that have no current requirement or evidence, and replace
duplicate normative text with a reference to its single owning document.

## No Overdesign or Documentation Excess

Overdesign and documentation excess are prohibited.

A design shall be the smallest complete design that satisfies current validated
requirements.  It shall not add speculative packages, interfaces, managers,
registries, queues, caches, tasks, state machines, ownership layers, ABI
machinery, or extension points solely for possible future use.  Existing owners,
contracts, and handoff objects shall be extended before parallel mechanisms are
introduced.

Every architecture and documentation review shall explicitly ask what can be
removed, merged, deferred, or replaced by a reference.  Normative documents
shall contain current contracts, not implementation diaries, book material,
research notes, duplicated rules, or unsupported future plans.  A new document
is added only when no existing owner can absorb its contract without mixing
independent responsibilities.

## Mutable Global State

Mutable package-level, process-global, function-static, or hidden thread-local
state is prohibited in Guiyom code except for the narrow font-cache exception
below.  This includes hidden "current" Runtime, Session, Display, Surface,
metrics, scale, registry, retry, diagnostic, or generation-allocation state.

Mutable state shall otherwise belong to an explicitly owned object such as a
Provider Owner, Runtime, Session, Window, Display instance, Renderer, resource
pool, or backend instance.  Call paths shall receive that owner or a validated
handle, token, lease, or context that resolves to it explicitly.

The sole permitted mutable Guiyom global state is process-wide font-cache state
whose sharing avoids material repeated font discovery, typeface construction, or
equivalent font-resource cost.  The exception is limited to reusable font-cache
keys, entries, resources, synchronization, and bounded or purgeable cache
accounting.  It shall not contain or select Runtime, Session, Window, Display,
Surface, Provider, Rendering Profile, backend, DCTR/LCBS/EBRA authority, GUI logical
state, retry, diagnostic, or generation-allocation state.  It shall not own
caller- or backend-lifetime callbacks or tasks.  Resources that require a shorter
Provider or backend lifetime remain with that explicit owner.

The font cache shall be thread-safe, failure-bounded, and isolated in the font
subsystem.  This exception is not precedent for any other global state; widening
it requires measured evidence and an explicit architecture-document update.

Compile-time constants and immutable read-only tables are not mutable global
state.  An operating system or external vendor library may expose unavoidable
process-global facilities, but those facilities do not authorize additional
Guiyom global state.

## Architecture-Critical Components

Do not maintain a second exact source-file inventory in this file. Exact current
source names drift when packages are split, merged, renamed, or deleted. Resolve
architecture-critical entry points from the repository owners below instead:

- `guiyom.gpr` owns the exact first-release Ada SDK source allowlist and the
  separate stand-alone-library implementation closure.
- `docs/architecture/package-boundaries.md` owns the normative current package
  roles and dependency direction.
- the current source tree owns concrete implementation file names and child
  packages.
- `docs/roadmaps/README.md` owns the active project resume point; when it names an
  active detailed roadmap, that roadmap owns only its work-package state. A bounded
  active gate may remain directly owned by the portfolio index when a separate roadmap
  would add no durable design or resume value.

Architecture-critical roles include Runtime/Session ownership, Widget and Theme
state, Protocol transitions, Display and its concrete backends, Provider and
Rendering Profile composition, Renderer and render-resource handoff, Fonts and
Text Layout, cross-boundary command transport, and C ABI ownership. When work
affects one of these roles, resolve its current package/file names from the
normative package-boundary document and current source tree, then inspect the
corresponding specs, bodies, relevant child/concrete implementations, applicable
documentation, and tests before proposing changes.

This indirection is intentional: package renames or deletions should update the
package-boundary owner and source/build metadata, not require a duplicated path
list in repository instructions.

The presence of a backend package does not by itself establish production
support. Verify current implementation and validation status in the
documentation and tests before making support claims.

## Bug Checks

Bug checks should target only `demo/`, `src/`, `tests/`, and `tools/` unless the
user explicitly asks for a different path. Do not include `third-party/`.

Focus on concrete correctness issues, including:

* invalid state transitions
* lifetime errors
* ownership violations
* invariant violations
* missing error handling
* boundary-condition failures
* resource leaks
* concurrency hazards

## Session and Tool Continuity

The repository working tree, Git history, and repository documentation are the
authoritative persistent state. Conversation history, AI summaries, tool-session
tokens, and previously observed tool schemas are not project state.

When work resumes in a new conversation or after an execution-tool restart,
inspect the current repository state and the current tool API/schema before
acting. Open a fresh tool session when the current interface requires one; do
not reuse a session token or API assumption recorded in an earlier conversation.
The current project order and active resume point are owned by
`docs/roadmaps/README.md`. Read the detailed roadmap named there when the active work
package has one; when the index intentionally owns a bounded gate directly, use its
exact resume instead of creating a redundant roadmap. Reproducible build
procedures are owned by `docs/build-system.md`.

## Dependency Artifacts and Cross-Compilation

Project-controlled dependency builds and staged artifacts shall remain under
the consuming repository's `build/deps/`. Sibling repositories are source
authorities only; do not consume or modify their mutable build artifacts.

Keep build-machine tools and target artifacts separate, and prevent incompatible
targets, ABIs, profiles, or library kinds from sharing mutable outputs. Retain
the provider's existing directory layout under `build/deps/` where it satisfies
these constraints; a uniform internal directory hierarchy is not required.
Explicitly selected system toolchains, SDKs, sysroots, and installed development
packages need not be copied into this tree.

Within one top-level build, reuse compatible dependency artifacts instead of
recursively rebuilding the same dependency. A child build given a prepared
dependency root shall consume it read-only, without rebuilding or cleaning it.
Consume provider-owned public projects and link metadata rather than private
object paths or duplicated transitive link rules. Source-workspace dependency
builds are allowed; separate SDK copying, relocation, or packaging is not a
prerequisite. Add such publication only for demonstrated independent artifact
consumption or distribution requirements.

Build and test-build entry points shall not implicitly execute target programs.
Build-machine tools, target compilers, sysroots, runtime ABIs, and package search
paths shall remain distinct. Execute tests only natively or through an explicit
runner; cross-link success is not native runtime acceptance. Record supported
combinations and remaining migration in the repository's build documentation
and roadmap. This policy does not itself establish new platform support.

Use existing build tools and minimal orchestration; do not add build locks or a
generic build/package framework to implement this policy.

## Repository Temporary Files

Project-controlled temporary files and directories shall use `build/tmp/`
instead of the system `/tmp`. Create `build/tmp/` when needed and direct
tools that honor a temporary-directory override (for example `TMPDIR`) to
that location. Do not depend on free space, cleanup policy, or retained
state in the system `/tmp`. An external tool that unavoidably hardcodes the
system temporary directory is an exception only when no supported override
exists.

## Working Tree

The working tree may contain user changes.

Preserve all unrelated changes and limit modifications to files required by the
user's current request.

Do not create branches or pull requests, and do not push changes.

Repository work shall normally proceed in this order: implementation ->
test/verification -> roadmap update -> diff review -> commit. Do not
commit before the applicable validation, roadmap synchronization, and
diff review for that work unit are complete.

A commit may be created when a coherent work unit is stable and committing it is
useful for preserving a reproducible resume point. Before every commit, update
the applicable roadmap and any existing work-record or handoff document with the
current progress, completed work, remaining work, validation results, and exact
next resume point.

A handoff or work-record update is not a substitute for updating an affected
roadmap. If the work changes a roadmap's status, scope, priority, dependencies,
completion state, remaining work, validation evidence, or resume point, that
roadmap itself shall be brought fully up to date before the commit. It shall
state what was completed, what remains, the relevant validation results, and the
exact next resume point. When the change affects project priority or the current
working set, `docs/roadmaps/README.md` shall also be updated. A handoff may
supplement this state, but shall not be the only place where roadmap-impacting
progress is recorded.

The active detailed roadmap Current Checkpoint serves as the work record when no
separate owner exists; do not create duplicate diaries.

Do not run any other Git state-changing command unless the user explicitly
requests it or this commit policy authorizes the commit.
