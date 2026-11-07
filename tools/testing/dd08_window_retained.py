#!/usr/bin/env python3
# Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
# STRICTLY CONFIDENTIAL & PROPRIETARY
"""Owned, opt-in Window or direct Candidate Massif phase observations.

Requested-live allocations, estimated overhead and Ada designated payload are
distinct. None is native allocator arena retention or RSS. Each field count
uses a separate process; disjoint allocation leaves retain complete stacks
rather than adding inclusive ancestor totals or guessing ownership.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import time

sys.dont_write_bytecode = True
from dd08_native_xcb_scale import launch_xvfb
from dd08_window_capacity import open_display, settle_owned_group

ROOT = Path(__file__).resolve().parents[2]
PHASES = ("io-warmup", "runtime-session", "empty-window", "attached",
          "prepared-settled", "warm128", "window-session-closed",
          "runtime-display-closed", "fixture-scope-closed")


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def source_state():
    names = subprocess.check_output(
        ["git", "ls-files", "--cached", "--others", "--exclude-standard",
         "src", "tests", "tools", "*.gpr", "Rakefile"], cwd=ROOT, text=True
    ).splitlines()
    return {name: digest(ROOT / name) for name in names
            if (ROOT / name).is_file()}


def parse_phase(line, count):
    values = [value.strip() for value in line.split("|")]
    if (len(values) != 12 or values[0] != "DD08_RETAINED" or
            values[1] not in PHASES or values[-1] not in ("TRUE", "FALSE")):
        raise RuntimeError("Malformed retained-phase observation")
    keys = ("fields", "window_designated_bytes", "snapshots", "geometry_snapshots",
            "snapshot_designated_bytes", "used_boxes", "live_layouts",
            "live_paragraph_resources", "provider_references")
    row = dict(zip(keys, map(int, values[2:-1])))
    if row["fields"] != count or any(value < 0 for value in row.values()):
        raise RuntimeError("Invalid retained-phase counters")
    row.update(phase=values[1], admitted=values[-1] == "TRUE")
    if row["phase"] in ("prepared-settled", "warm128"):
        if (row["snapshots"] != count or row["geometry_snapshots"] != count or
                row["used_boxes"] != 0 or row["live_layouts"] != 2 * count or
                (count and (not row["admitted"] or
                            row["snapshot_designated_bytes"] == 0))):
            raise RuntimeError("Unproven retained presentation inventory")
    if row["phase"] in ("window-session-closed", "runtime-display-closed", "fixture-scope-closed"):
        if any(row[key] for key in keys[1:-1]):
            raise RuntimeError("Window payload survived normal teardown")
        if row["phase"] in ("runtime-display-closed", "fixture-scope-closed") and row["provider_references"]:
            raise RuntimeError("Provider reference survived final teardown")
    return row

CANDIDATE_PHASES = (
    "io-warmup", "candidate-root-baseline", "candidate-field-attached",
    "initial-captured", "initial-prepared", "initial-published",
    "initial-completed", "initial-settled", "initial-disposed",
    "replacement-selection", "replacement-captured", "replacement-prepared",
    "replacement-published", "replacement-completed", "replacement-settled",
    "replacement-disposed", "candidate-root-finalized", "candidate-scope-exited")


def parse_candidate_phase(line):
    values = [value.strip() for value in line.split("|")]
    if (len(values) != 14 or values[0] != "DD08_CANDIDATE" or
            values[1] not in CANDIDATE_PHASES):
        raise RuntimeError("Malformed Candidate phase")
    keys = ("candidate_designated_bytes", "owned_present", "owned_geometry",
            "owned_designated_bytes", "owned_boxes", "published_present",
            "published_geometry", "published_designated_bytes",
            "published_boxes", "live_layouts", "live_paragraph_resources",
            "provider_references")
    flags = {"owned_present", "owned_geometry", "published_present",
             "published_geometry"}
    row = {"phase": values[1]}
    for key, value in zip(keys, values[2:]):
        if key in flags:
            if value not in ("TRUE", "FALSE"):
                raise RuntimeError("Malformed Candidate flag")
            row[key] = value == "TRUE"
        else:
            row[key] = int(value)
            if row[key] < 0:
                raise RuntimeError("Negative Candidate inventory")
    for owner in ("owned", "published"):
        if not row[owner + "_present"] and any(
                row[owner + suffix] for suffix in
                ("_geometry", "_designated_bytes", "_boxes")):
            raise RuntimeError("Absent Candidate presentation has payload")
        if row[owner + "_present"] and not row[owner + "_designated_bytes"]:
            raise RuntimeError("Live Candidate presentation lacks payload")
    if row["owned_present"] and not row["candidate_designated_bytes"]:
        raise RuntimeError("Presentation lacks Candidate owner")
    phase = row["phase"]
    candidate_live = phase.endswith(
        ("-captured", "-prepared", "-published", "-completed", "-settled"))
    if bool(row["candidate_designated_bytes"]) != candidate_live:
        raise RuntimeError("Wrong Candidate lifetime phase")
    expected_owned = phase in ("initial-prepared", "replacement-prepared",
                               "replacement-published", "replacement-completed")
    expected_published = phase in (
        "initial-published", "initial-completed", "initial-settled",
        "initial-disposed", "replacement-selection", "replacement-captured",
        "replacement-prepared", "replacement-published", "replacement-completed",
        "replacement-settled", "replacement-disposed")
    if (row["owned_present"] != expected_owned or
            row["published_present"] != expected_published):
        raise RuntimeError("Candidate publication ownership mismatch")
    if row["owned_present"] != row["owned_geometry"] or (
            row["published_present"] != row["published_geometry"]):
        raise RuntimeError("Candidate visible geometry missing")
    if (bool(row["owned_boxes"]) != (phase == "replacement-prepared") or
            bool(row["published_boxes"]) != (phase in (
                "replacement-published", "replacement-completed",
                "replacement-settled", "replacement-disposed"))):
        raise RuntimeError("Candidate replacement range inventory mismatch")
    if phase in ("candidate-root-finalized", "candidate-scope-exited"):
        if any(row[key] for key in keys):
            raise RuntimeError("Candidate resources survived fixture teardown")
    return row


BOX_CANDIDATE_PHASES = (
    "io-warmup", "box-root-baseline", "box-attached", "candidate-created",
    "captured", "prepared", "published", "completed", "settled", "disposed",
    "box-root-finalized", "box-scope-exited")


def parse_box_candidate_phase(line, count):
    values = [value.strip() for value in line.split("|")]
    if (len(values) != 11 or values[0] != "DD08_BOX_CANDIDATE" or
            values[1] not in BOX_CANDIDATE_PHASES):
        raise RuntimeError("Malformed Box Candidate phase")
    keys = ("children", "candidate_designated_bytes", "captured_count",
            "parent_holds", "live_slot_holds", "live_child_candidates",
            "live_layouts", "live_paragraph_resources", "provider_references")
    row = dict(zip(keys, map(int, values[2:])))
    if count not in (0, 1, 30, 256) or row["children"] != count or any(
            value < 0 for value in row.values()):
        raise RuntimeError("Invalid Box Candidate inventory")
    phase = values[1]
    live = phase in ("candidate-created", "captured", "prepared", "published",
                     "completed", "settled")
    captured = live and phase != "candidate-created"
    owns_children = phase in ("captured", "prepared", "published", "completed")
    if (bool(row["candidate_designated_bytes"]) != live or
            row["captured_count"] != (count if captured else 0) or
            row["parent_holds"] != int(owns_children) or
            row["live_slot_holds"] != (count if owns_children else 0) or
            row["live_child_candidates"] != (count if owns_children else 0)):
        raise RuntimeError("Box Candidate lifetime/ownership mismatch")
    if phase in ("box-root-finalized", "box-scope-exited") and any(
            row[key] for key in keys[1:]):
        raise RuntimeError("Box Candidate resources survived fixture teardown")
    row["phase"] = phase
    return row


SELECTION_PHASES = (
    "io-warmup", "runtime-ready", "attached", "cold-inflight", "cold-settled",
    "warm", "hidden-inflight", "hidden-settled", "hidden-warm",
    "fixture-closed", "scope-closed")


def parse_selection_phase(line):
    values = [part.strip() for part in line.split("|")]
    if (len(values) != 7 or values[0] != "DD08_SELECTION_RETAINED" or
            values[1] not in SELECTION_PHASES or
            any(not re.fullmatch(r"[0-9]+", value) for value in values[2:])):
        raise RuntimeError("Malformed actual Selection retained phase")
    row = dict(zip(("census", "live_widget_holds", "live_layouts",
                    "live_paragraph_resources", "provider_references"),
                   map(int, values[2:])))
    row["phase"] = values[1]
    attached = values[1] in SELECTION_PHASES[2:9]
    if row["census"] != (38 if attached else 0):
        raise RuntimeError("Actual Selection retained census changed")
    if values[1] in ("fixture-closed", "scope-closed") and any(
            row[key] for key in ("live_widget_holds", "live_layouts",
                                 "live_paragraph_resources", "provider_references")):
        raise RuntimeError("Actual Selection retained inventory survived teardown")
    return row


DEMO_PAGES = (
    "OVERVIEW_PAGE", "BASICS_PAGE", "TEXT_EDITOR_PAGE", "SELECTION_PAGE",
    "PROGRESS_SCROLL_PAGE", "LIST_PAGE", "IMAGES_PAGE", "LAYOUTS_PAGE",
    "MENUS_DIALOGS_PAGE", "THEME_PAGE", "TAB_VIEW_PAGE", "FRAMEWORK_PAGE")
DEMO_PHASES = (("native-ready", "NONE"), ("list-materialized", "NONE")) + tuple(
    (phase, page) for page in DEMO_PAGES for phase in ("cold", "warm")) + (
        ("overview-restored", "NONE"), ("application-closed", "NONE"))
DEMO_OBSERVER_INPUTS = (
    "guiyom-demo.gpr", "guiyom_diagnostic_observers.gpr",
    "demo/main.adb", "demo/guiyom-widget-demo_tree_audit.ads",
    "demo/guiyom-widget-demo_tree_audit.adb",
    "tests/guiyom_test_heap_snapshot.ads", "tests/guiyom_test_thread_cpu.ads",
    "tests/platform/linux_freebsd/guiyom_test_heap_snapshot.adb",
    "tests/platform/linux_freebsd/guiyom_test_thread_cpu.adb",
    "tests/platform/linux_freebsd/guiyom-test-heap-snapshot.c",
    "tests/platform/linux_freebsd/guiyom-test-thread-cpu.c")


# These are the only runtime assets staged by the Demo build. The canonical
# logo lives outside demo/, so source enumeration alone is insufficient.
DEMO_ASSETS = (
    ("assets/guiyom-logo.svg", "guiyom-logo.svg"),
    ("demo/sample.png", "sample.png"),
    ("demo/text-editor-sample.txt", "text-editor-sample.txt"))


def demo_asset_digest(path):
    """Reject aliases/escapes, including symlinked asset parent directories."""
    root = ROOT.resolve()
    try:
        relative = path.relative_to(root)
    except ValueError as error:
        raise RuntimeError("Demo asset outside project") from error
    if ".." in relative.parts:
        raise RuntimeError("Demo asset outside project")
    current = root
    for part in relative.parts:
        current = current / part
        if current.is_symlink():
            raise RuntimeError("Symlinked Demo asset path")
    if not path.is_file() or path.resolve() != path:
        raise RuntimeError("Missing or non-regular Demo asset")
    return digest(path)


def demo_asset_state(binary):
    """Exact source/staged pairs, checked before launch and before acceptance."""
    validate_binary(binary, binary.parent.name, "demo")
    root = ROOT.resolve()
    state = {}
    for source, name in DEMO_ASSETS:
        canonical = root / source
        staged = binary.parent / "demo" / name
        expected = demo_asset_digest(canonical)
        actual = demo_asset_digest(staged)
        if actual != expected:
            raise RuntimeError("Demo staged asset differs from canonical source: " + name)
        state[source] = dict(staged=str(staged.relative_to(root)), sha256=expected)
    return state


def demo_source_state():
    """Fence actual Demo and its non-installed native diagnostic observers."""
    state = source_state()
    names = subprocess.check_output(
        ["git", "ls-files", "--cached", "--others", "--exclude-standard", "demo"],
        cwd=ROOT, text=True).splitlines()
    state.update({name: digest(ROOT / name) for name in names
                  if (ROOT / name).is_file()})
    for source, _ in DEMO_ASSETS:
        state[source] = demo_asset_digest(ROOT.resolve() / source)
    if any(name not in state for name in DEMO_OBSERVER_INPUTS):
        raise RuntimeError("Missing Demo/diagnostic observer source input")
    return state


def demo_snapshot_name(phase, page):
    if (phase, page) not in DEMO_PHASES:
        raise RuntimeError("Unknown Demo phase/page filename")
    return phase + ("-" + page if page != "NONE" else "") + ".massif"


def parse_demo_output(text, snapshot_names):
    """Require one complete fixed-workload run; never infer vendor teardown zero."""
    rows = []
    passed = False
    workload = None
    for line in text.splitlines():
        if line.startswith("DD08_DEMO_WORKLOAD|"):
            values = [part.strip() for part in line.split("|")]
            if (workload is not None or rows or passed or len(values) != 4 or
                    any(not re.fullmatch(r"[0-9]+", value) for value in values[1:])):
                raise RuntimeError("Malformed/duplicate Demo workload")
            width, height, warm = map(int, values[1:])
            if not (0 < width <= 2**63 - 1 and 0 < height <= 2**63 - 1 and warm == 128):
                raise RuntimeError("Invalid Demo workload dimensions/count")
            workload = dict(client_width=width, client_height=height,
                            warm_prepare_calls_per_page=warm)
        elif line == "DD08_DEMO_HEAP_PASS":
            if passed or len(rows) != len(DEMO_PHASES):
                raise RuntimeError("Duplicate or premature Demo heap PASS")
            passed = True
        elif line.startswith("DD08_DEMO_HEAP|"):
            values = [part.strip() for part in line.split("|")]
            if workload is None or passed or len(values) != 7:
                raise RuntimeError("Malformed or post-PASS Demo heap phase")
            phase, page = values[1:3]
            if len(rows) >= len(DEMO_PHASES) or (phase, page) != DEMO_PHASES[len(rows)]:
                raise RuntimeError("Missing/reordered Demo phase/page")
            if any(not re.fullmatch(r"-?[0-9]+", value) for value in values[3:]):
                raise RuntimeError("Malformed Demo counters")
            descendants, list_rows, axes, warm = map(int, values[3:])
            if phase == "application-closed":
                if (descendants, list_rows, axes, warm) != (-1, -1, -1, 0):
                    raise RuntimeError("Closed Demo census must remain unqueried")
            else:
                if (not 0 <= list_rows <= 256 or descendants != 466 + list_rows or
                        descendants > 512 or axes != 16 or
                        warm != (128 if phase == "warm" else 0)):
                    raise RuntimeError("Invalid actual Demo census/workload")
                if phase != "native-ready":
                    if list_rows == 0:
                        raise RuntimeError("Actual Demo List was not materialized")
                    if rows and len(rows) > 1 and (
                            descendants, list_rows, axes) != tuple(
                                rows[1][key] for key in
                                ("descendants", "list_rows", "physical_axes")):
                        raise RuntimeError("Actual Demo materialized graph changed")
            rows.append(dict(phase=phase, page=page, descendants=descendants,
                             list_rows=list_rows, physical_axes=axes,
                             warm_calls=warm,
                             snapshot=demo_snapshot_name(phase, page)))
        elif (line == "DD08_ADMISSION_PROBE_GREEN_PASS" or
              line.startswith("DD08_DEMO_") or "DD08_RETAINED_FAIL" in line or
              (line.startswith("DD08_ADMISSION_") and "FAIL" in line)):
            raise RuntimeError("Unexpected Demo mode/failure marker")
    if workload is None or not passed or len(rows) != len(DEMO_PHASES):
        raise RuntimeError("Missing Demo heap phases or terminal PASS")
    expected = {row["snapshot"] for row in rows}
    if len(snapshot_names) != len(expected) or set(snapshot_names) != expected:
        raise RuntimeError("Missing/extra Demo snapshot filename")
    return dict(workload=workload, phases=rows)


DEMO_SNAPSHOT_BYTES = 64 * 1024**2
DEMO_SNAPSHOT_TOTAL_BYTES = 256 * 1024**2


def check_demo_output_budget(output):
    """Bound live output before parsing; incomplete snapshots are allowed in flight."""
    allowed = {demo_snapshot_name(*pair) for pair in DEMO_PHASES}
    total = 0
    count = 0
    for snapshot in output.glob("*.massif"):
        count += 1
        if (count > len(DEMO_PHASES) or snapshot.name not in allowed or
                snapshot.is_symlink() or not snapshot.is_file()):
            raise RuntimeError("Unexpected Demo snapshot output")
        size = snapshot.stat().st_size
        total += size
        if size > DEMO_SNAPSHOT_BYTES or total > DEMO_SNAPSHOT_TOTAL_BYTES:
            raise RuntimeError("Demo snapshot output budget exceeded")
    for name, limit in (("lifetime.out", 128), ("stdout.log", 8), ("valgrind.log", 8)):
        file = output / name
        if file.exists() and file.stat().st_size > limit * 1024**2:
            raise RuntimeError("Profiler output budget exceeded")


def validate_binary(binary, profile, scope):
    expected = "guiyom-demo" if scope == "demo" else "guiyom-unit-tests"
    if scope == "demo":
        binary = binary.resolve()
        try:
            parts = binary.relative_to(ROOT.resolve()).parts
        except ValueError:
            parts = ()
        if (len(parts) != 5 or parts[:2] != ("build", "bin") or
                parts[3:] != (profile, "guiyom-demo")):
            raise ValueError("Expected canonical build/bin/<target>/<profile>/guiyom-demo")
    if (profile not in ("debug", "release") or
            not binary.is_relative_to(ROOT / "build") or not binary.is_file() or
            binary.name != expected or binary.parent.name != profile):
        raise ValueError("Expected the built project-owned " + expected + " executable")


def recorded_heap_samples(text):
    """Profiler-recorded whole-process samples, not an exact allocation peak."""
    blocks = re.split(r"(?m)(?=^snapshot=)", text)[1:]
    samples = []
    for block in blocks:
        def one(name):
            values = re.findall(r"(?m)^" + name + r"=([0-9]+)$", block)
            if len(values) != 1:
                raise RuntimeError("Malformed lifetime sample " + name)
            return int(values[0])
        samples.append(dict(snapshot=one("snapshot"), time=one("time"),
                            requested_live_bytes=one("mem_heap_B")))
    if not samples:
        raise RuntimeError("Missing lifetime heap samples")
    return dict(samples=samples,
                maximum_recorded_requested_live_bytes=max(
                    sample["requested_live_bytes"] for sample in samples),
                qualification="recorded whole-process samples; not an exact transient peak")


def retained_counts(scope, counts):
    if scope not in ("window", "candidate", "box-candidate", "selection", "demo"):
        raise ValueError("Unknown retained observation scope")
    if scope == "demo":
        if counts is not None:
            raise ValueError("Demo scope has a fixed workload; explicit counts are forbidden")
        return [1]
    allowed = ((1,) if scope == "selection" else
               (0, 1, 30, 256) if scope == "box-candidate" else (0, 1, 64))
    counts = list(allowed) if counts is None else counts
    if not counts or len(set(counts)) != len(counts) or any(
            count not in allowed for count in counts):
        raise ValueError("Invalid or duplicate counts for retained scope")
    return counts


def parse_massif_snapshot(text):
    """Return disjoint requested-live leaf allocations, never inclusive sums."""
    def scalar(name):
        values = re.findall(r"(?m)^" + re.escape(name) + r"=(\d+)$", text)
        if len(values) != 1:
            raise RuntimeError("Expected one snapshot scalar: " + name)
        return int(values[0])
    if text.count("heap_tree=detailed") != 1:
        raise RuntimeError("Expected exactly one detailed heap tree")
    heap = scalar("mem_heap_B")
    extra = scalar("mem_heap_extra_B")
    stack_bytes = scalar("mem_stacks_B")
    roots, active = [], []
    for line in text.splitlines():
        match = re.fullmatch(r"( *)n(\d+): (\d+) (.*)", line)
        if not match:
            continue
        depth, children, size, frame = (len(match[1]), int(match[2]),
                                        int(match[3]), match[4])
        if depth > len(active):
            raise RuntimeError("Discontinuous Massif allocation tree")
        active = active[:depth]
        node = dict(bytes=size, declared_children=children,
                    frame=frame, children=[])
        if depth:
            active[-1]["children"].append(node)
        else:
            roots.append(node)
        active.append(node)
    if len(roots) != 1 or roots[0]["bytes"] != heap:
        raise RuntimeError("Massif root differs from requested-live heap")
    leaves = []
    def visit(node, parents):
        if len(node["children"]) != node["declared_children"]:
            raise RuntimeError("Truncated Massif child inventory")
        path = parents + [node["frame"]]
        if node["children"]:
            if sum(child["bytes"] for child in node["children"]) != node["bytes"]:
                raise RuntimeError("Massif child bytes do not partition parent")
            for child in node["children"]:
                visit(child, path)
        else:
            leaves.append(dict(requested_live_bytes=node["bytes"], stack=path,
                               incomplete_symbols=any("???" in f for f in path),
                               aggregated=("below massif" in node["frame"])))
    visit(roots[0], [])
    if sum(leaf["requested_live_bytes"] for leaf in leaves) != heap:
        raise RuntimeError("Massif disjoint leaves do not cover live heap")
    return dict(requested_live_bytes=heap, estimated_overhead_bytes=extra,
                instrumented_stack_bytes=stack_bytes, leaves=leaves)


def write_receipt(path, receipt):
    temporary = path.with_suffix(".pending")
    temporary.write_text(json.dumps(receipt, indent=2) + "\n")
    temporary.replace(path)


def run_count(binary, profile, count, output, valgrind, scope="window"):
    if scope not in ("window", "candidate", "box-candidate", "selection", "demo"):
        raise ValueError("Unknown retained observation scope")
    if scope == "demo":
        validate_binary(binary.resolve(), profile, scope)
        if count != 1:
            raise ValueError("Demo scope has one fixed workload")
    output.mkdir()
    receipt = dict(status="running", profile=profile, fields=count,
                   phases=[], cleanup_errors=[], test_exit=None, xvfb_exit=None,
                   scope=("one actual Window, fresh process; no Candidate phase claims"
                          if scope == "window" else
                          ("direct Box Candidate/Root_Endpoint fixture, not Window admission; "
                           "256 children plus Box is 257 Widgets"
                           if scope == "box-candidate" else
                           "direct Candidate/Root_Endpoint fixture, not a Window")),
                   observer="synchronous installed Valgrind client request; vgdb disabled",
                   units={"requested_live_bytes": "Massif whole-process requested live heap",
                          "estimated_overhead_bytes": "Massif estimate, not allocator arenas",
                          "designated_bytes": "actual Ada object payload, not malloc charge"})
    if scope == "box-candidate":
        receipt["children"] = receipt.pop("fields")
    if scope == "selection":
        receipt.pop("fields")
        receipt["scope"] = (
            "one actual 38-Widget Selection Window, fresh Reference process; "
            "whole-process requested-live heap, not per-owner capacity inventory")
        receipt["warm_prepare_calls_per_mode"] = 128
        receipt["live_widget_holds_scope"] = (
            "sum over the inventoried fixture nodes only, not process-wide holds; "
            "zero census phases do not enumerate the retained Runtime/Window")
        receipt["sampling"] = (
            "first observed off-root Provider operation in each whole-root transition; "
            "hidden-transition callback may belong to another page; sampled state is not a peak")
    if scope == "demo":
        receipt.pop("fields")
        receipt["scope"] = (
            "actual assembled Demo, fresh native process and fixed twelve-page workload; "
            "whole-process requested-live heap, not per-Window/vendor leak accounting")
        receipt["warm_prepare_calls_per_page"] = 128
        receipt["physical_axes_scope"] = "physical census includes manual axis; not guarded-axis count"
        receipt["closed_inventory"] = "-1 means not queried after main cleanup, not zero retained heap"
        receipt["sampling"] = "synchronous settled phase snapshots; no transient peak claim"
        receipt["call_tree"] = (
            "Massif 0.1% threshold aggregates small allocation branches; exact root "
            "requested-live bytes and disjoint partition retained; no fine attribution claim")
        receipt["snapshot_budget"] = dict(files=len(DEMO_PHASES),
                                           individual_bytes=DEMO_SNAPSHOT_BYTES,
                                           total_bytes=DEMO_SNAPSHOT_TOTAL_BYTES)
    path = output / "receipt.json"
    write_receipt(path, receipt)
    server = process = None
    previous = {}
    def request_cancel(signum, _frame):
        # Cooperative cancellation cannot interrupt an ownership release or
        # terminal receipt write. The bounded wait loop observes it promptly.
        receipt["interrupted_signal"] = signum
    try:
        for sig in (signal.SIGINT, signal.SIGTERM):
            previous[sig] = signal.signal(sig, request_cancel)
        read_sources = demo_source_state if scope == "demo" else source_state
        before = read_sources()
        binary_before = digest(binary)
        receipt.update(source_sha256=before, binary_sha256=binary_before)
        if scope == "demo":
            receipt["runtime_assets"] = demo_asset_state(binary)
        if "interrupted_signal" in receipt:
            raise RuntimeError("Retained run cancelled before launch")
        env = os.environ.copy()
        for key in ("DISPLAY", "WAYLAND_DISPLAY", "XAUTHORITY",
                    "DBUS_SESSION_BUS_ADDRESS", "DBUS_SESSION_BUS_PID",
                    "SESSION_MANAGER"):
            env.pop(key, None)
        for key, name in (("HOME", "home"), ("XDG_CONFIG_HOME", "config"),
                          ("XDG_DATA_HOME", "data"), ("XDG_CACHE_HOME", "cache"),
                          ("XDG_RUNTIME_DIR", "runtime"), ("TMPDIR", "tmp")):
            directory = output / name
            directory.mkdir(mode=0o700)
            env[key] = str(directory)
        env["TMP"] = env["TEMP"] = env["TMPDIR"]
        env["XDG_SESSION_TYPE"] = "x11"
        env["GUIYOM_DD08_MASSIF_DIR"] = str(output)
        lifetime = output / "lifetime.out"
        with (output / "xvfb.log").open("wb") as xvfb, \
             (output / "stdout.log").open("wb") as stdout, \
             (output / "valgrind.log").open("wb") as stderr:
            server, display = launch_xvfb(xvfb)
            open_display(display)
            if server.poll() is not None:
                raise RuntimeError("Owned Xvfb exited before sampling")
            env["DISPLAY"] = display
            command = [valgrind, "--tool=massif", "--time-unit=B",
                       "--threshold=0.1" if scope == "demo" else "--threshold=0",
                       "--depth=64", "--stacks=no",
                       "--max-snapshots=100", "--detailed-freq=100", "--vgdb=no",
                       "--massif-out-file=" + str(lifetime), str(binary),
                       *(["--dd08-demo-retained-probe"] if scope == "demo" else
                         ["--dd08-window-retained-probe", str(count)]
                         if scope == "window" else
                         (["--dd08-box-candidate-retained-probe", str(count)]
                          if scope == "box-candidate" else
                          ["--dd08-selection-retained-probe"] if scope == "selection" else
                          ["--dd08-candidate-retained-probe"]))]
            receipt["command"] = command
            if scope == "demo" and demo_asset_state(binary) != receipt["runtime_assets"]:
                raise RuntimeError("Demo runtime assets changed before launch")
            process = subprocess.Popen(
                command, cwd=ROOT, env=env, stdin=subprocess.DEVNULL,
                stdout=stdout, stderr=stderr, start_new_session=True)
            deadline = time.monotonic() + 900
            while process.poll() is None:
                if "interrupted_signal" in receipt:
                    raise RuntimeError("Retained run cancelled")
                if time.monotonic() > deadline:
                    raise RuntimeError("Retained process deadline exceeded")
                if server.poll() is not None:
                    raise RuntimeError("Owned Xvfb exited during sampling")
                for name, limit in (("lifetime.out", 128), ("stdout.log", 8),
                                    ("valgrind.log", 8)):
                    file = output / name
                    if file.exists() and file.stat().st_size > limit * 1024**2:
                        raise RuntimeError("Profiler output budget exceeded")
                if scope == "demo":
                    check_demo_output_budget(output)
                if shutil.disk_usage(output).free < 2 * 1024**3:
                    raise RuntimeError("Insufficient retained-probe output space")
                time.sleep(.1)
            receipt["test_exit"] = process.returncode
        if scope == "demo":
            check_demo_output_budget(output)
        text = (output / "stdout.log").read_text(errors="strict")
        if (process.returncode != 0 or "DD08_RETAINED_FAIL|" in text or
                (scope != "demo" and
                 "Result: [SUCCESS] All test cases passed." not in text)):
            raise RuntimeError("Retained child failed; inspect its output logs")
        if scope == "demo":
            demo = parse_demo_output(text, [file.name for file in output.glob("*.massif")])
            receipt["workload"] = demo["workload"]
            rows = demo["phases"]
            expected_phases = tuple(phase for phase, _ in DEMO_PHASES)
        elif scope == "selection":
            rows = [parse_selection_phase(line) for line in text.splitlines()
                    if line.startswith("DD08_SELECTION_RETAINED|")]
            expected_phases = SELECTION_PHASES
        elif scope == "window":
            rows = [parse_phase(line, count) for line in text.splitlines()
                    if line.startswith("DD08_RETAINED|")]
            expected_phases = PHASES
        elif scope == "box-candidate":
            rows = [parse_box_candidate_phase(line, count)
                    for line in text.splitlines()
                    if line.startswith("DD08_BOX_CANDIDATE|")]
            expected_phases = BOX_CANDIDATE_PHASES
        else:
            rows = [parse_candidate_phase(line) for line in text.splitlines()
                    if line.startswith("DD08_CANDIDATE|")]
            expected_phases = CANDIDATE_PHASES
        if tuple(row["phase"] for row in rows) != expected_phases:
            raise RuntimeError("Missing/reordered retained phase")
        if scope == "box-candidate" and len({
                row["candidate_designated_bytes"] for row in rows
                if row["candidate_designated_bytes"]}) != 1:
            raise RuntimeError("Box Candidate designated size changed between phases")
        for row in rows:
            if row["phase"] != "io-warmup":
                snapshot = output / (row["snapshot"] if scope == "demo" else row["phase"] + ".massif")
                if (not snapshot.is_file() or snapshot.stat().st_size > 64 * 1024**2 or
                        (scope == "demo" and snapshot.is_symlink())):
                    raise RuntimeError("Missing/oversized retained snapshot")
                row["massif"] = parse_massif_snapshot(
                    snapshot.read_text(errors="strict"))
                known_payload = (
                    None if scope in ("selection", "demo") else
                    row["snapshot_designated_bytes"] + row["window_designated_bytes"]
                    if scope == "window" else
                    row["candidate_designated_bytes"] if scope == "box-candidate" else
                    row["candidate_designated_bytes"] + row["owned_designated_bytes"]
                    + row["published_designated_bytes"])
                if known_payload is not None and row["massif"]["requested_live_bytes"] < known_payload:
                    raise RuntimeError("Massif heap smaller than known live payload")
                row["snapshot_sha256"] = digest(snapshot)
            receipt["phases"].append(row)
        if scope in ("selection", "demo"):
            receipt["recorded_heap_samples"] = recorded_heap_samples(
                lifetime.read_text(errors="strict"))
        if scope == "demo" and demo_asset_state(binary) != receipt["runtime_assets"]:
            raise RuntimeError("Demo runtime assets changed during sampling")
        if read_sources() != before or digest(binary) != binary_before:
            raise RuntimeError("Retained source/binary changed during sampling")
        if "interrupted_signal" in receipt:
            raise RuntimeError("Retained run cancelled before acceptance")
        receipt["status"] = "passed"
    except BaseException as error:
        receipt["status"] = "failed"
        receipt["error"] = repr(error)
    finally:
        for label, owned in (("test", process), ("xvfb", server)):
            if owned is not None:
                try:
                    receipt[label + "_exit"] = settle_owned_group(owned)
                except BaseException as error:
                    receipt["cleanup_errors"].append(label + ": " + repr(error))
        if scope == "demo" and "runtime_assets" in receipt:
            try:
                receipt["runtime_assets_unchanged"] = (
                    demo_asset_state(binary) == receipt["runtime_assets"])
                if not receipt["runtime_assets_unchanged"]:
                    raise RuntimeError("Demo runtime assets changed before final receipt")
            except BaseException as error:
                receipt["runtime_assets_unchanged"] = False
                receipt["cleanup_errors"].append("asset fence: " + repr(error))
        for name in ("stdout.log", "valgrind.log", "xvfb.log", "lifetime.out"):
            try:
                if (output / name).is_file():
                    receipt.setdefault("output_sha256", {})[name] = digest(output / name)
            except BaseException as error:
                receipt["cleanup_errors"].append("output seal: " + repr(error))
        if (receipt["cleanup_errors"] or receipt["xvfb_exit"] != 0 or
                "interrupted_signal" in receipt):
            receipt["status"] = "failed"
        try:
            write_receipt(path, receipt)
            if "interrupted_signal" in receipt and receipt["status"] == "passed":
                receipt["status"] = "failed"
                write_receipt(path, receipt)
        except OSError as error:
            receipt["status"] = "failed"
            print("Retained receipt failure: " + repr(error) +
                  "; primary=" + str(receipt.get("error")) +
                  "; cleanup=" + repr(receipt["cleanup_errors"]), file=sys.stderr)
            raise
        finally:
            for sig, handler in previous.items():
                signal.signal(sig, handler)
    if receipt["status"] != "passed":
        raise RuntimeError("Retained run failed; inspect " + str(path))
    if scope == "demo":
        print(f"DD08_RETAINED_PASS scope=demo profile={profile}", flush=True)
    else:
        count_label = "children" if scope == "box-candidate" else "fields"
        print(f"DD08_RETAINED_PASS scope={scope} {count_label}={count} profile={profile}",
              flush=True)
    return receipt


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--binary", type=Path, required=True)
    parser.add_argument("--profile", choices=("debug", "release"), required=True)
    parser.add_argument("--scope", choices=("window", "candidate", "box-candidate", "selection", "demo"), default="window")
    parser.add_argument("--counts", nargs="+", type=int)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if not sys.platform.startswith(("linux", "freebsd")):
        parser.error("requires installed native Linux/FreeBSD Valgrind and Xvfb")
    binary = args.binary.resolve()
    output = args.output.resolve()
    try:
        validate_binary(binary, args.profile, args.scope)
    except ValueError as error:
        parser.error(str(error))
    if (not output.is_relative_to(ROOT / "build/tmp") or output.exists()
            or any(character.isspace() for character in str(output))):
        parser.error("output must be a fresh build/tmp path without whitespace")
    try:
        args.counts = retained_counts(args.scope, args.counts)
    except ValueError as error:
        parser.error(str(error))
    valgrind = shutil.which("valgrind")
    if not valgrind:
        parser.error("installed Valgrind required; no automatic installation")
    output.mkdir(parents=True)
    if args.scope == "demo":
        run_count(binary, args.profile, 1, output / "demo", valgrind, scope="demo")
    elif args.scope == "candidate":
        run_count(binary, args.profile, 1, output / "candidate", valgrind,
                  scope="candidate")
    else:
        for count in args.counts:
            run_count(binary, args.profile, count, output / str(count), valgrind,
                      scope=args.scope)


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, ValueError, subprocess.TimeoutExpired) as error:
        print("DD08_RETAINED_FAIL: " + str(error), file=sys.stderr)
        sys.exit(1)
