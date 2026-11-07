# History of Guiyom

This document describes the historical background and technical motivations
that led to the development of Guiyom.

Guiyom's development began with an early C GUI toolkit. Its current Ada
architecture was subsequently shaped by work on Nimf, Cim, console input
methods, and investigations into GUI toolkit event-loop failures.

## 2021: Early C GUI Toolkit

The earliest retained development commit, dated 2021-12-26, records the
initial implementation of the Clair GUI toolkit in C, with X11, Pango and
Cairo components. On 2023-08-02, the project was renamed from Clair GUI to
Guiyom and a Skia graphics backend was introduced.

These dates describe the retained development history, not dates of public
source-code release.

## 2022: Wayland Input Method Investigation

While developing input method support for Wayland environments, several
architectural issues were identified in existing Wayland input method
protocols.

On 2022-09-09, the article *"The reality of Wayland input methods in 2022"*
was published.

The investigation highlighted:

* Protocol fragmentation.
* Input context lifecycle problems.
* Repeat-key handling problems.
* Candidate window positioning limitations.
* Lack of compatibility between protocol versions.

These experiences later contributed to the design philosophy behind Cim and
eventually Guiyom.

## 2022: Console Input Method Development

Development of a console input method for Nimf was already underway by 2022.

Evidence includes:

* Source files later released publicly contain copyright notices beginning
  in 2022.
* The functionality was demonstrated publicly in January 2023.

The project was originally known as:

* Cim = Common Input Method.
* nimf-cim = Console Input Method.

Later, `nimf-cim` was renamed to `nimf-cons` to avoid confusion.

## 2023-01: Public Demonstration of Console Input

Nimf 2023.01.14 included `nimf-cim`.

On 2023-01-15, multilingual input on the FreeBSD console was publicly
demonstrated using Nimf 2023.01.14.

This confirmed that console input method development had already reached a
working state before January 2023.

## 2023-01: Birth of Cim

On 2023-01-21, the standalone Cim repository was created.

On 2023-01-28, Cim was publicly introduced on Reddit under the title:

> Introducing the Common Input Method

Cim (Common Input Method) was created to provide a common abstraction layer
between applications and input methods.

## 2023-06: Discovery of the Freeze Problem

During development and testing of Nimf with Cim integration, a severe freeze
problem was discovered.

The issue occurred when:

1. Nimf was running in an X Window environment.
2. The user switched to a virtual console.
3. Input communication stopped responding.

The issue was publicly documented in the Nimf 2023.06.10 release notes.

Investigation suggested that the problem originated from GUI toolkit event-loop
behavior rather than the input method itself.

At that time, two possible long-term solutions were considered:

* Separate GUI functionality into independent processes.
* Develop a new GUI toolkit.

The second option would eventually lead to Guiyom.

## 2024-01: Event Queue Experiment

On 2024-01-27, the article *"Problems and Solutions of Nimf"* documented a
detailed investigation into the freeze problem.

Testing showed that:

* Gtk-based event processing could stop unexpectedly after switching between
  X Window and console environments.
* The same behavior appeared with multiple loop implementations.
* Xlib-only components did not exhibit the problem.

To work around the issue, Gtk plugins were moved into a separate thread and
communicated through event queues using `eventfd`.

The architecture initially appeared successful but eventually failed.

Although unsuccessful, this experiment became an important precursor to later
Guiyom architecture work.

## 2024-03: Persistence of the Problem

Nimf 2024.03.18 continued to list freezes related to:

* X Window ↔ virtual console transitions.
* Console input method execution.

The issue was expected to require a fundamental architectural solution.

## 2025: Public Release of Console Input Method Code

On 2025-02-12, source code related to the Nimf console input method was
publicly released.

The release included:

* Console input method implementation.
* Keyboard handling code.
* Font generation tools.
* Configuration schemas.
* Build scripts.

This release preserved the historical record of the console input method work
that helped motivate later architectural research.

## 2025-11: Emergence of Guiyom Architecture in Private Development

During private development in late 2025, the core Guiyom architecture had
become substantially defined. This date records the development of the
architecture, not its public disclosure.

A key observation emerged from earlier experiments:

GUI toolkits should not require ownership of the application's main loop.

Instead:

* The host application should remain the owner of its main loop.
* GUI logical state may be processed in a caller execution flow after that
  flow establishes an explicit session execution boundary.
* Native display-resource processing should remain separated in a distinct
  display execution boundary.
* GUI events should be delivered through explicit synchronization
  mechanisms.

This work eventually evolved into the Guiyom architecture.

The architecture introduced a separation among:

* A session execution boundary for GUI logical-state access and command
  generation.
* A command channel that transfers commands into a consumer-visible state.
* A display execution boundary for native display-resource processing.

Native display-resource processing maintains its own execution environment,
while GUI logical-state processing does not require moving every operation to
a subsystem-owned flow. Applications may continue to use their existing event
loops; those loops supply processing opportunities rather than the safety
condition for either execution boundary.

This direction later became formalized as the foundation of DCTR and EBRA.

## 2026: Formalization of patents and safety protocols

The architectural ideas were formalized into a series of protocol and design
documents.

### DCTR

Non-blocking command delivery and snapshot recovery.

The design originated from earlier investigations into GUI freezes, blocking
event loops, and recovery from communication failures.

### LCBS

Thread-safe access to GUI logical state from arbitrary execution flows.

This design allows application code to access GUI logical state safely without
requiring ownership of GUI execution contexts.

### EBRA

Main-loop ownership independence and separation of the session and display
execution boundaries.

Applications retain ownership of their event loops. Caller execution flows may
process GUI logical state after establishing a session execution boundary,
while native display resources are processed in a distinct display execution
boundary after command-channel transfer.

### GUI state transition protocol

GUI state transition protocol.

This protocol formalizes GUI state transitions and lifecycle behavior.

Together, these designs form the foundation of Guiyom.

## Summary

The current Guiyom architecture evolved from the early C GUI toolkit and
years of investigation into:

* Input method systems.
* Wayland protocol limitations.
* GUI toolkit event-loop failures.
* Console and desktop integration problems.
* Main-loop ownership issues.

The project evolved from practical attempts to solve real-world failures
observed in Nimf and Cim, eventually becoming an independent GUI toolkit
architecture.
