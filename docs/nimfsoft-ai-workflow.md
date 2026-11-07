# Nimfsoft AI Workflow

## Preface

This document describes the development and review workflow
used in Nimfsoft projects.

The purpose of this workflow is not to replace human
judgment, but to use AI systems effectively within the
constraints of finite computational resources.

The workflow is based on practical experience gained while
developing and reviewing projects such as Nimf, Cim, Clair,
Guiyom, Spectra, and TIDE.

---

# Part I. Principles

## AI Is Not Magic

AI is a tool.

AI can assist design, implementation, review, documentation,
and research.

However, AI does not eliminate the need for human judgment.

The final responsibility for design decisions remains with
the developer.

---

## Search Space Matters

Many people assume that increasing context size or model
capability will eventually solve most review problems.

This assumption is incomplete.

The primary limitation is often not context size but search
space.

As the number of possible states, failure modes, and design
interactions increases, the search space grows rapidly.

Review quality depends not only on computational power but
also on the ability to reduce the search space.

---

# Part II. Review Methodology

## Why "Find Bugs" Is a Bad Prompt

A common review request is:

> Find bugs.

Such a request defines an excessively large search space.

The reviewer must simultaneously consider:

* Failure model violations
* Lifecycle bugs
* Ownership bugs
* Memory bugs
* Concurrency bugs
* API contract violations
* Performance problems
* Maintainability problems

As the number of bug classes increases, the search space
grows rapidly.

The result is often a broad but shallow review.

---

## One Review Pass, One Bug Class

Instead of asking:

> Find bugs.

Use requests such as:

> Find failure model violations.

> Find lifecycle bugs.

> Find ownership bugs.

> Find concurrency bugs.

> Find memory management bugs.

Each review pass should focus on a single bug class.

A narrow and deep review generally produces better results
than a broad and shallow review.

---

## Computational Limits

This limitation is not unique to AI systems.

All computational systems operate under finite resources and
physical constraints.

Increasing computational power does not eliminate the
fundamental problem of search space growth.

As the search space grows, the amount of computation required
to explore it grows as well.

Beyond a certain point, there will always exist regions that
cannot be explored within practical limits, regardless of
improvements in computational power.

Therefore, reducing the search space is often more effective
than increasing computational power.

---

## Physical Constraints and Search Spaces

According to modern physics, the speed of information cannot
exceed the speed of light.

As a result, every physical computation is ultimately
constrained by finite information transfer rates and finite
computational resources.

Increasing the number of computers does not eliminate this
constraint.

Distributed computations must eventually exchange, combine,
and interpret results, and those processes are themselves
subject to physical limits.

When the search space becomes sufficiently large, some areas
become unreachable within practical computational limits.

This is not merely a limitation of current AI systems.

It is a consequence of finite computational resources
operating under physical laws.

The solution is not to search harder.

The solution is not to build larger systems indefinitely.

The solution is to reduce the search space.

---

# Part III. Knowledge Bases

## Shared Knowledge

Nimfsoft projects maintain shared knowledge bases.

Examples include:

* failure-model.md
* style-guide.md

These documents encode project-specific knowledge and reduce
the amount of context that must be reconstructed during each
review.

---

## Project Knowledge

Each project may additionally maintain:

* Architecture documents
* Non-normative Design and Implementation manuscripts when actively maintained
* Historical records
* Review procedures

Examples:

* architecture/architecture-principles.md
* architecture/package-boundaries.md
* design-and-implementation-of-clair.md
* design-and-implementation-of-spectra.md

---

# Part IV. Recommended Review Sequence

1. Build and test review
2. Architecture scope and overdesign review
3. Failure model review
4. Lifecycle review
5. Ownership review
6. Memory and resource review
7. Concurrency review
8. API contract review
9. Documentation ownership, duplication, and excess review

Each pass should focus on a single class of problems.

---

# Part V. Future Work

The long-term goal is to establish repeatable workflows that
allow a small number of developers to effectively manage
large software projects through a combination of:

* Human judgment
* AI assistance
* Shared knowledge bases
* Project-specific workflows

The objective is not full automation.

The objective is effective human-AI collaboration.
