#!/usr/bin/env python3
# Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
# STRICTLY CONFIDENTIAL & PROPRIETARY
"""FreeBSD-only, owned-Xvfb witness for DD-08 Window Prepared cost stages.

Build the selected native profile first.  Wall timings include all caller work
in the prepared test hook; peak RSS belongs to the entire test process.
Uninstrumented caller CPU is the native calling thread only, excluding other
runtime tasks. Profiler CPU samples are diagnostic only, not native acceptance.
Peak RSS is not a per-Window heap measurement.
Optional Valgrind tools profile the same isolated fixture, not production
builds or a per-Window allocator. Their output is kept under build/tmp/.
"""

import argparse
import ctypes
import ctypes.util
import hashlib
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys
import time

sys.dont_write_bytecode = True

from dd08_native_xcb_scale import launch_xvfb

ROOT = Path(__file__).resolve().parents[2]
EXPECTED_STAGES = (("root2-warm", 2, True),
                   ("root256-warm", 256, True),
                   ("root257-refused", 257, False))


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def parse_stdout(output):
    if "Result: [SUCCESS] All test cases passed." not in output:
        raise RuntimeError("Prepared resource scenario did not pass")
    stages = []
    for line in output.splitlines():
        if not line.startswith("DD08_WINDOW_COST|"):
            continue
        values = [part.strip() for part in line.split("|")]
        if len(values) != 11 or values[-1] not in ("TRUE", "FALSE"):
            raise RuntimeError("Malformed DD-08 cost record")
        (_, name, count, iterations, wall, cpu, resolution, layouts,
         paragraphs, refs, admitted) = values
        stage = dict(name=name, children=int(count), iterations=int(iterations),
                     caller_wall_ns=int(wall), caller_cpu_ns=int(cpu),
                     cpu_reported_resolution_ns=int(resolution),
                     live_layouts=int(layouts),
                     live_paragraph_resources=int(paragraphs),
                     provider_references=int(refs), admitted=admitted == "TRUE")
        if (stage["iterations"] != 128 or stage["caller_wall_ns"] <= 0 or
            stage["caller_cpu_ns"] < 0 or
            stage["cpu_reported_resolution_ns"] <= 0 or any(
            stage[key] < 0 for key in
            ("live_layouts", "live_paragraph_resources", "provider_references")
        )):
            raise RuntimeError("Out-of-bounds DD-08 cost observation")
        stages.append(stage)
    if tuple((s["name"], s["children"], s["admitted"]) for s in stages) != EXPECTED_STAGES:
        raise RuntimeError("Missing, reordered or unproven DD-08 capacity stages")
    return stages


def open_display(display):
    library = ctypes.util.find_library("X11")
    if library is None:
        raise RuntimeError("libX11 unavailable for independent Xvfb handshake")
    xlib = ctypes.CDLL(library)
    xlib.XOpenDisplay.argtypes = [ctypes.c_char_p]
    xlib.XOpenDisplay.restype = ctypes.c_void_p
    xlib.XCloseDisplay.argtypes = [ctypes.c_void_p]
    handle = xlib.XOpenDisplay(display.encode("ascii"))
    if not handle:
        raise RuntimeError("Owned Xvfb refused an independent X11 connection")
    xlib.XCloseDisplay(handle)


def interrupted(signum, _frame):
    # Subsequent signals must not interrupt ownership settlement.
    signal.signal(signal.SIGINT, signal.SIG_IGN)
    signal.signal(signal.SIGTERM, signal.SIG_IGN)
    raise RuntimeError(f"Sampling interrupted by signal {signum}")


def settle_owned_group(process):
    """Stop an owned new-session wrapper and all its same-group children."""
    # Defer catchable termination signals until both the group and wrapper
    # have been settled. Delivery on restoring the mask still fails the run.
    previous_mask = signal.pthread_sigmask(
        signal.SIG_BLOCK, {signal.SIGINT, signal.SIGTERM})
    try:
        try:
            os.killpg(process.pid, signal.SIGTERM)
        except ProcessLookupError:
            pass
        try:
            process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            pass
        # A wrapper can exit before its child. Always settle the original group;
        # checking just wrapper.poll() would leave that child running.
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        process.wait(timeout=10)
        return process.returncode
    finally:
        signal.pthread_sigmask(signal.SIG_SETMASK, previous_mask)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--binary", type=Path, required=True)
    parser.add_argument("--profile", choices=("debug", "release"), required=True)
    parser.add_argument("--runs", type=int, default=3)
    parser.add_argument("--profiler", choices=("callgrind", "massif"),
                        help="opt-in Valgrind instruction/heap profile; requires --runs 1")
    parser.add_argument("--output", type=Path,
                        default=ROOT / "build/tmp/dd08-window-capacity-probe")
    args = parser.parse_args()
    if not sys.platform.startswith("freebsd"):
        parser.error("requires FreeBSD /usr/bin/time -l")
    if not 1 <= args.runs <= 8:
        parser.error("runs must be 1..8")
    if args.profiler is not None and args.runs != 1:
        parser.error("instrumented profiles require exactly one owned process")
    binary = args.binary.resolve()
    if not binary.is_file() or not binary.is_relative_to(ROOT / "build"):
        parser.error("binary must be a prepared project-owned native test executable")
    if not binary.parts[-2] == args.profile or binary.name != "guiyom-unit-tests":
        parser.error("binary profile/name mismatch")
    output = args.output.resolve()
    if not output.is_relative_to(ROOT / "build/tmp"):
        parser.error("output must remain under build/tmp")
    output.mkdir(parents=True, exist_ok=True)
    sources = [ROOT / "guiyom_tests.gpr",
               ROOT / "tests/guiyom_test_thread_cpu.ads",
               ROOT / "tests/platform/linux_freebsd/guiyom_test_thread_cpu.adb",
               ROOT / "tests/platform/linux_freebsd/guiyom-test-thread-cpu.c",
               ROOT / "tests/platform/thread_cpu_unsupported/guiyom_test_thread_cpu.adb",
               ROOT / "src/guiyom/widget/guiyom-widget-window_impl.adb",
               ROOT / "src/guiyom/widget/guiyom-widget-text_field.adb",
               ROOT / "src/guiyom/widget/guiyom-widget-text_field-prepared.adb",
               ROOT / "tests/test_main.adb",
               ROOT / "tests/tests-label_presentation.ads",
               ROOT / "tests/tests-label_presentation.adb",
               ROOT / "tools/testing/dd08_native_xcb_scale.py",
               Path(__file__).resolve()]
    source_before = {str(path.relative_to(ROOT)): digest(path) for path in sources}
    binary_before = digest(binary)
    receipt = dict(status="running", profile=args.profile,
                   profiler=args.profiler, native_cpu_eligible=args.profiler is None,
                   native_cpu_acceptance=False,
                   cleanup_errors=[], source_sha256=source_before,
                   binary_sha256=binary_before, runs=[],
                   units={"caller_wall_ns": "128 repeated caller-side operations",
                          "caller_cpu_ns": "uninstrumented: native caller thread including observer; instrumented: diagnostic only, not native CPU acceptance",
                          "cpu_reported_resolution_ns": "native clock_getres report, not empirical accuracy",
                          "process_maxrss_kib": "FreeBSD whole process; with profiler includes Valgrind itself"})
    suffix = f"-{args.profiler}" if args.profiler is not None else ""
    receipt_path = output / f"{args.profile}{suffix}-receipt.json"
    if receipt_path.exists() or any(output.glob(f"{args.profile}{suffix}-[1-8].*")):
        parser.error("sample output already exists; use a fresh output directory")
    receipt_path.write_text(json.dumps(receipt, indent=2) + "\n")
    previous_handlers = {}
    try:
        for signum in (signal.SIGINT, signal.SIGTERM):
            previous_handlers[signum] = signal.signal(signum, interrupted)
        for trial in range(1, args.runs + 1):
            receipt["active_trial"] = trial
            prefix = output / f"{args.profile}{suffix}-{trial}"
            profiler_path = Path(str(prefix) + ".profile.out")
            command = ["/usr/bin/time", "-l"]
            if args.profiler == "callgrind":
                # Collect only the three 128-call measurement loops, excluding
                # fixture construction and cleanup; the test function's Ada
                # compiler suffix may change, so match by stable local name.
                command += ["valgrind", "--tool=callgrind", "--cache-sim=no",
                            "--branch-sim=no", "--collect-atstart=no",
                            "--toggle-collect=*measure_steady_phase*",
                            "--callgrind-out-file=" + str(profiler_path)]
            elif args.profiler == "massif":
                command += ["valgrind", "--tool=massif", "--time-unit=B",
                            "--max-snapshots=150", "--detailed-freq=1",
                            "--massif-out-file=" + str(profiler_path)]
            command += [str(binary), "--dd08-window-capacity-probe"]
            server = None
            server_exit = None
            alive = False
            preflight = False
            with prefix.with_suffix(".xvfb.log").open("wb") as xvfb:
                try:
                    server, display = launch_xvfb(xvfb)
                    time.sleep(0.25)
                    if server.poll() is not None:
                        raise RuntimeError("Owned Xvfb exited before client admission")
                    open_display(display)
                    if server.poll() is not None:
                        raise RuntimeError("Owned Xvfb exited after X11 handshake")
                    preflight = True
                    env = os.environ.copy()
                    env["DISPLAY"] = display
                    env["XDG_SESSION_TYPE"] = "x11"
                    env.pop("WAYLAND_DISPLAY", None)
                    env["TMPDIR"] = str((ROOT / "build/tmp").resolve())
                    started = time.monotonic()
                    with prefix.with_suffix(".stdout.log").open("wb") as out, \
                         prefix.with_suffix(".time.log").open("wb") as err:
                        test = subprocess.Popen(
                            command, cwd=ROOT, env=env, stdout=out, stderr=err,
                            stdin=subprocess.DEVNULL, start_new_session=True,
                        )
                        try:
                            test.wait(timeout=180)
                        finally:
                            # time(1) is a wrapper: terminate its owned group, not
                            # just the wrapper, on timeout or interruption.
                            try:
                                settle_owned_group(test)
                            except BaseException as cleanup_error:
                                receipt["cleanup_errors"].append(
                                    "test group: " + repr(cleanup_error))
                    wall_seconds = time.monotonic() - started
                    alive = server.poll() is None
                finally:
                    if server is not None:
                        try:
                            server_exit = settle_owned_group(server)
                        except BaseException as cleanup_error:
                            receipt["cleanup_errors"].append(
                                "Xvfb: " + repr(cleanup_error))
                            # Preserve any primary exception. Otherwise the
                            # nonzero/unavailable exit below rejects this trial.

            if (not preflight or not alive or test.returncode != 0 or
                    server_exit != 0 or receipt["cleanup_errors"]):
                raise RuntimeError(
                    f"trial {trial}: test/Xvfb unsuccessful: "
                    f"alive={alive} test={test.returncode if preflight else 'not run'} "
                    f"xvfb={server_exit}"
                )
            raw = prefix.with_suffix(".stdout.log").read_text(errors="replace")
            stages = parse_stdout(raw)
            timed = prefix.with_suffix(".time.log").read_text(errors="replace")
            rss = re.search(r"(?m)^\s*(\d+)\s+maximum resident set size", timed)
            if rss is None:
                raise RuntimeError("FreeBSD peak resident-set observation missing")
            row = dict(trial=trial, stages=stages, process_maxrss_kib=int(rss.group(1)),
                       process_wall_seconds=round(wall_seconds, 4),
                       test_exit=test.returncode, xvfb_exit=server_exit,
                       stdout_sha256=digest(prefix.with_suffix(".stdout.log")),
                       time_sha256=digest(prefix.with_suffix(".time.log")),
                       xvfb_sha256=digest(prefix.with_suffix(".xvfb.log")))
            if args.profiler is not None:
                if not profiler_path.is_file() or profiler_path.stat().st_size == 0:
                    raise RuntimeError("Instrumented profile did not produce output")
                if args.profiler == "callgrind":
                    match = re.search(r"(?m)^summary:\s*(\d+)\s*$",
                                      profiler_path.read_text(errors="replace"))
                    if match is None or int(match.group(1)) <= 0:
                        raise RuntimeError("Callgrind has no instruction summary")
                    row["total_instructions"] = int(match.group(1))
                else:
                    profile_text = profiler_path.read_text(errors="replace")
                    heap = [int(v) for v in re.findall(
                        r"(?m)^mem_heap_B=(\d+)$", profile_text)]
                    extra = [int(v) for v in re.findall(
                        r"(?m)^mem_heap_extra_B=(\d+)$", profile_text)]
                    if (not heap or len(heap) != len(extra) or len(heap) > 150 or
                        "time_unit: B" not in profile_text):
                        raise RuntimeError("Massif has no complete heap snapshots")
                    row["peak_heap_plus_overhead_bytes"] = max(
                        useful + overhead for useful, overhead in zip(heap, extra))
                    row["snapshots"] = len(heap)
                row["profiler_sha256"] = digest(profiler_path)
                row["instrumented_scope"] = (
                    "three 128-call steady phases only" if args.profiler == "callgrind"
                    else "whole fixture lifetime, including construction/teardown")
            receipt["runs"].append(row)
            receipt_path.write_text(json.dumps(receipt, indent=2) + "\n")
            if (source_before != {str(path.relative_to(ROOT)): digest(path)
                                 for path in sources} or binary_before != digest(binary)):
                raise RuntimeError("Source, harness or executable changed during sampling")
            print(f"DD08_WINDOW_CAPACITY_PASS profile={args.profile} trial={trial} "
                  f"128-stage-ns={[s['caller_wall_ns'] for s in stages]}",
                  flush=True)
        receipt.pop("active_trial", None)
        receipt["status"] = "passed"
        receipt["native_cpu_acceptance"] = args.profiler is None
        receipt_path.write_text(json.dumps(receipt, indent=2) + "\n")
    except BaseException as error:
        receipt["status"] = "failed"
        receipt["native_cpu_acceptance"] = False
        receipt["error"] = repr(error)
        try:
            receipt_path.write_text(json.dumps(receipt, indent=2) + "\n")
        except OSError as receipt_error:
            print(f"Could not finalize failed receipt: {receipt_error}",
                  file=sys.stderr)
        raise
    finally:
        for signum, handler in previous_handlers.items():
            signal.signal(signum, handler)



if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, ValueError, subprocess.TimeoutExpired) as error:
        print(f"DD08_WINDOW_CAPACITY_FAIL: {error}", file=sys.stderr)
        sys.exit(1)
