# Documentation Style Policy

Repository documents shall use objective technical language.

Subjective judgment, subjective expression,
emotional wording, preference-oriented wording,
and speculative evaluation shall not be included.

Repository documents shall describe technical structure,
behavior, interface, dependency, constraint,
requirement, or invariant using objective statements.

## Current-State Reference Ownership

Current package names, source paths, SDK membership, and active work state shall
have one owning source of truth rather than being copied into multiple policy or
roadmap documents.

- `guiyom.gpr` owns the exact first-release Ada SDK source allowlist and SAL
  implementation-closure source lists.
- `docs/architecture/package-boundaries.md` owns normative current package roles
  and dependency direction.
- the source tree owns concrete implementation file names.
- `docs/roadmaps/README.md` owns the active global resume point; an active detailed
  roadmap owns only its own work-package state.
- patent source-mapping documents may repeat exact source symbols because their
  purpose is implementation traceability; they must be updated when those symbols
  move or are renamed.

Repository instructions, policies, and secondary roadmaps shall reference these
owners instead of maintaining another exact inventory unless the duplicated list
is itself the contract being defined. A package split, merge, rename, or deletion
therefore should not require synchronized edits to unrelated inventory lists.

Historical roadmaps and audit records may retain identifiers that were correct at
the recorded checkpoint. Such references shall be written as historical context,
not as a statement of the current package graph. Any statement using current-state
language such as "current", "now", "owns", or an active resume instruction shall
use the current package names or link to the owning current-state document.

Completed roadmap retention follows the same ownership rule. A completed roadmap is
kept only while it still owns a current contract, unresolved gate, external acceptance
debt, or durable reopen criterion that has no better normative home. After those facts
move to the appropriate architecture, policy, API, feature, or portfolio document, the
redundant roadmap shall be removed; Git history owns obsolete plans and implementation
chronology.

Architecture/package refactors shall finish with a current-state reference audit
of repository instructions, normative architecture/policy documents, the active
roadmap portfolio, the affected detailed roadmap, and applicable source-mapping
documents. Historical records are not mechanically rewritten merely to erase old
names.
