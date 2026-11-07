#!/usr/bin/env python3
"""Bounded native single-credit cases; uses the existing controlled Wayland peer."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import signal
import subprocess
import time
from soak import settle_group

def markers(mode, slot, selected):
    queue = "selected" if selected else "default"
    outcome = "cancelled" if mode.endswith("-cancel") else "recovered"
    return [f"CREDIT slot {slot} {queue} {outcome}",
            f"PASS borrowed-busy {queue}",
            f"PASS borrowed-{mode} {slot} {queue}"]

def verify(text, mode, slot, selected):
    lines = text.splitlines()
    if any("FAIL" in line for line in lines):
        raise ValueError("explicit fixture failure")
    actual = [line for line in lines if line.startswith(("CREDIT", "PASS"))]
    if actual != markers(mode, slot, selected):
        raise ValueError("missing, reordered or extra acceptance markers")

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("executable", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[3]
    output = args.output.resolve()
    if not output.is_relative_to((root / "build/tmp").resolve()) or output.exists():
        parser.error("output must be a fresh directory below build/tmp")
    output.mkdir(mode=0o700)
    executable = args.executable.resolve(strict=True)
    digest = lambda: hashlib.sha256(executable.read_bytes()).hexdigest()
    original = digest()
    environment = dict(os.environ)
    for key in ("DISPLAY", "WAYLAND_DISPLAY", "XAUTHORITY", "SESSION_MANAGER"):
        environment.pop(key, None)
    runtime = output / "runtime"
    runtime.mkdir(mode=0o700)
    environment.update(TMPDIR=str(output), TMP=str(output), TEMP=str(output),
                       XDG_RUNTIME_DIR=str(runtime))
    cancelled = []
    def cancel(signum, _frame):
        cancelled.append(signum)
    for signum in (signal.SIGTERM, signal.SIGINT):
        signal.signal(signum, cancel)
    report = {"status": "incomplete", "binary_sha256": original, "cases": []}
    try:
        for mode in ("single-credit", "single-credit-cancel"):
            for slot in range(3):
                for selected in (False, True):
                    name = f"{mode}-{slot}-{selected}"
                    path = output / (name + ".log")
                    child = None
                    started = time.monotonic()
                    try:
                        with path.open("wb") as log:
                            child = subprocess.Popen(
                                [str(executable), mode, str(slot), str(selected)],
                                stdout=log, stderr=subprocess.STDOUT,
                                start_new_session=True, env=environment)
                            while child.poll() is None:
                                if cancelled:
                                    raise RuntimeError("cancelled")
                                if time.monotonic() - started > 30:
                                    raise TimeoutError(name)
                                if path.stat().st_size > 1024 * 1024:
                                    raise ValueError("case log bound")
                                time.sleep(0.02)
                    finally:
                        if child is not None:
                            settle_group(child)
                    # Settle descendants before reading final acceptance bytes.
                    if child.returncode != 0 or path.stat().st_size > 1024 * 1024:
                        raise ValueError("case failed or log bound exceeded")
                    raw = path.read_text()
                    verify(raw, mode, slot, selected)
                    report["cases"].append({
                        "name": name, "seconds": time.monotonic() - started,
                        "raw_sha256": hashlib.sha256(path.read_bytes()).hexdigest()})
        if cancelled or digest() != original or len(report["cases"]) != 12:
            raise ValueError("cancelled, changed executable or incomplete cases")
        report["status"] = "passed"
    except BaseException as failure:
        report["failure"] = repr(failure)
    (output / "result.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report), flush=True)
    return 0 if report["status"] == "passed" else 1

if __name__ == "__main__":
    raise SystemExit(main())
