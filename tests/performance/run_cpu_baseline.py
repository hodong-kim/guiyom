#!/usr/bin/env python3
"""Explicit, bounded CPU component observations; no native presentation claim."""
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import shutil
import statistics
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
PROBES = ("cpu_raster_probe", "cpu_window_probe", "cpu_list_probe",
          "cpu_editor_probe", "cpu_rotation_probe", "cpu_input_probe", "cpu_pressure_probe", "cpu_paired_probe", "cpu_churn_probe", "cpu_blocking_probe", "cpu_interaction_probe")
LINE = "Guiyom office ffi AV 한글 日本語 العربية 😀\n".encode("utf-8")


def digest(path):
    with path.open("rb") as stream:
        result = hashlib.sha256()
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            result.update(block)
        return result.hexdigest()


def sources(repo):
    command = ["git", "-C", str(repo), "ls-files", "-z", "--cached",
               "--others", "--exclude-standard", "--", "Rakefile", "*.gpr",
               "src", "tests", "tools", "demo", "include", "rakelib"]
    names = subprocess.check_output(command).split(b"\0")
    files = {name.decode(): digest(repo / name.decode()) for name in names
             if name and (repo / name.decode()).is_file()}
    return {"head": subprocess.check_output(
        ["git", "-C", str(repo), "rev-parse", "HEAD"], text=True).strip(),
        "files": files}


def describe(values):
    ordered = sorted(values)
    return {"samples_ms": values, "p50_ms": statistics.median(values),
            "p95_ms": ordered[math.ceil(.95 * len(values)) - 1],
            "p99_ms": ordered[math.ceil(.99 * len(values)) - 1],
            "max_ms": max(values)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bin-dir", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--profile", choices=("debug", "release"), required=True)
    parser.add_argument("--repeat", type=int, default=5)
    args = parser.parse_args()
    if not 1 <= args.repeat <= 20:
        parser.error("--repeat must be between 1 and 20")
    binary = args.bin_dir.resolve()
    for probe in PROBES:
        if not (binary / probe).is_file():
            parser.error(f"missing executable: {binary / probe}")
    args.output.mkdir(parents=True, exist_ok=True)
    output = Path(tempfile.mkdtemp(prefix="run-", dir=args.output.resolve()))
    env = os.environ.copy()
    env.update(LC_ALL="C", TMPDIR=str(output), TMP=str(output), TEMP=str(output))
    repositories = {"guiyom": ROOT}
    for name in ("clair", "cim"):
        candidate = ROOT.parent / name
        if (candidate / ".git").exists():
            repositories[name] = candidate
    receipt = {"status": "running", "profile": args.profile,
               "platform": platform.platform(), "repeat": args.repeat,
               "warmup": 16, "samples_per_run": 240,
               "pressure_cycles": 100, "pressure_warmup": 0,
               "blocking_cycles": 50, "blocking_warmup": 0,
               "interaction_cycles": 64, "interaction_warmup": 16, "interaction_phases": 10,
               "paired_samples": 128, "paired_warmup": 16,
               "executables": {},
               "scope": "CPU components; no native present, scheduling fairness or cold disk-I/O claim",
               "timing_exclusions": "Scene timing excludes batch clear/Clear allocation, readback, hashing and teardown; input/paired publication includes immediate scalar checks/polling and paired interleaved submission, pressure cycle includes ledger assertions and frees; blocking intervals include intentional gate pause/1ms polling/join; interaction settlement includes scalar checks/host opportunities/1ms polling as documented; see README per-probe boundaries",
               "runs": [], "inputs": {}}
    record = output / "receipt.json"

    def save():
        record.write_text(json.dumps(receipt, indent=2) + "\n")

    def run(label, probe, arguments):
        started = time.monotonic()
        result = {"label": label, "probe": probe, "arguments": list(map(str, arguments))}
        receipt["runs"].append(result)
        try:
            process = subprocess.run([str(binary / probe), *map(str, arguments)],
                                     env=env, capture_output=True, text=True, timeout=120)
        except subprocess.TimeoutExpired as error:
            def decoded(value):
                return value.decode("utf-8", errors="replace") if isinstance(value, bytes) else value or ""
            (output / (label + ".csv")).write_text(decoded(error.stdout))
            (output / (label + ".stderr")).write_text(decoded(error.stderr))
            result.update(status="timed_out", process_wall_seconds=time.monotonic() - started)
            save()
            raise
        (output / (label + ".csv")).write_text(process.stdout)
        (output / (label + ".stderr")).write_text(process.stderr)
        result.update(exit_code=process.returncode,
                      process_wall_seconds=time.monotonic() - started)
        if process.returncode or "CLEANUP,OK" not in process.stdout:
            result["failed"] = True
            save()
            raise RuntimeError(f"{label}: failed or missing cleanup; inspect {output}")
        expected_timings = (tuple(f"PHASE{phase}_{kind}_SECONDS" for phase in range(1, 11) for kind in ("SUBMIT", "SETTLE"))
                            if probe == "cpu_interaction_probe" else ("SETUP_SECONDS", "SATURATION_SECONDS", "FINALIZE_SECONDS", "RELEASE_TO_RETURN_SECONDS")
                            if probe == "cpu_blocking_probe" else ("TRANSITION_SECONDS", "SNAPSHOT_SECONDS", "RESIZE_SECONDS", "SAMPLE_SECONDS")
                            if probe == "cpu_churn_probe" else ("OWNER1_COMMIT_SECONDS", "OWNER1_PUBLICATION_SECONDS",
                             "OWNER2_COMMIT_SECONDS", "OWNER2_PUBLICATION_SECONDS")
                            if probe == "cpu_paired_probe" else ("CYCLE_SECONDS",) if probe == "cpu_pressure_probe" else
                            ("COMMIT_SECONDS", "PUBLICATION_SECONDS", "SNAPSHOT_SECONDS", "SAMPLE_SECONDS")
                            if probe == "cpu_input_probe" else
                            ("SAMPLE_SECONDS",) if probe == "cpu_raster_probe" else
                            ("SAMPLE_SECONDS", "ARRANGE_SECONDS", "SNAPSHOT_SECONDS")
                            if probe in ("cpu_list_probe", "cpu_editor_probe") else ())
        for tag in expected_timings:
            values = [float(line.split(",")[2]) * 1000
                      for line in process.stdout.splitlines() if line.startswith(tag + ",")]
            if len(values) != (64 if probe == "cpu_interaction_probe" else 50 if probe == "cpu_blocking_probe" else 100 if probe == "cpu_pressure_probe" else 128 if probe == "cpu_paired_probe" else 240):
                raise RuntimeError(f"{label}: incomplete {tag} samples")
            result[tag] = describe(values)
        for tag in ("PIXEL_HASH", "INK_PIXELS", "ROWS_CREATED", "ROWS_PEAK", "BINDS",
                    "PEAK_LINES", "PEAK_PARAGRAPHS", "PEAK_STAGED_BYTES",
                    "COLD_CREATE_SECONDS", "FIRST_RASTER_SECONDS", "LAYOUT_SECONDS",
                    "FIRST_VIEWPORT_SECONDS", "LAST_RESTAGE_ADMISSION",
                    "CAPACITY_BYTES", "CYCLES", "PHASES", "COMPLETED_OPERATIONS", "DOCUMENT_EDITS",
                    "CANCEL_GEOMETRY_UNAVAILABLE", "REJECTIONS", "CANCELLATION_CASES",
                    "SATURATION_ACTIVE", "SATURATION_PENDING", "REJECTED_OWNERSHIP_PRESERVED",
                    "SATURATION_STEPS", "SATURATION_COMPLETIONS", "SHUTDOWN_CANCELLATIONS", "FINAL_SESSIONS_CLOSED",
                    "FINAL_RESERVED_BYTES", "FINAL_WAITERS", "FINAL_GRANTS",
                    "SHARED_RUNTIME_SESSIONS", "SHARED_BUDGET", "OWNER1_COMPLETIONS", "OWNER2_COMPLETIONS",
                    "PEER_AFTER_CLOSE", "PEER_CLOSE_SECONDS", "FINAL_RUNTIME_SESSIONS",
                    "OWNER1_PEAK_PARAGRAPHS", "OWNER2_PEAK_PARAGRAPHS",
                    "OWNER1_PEAK_STAGED_BYTES", "OWNER2_PEAK_STAGED_BYTES"):
            matches = [line.split(",")[1].strip() for line in process.stdout.splitlines()
                       if line.startswith(tag + ",")]
            if matches:
                result[tag] = matches[0]
        required = {
            "cpu_raster_probe": ("PIXEL_HASH", "INK_PIXELS", "FIRST_RASTER_SECONDS", "LAYOUT_SECONDS"),
            "cpu_list_probe": ("PIXEL_HASH", "INK_PIXELS", "ROWS_CREATED", "ROWS_PEAK", "BINDS"),
            "cpu_input_probe": ("PIXEL_HASH", "INK_PIXELS", "PEAK_LINES", "PEAK_PARAGRAPHS", "PEAK_STAGED_BYTES", "LAST_RESTAGE_ADMISSION"),
            "cpu_editor_probe": ("PIXEL_HASH", "INK_PIXELS", "PEAK_LINES", "PEAK_PARAGRAPHS", "PEAK_STAGED_BYTES", "FIRST_VIEWPORT_SECONDS"),
        }.get(probe, ())
        if any(tag not in result for tag in required):
            raise RuntimeError(f"{label}: missing semantic fields")
        if probe == "cpu_interaction_probe":
            expected = {"CYCLES": "64", "PHASES": "10", "COMPLETED_OPERATIONS": "800",
                        "DOCUMENT_EDITS": "160"}
            if any(result.get(tag) != value for tag, value in expected.items()):
                raise RuntimeError(f"{label}: missing/wrong interaction settlement")
            if not 0 <= int(result.get("CANCEL_GEOMETRY_UNAVAILABLE", "-1")) <= 80 or any(
                    int(result.get(tag, "0")) <= 0 for tag in ("PEAK_PARAGRAPHS", "PEAK_STAGED_BYTES")):
                raise RuntimeError(f"{label}: missing interaction geometry/staging observations")
        if probe == "cpu_blocking_probe":
            expected = {"CYCLES": "50", "SATURATION_ACTIVE": "2", "SATURATION_PENDING": "8",
                        "REJECTED_OWNERSHIP_PRESERVED": "50", "SATURATION_STEPS": "700",
                        "SATURATION_COMPLETIONS": "500", "SHUTDOWN_CANCELLATIONS": "100",
                        "FINAL_SESSIONS_CLOSED": "100"}
            if any(result.get(tag) != value for tag, value in expected.items()):
                raise RuntimeError(f"{label}: missing/wrong blocking settlement")
        if probe == "cpu_churn_probe":
            states = [line.split(",") for line in process.stdout.splitlines() if line.startswith("STATE,")]
            hashes = [line.split(",") for line in process.stdout.splitlines() if line.startswith("STATE_HASH,")]
            if len(states) != 8 or len(hashes) != 8 or any(len(row) != 11 or int(row[1]) != i for i, row in enumerate(states, 1)) or any(len(row) != 3 or int(row[1]) != i or int(row[2]) == 0 for i, row in enumerate(hashes, 1)):
                raise RuntimeError(f"{label}: missing churn state oracles")
            if result.get("ROWS_CREATED") != "29" or result.get("ROWS_PEAK") != "29":
                raise RuntimeError(f"{label}: wrong churn pool bound")
            result["states"] = states
            result["state_hashes"] = {row[1].strip(): row[2].strip() for row in hashes}
            result["by_state"] = {str(i+1): {tag: describe(result[tag]["samples_ms"][i::8]) for tag in expected_timings} for i in range(8)}
        if probe == "cpu_paired_probe":
            expected = {"SHARED_RUNTIME_SESSIONS": "2", "SHARED_BUDGET": "TRUE",
                        "OWNER1_COMPLETIONS": "144", "OWNER2_COMPLETIONS": "160",
                        "PEER_AFTER_CLOSE": "16", "FINAL_RUNTIME_SESSIONS": "0"}
            required = ("PEER_CLOSE_SECONDS", "OWNER1_PEAK_PARAGRAPHS", "OWNER2_PEAK_PARAGRAPHS",
                        "OWNER1_PEAK_STAGED_BYTES", "OWNER2_PEAK_STAGED_BYTES")
            if any(result.get(tag) != value for tag, value in expected.items()) or any(tag not in result for tag in required):
                raise RuntimeError(f"{label}: missing/wrong paired owner settlement")
        if probe == "cpu_pressure_probe":
            expected = {"CAPACITY_BYTES": "5120000", "CYCLES": "100",
                        "REJECTIONS": "202", "CANCELLATION_CASES": "2",
                        "FINAL_RESERVED_BYTES": "0", "FINAL_WAITERS": "0", "FINAL_GRANTS": "0"}
            if any(result.get(tag) != value for tag, value in expected.items()):
                raise RuntimeError(f"{label}: missing/wrong pressure settlement")
        if probe == "cpu_input_probe":
            result["by_operation"] = {
                operation: {tag: describe(result[tag]["samples_ms"][offset::2])
                            for tag in expected_timings}
                for operation, offset in (("edit_selection", 0), ("selection_only", 1))}
        if probe == "cpu_rotation_probe":
            rows = [line.split(",") for line in process.stdout.splitlines() if not line.startswith("CLEANUP")]
            if len(rows) != 3073 or any(len(row) != 7 or int(row[0]) != i
                                       for i, row in enumerate(rows, 1)):
                raise RuntimeError(f"{label}: incomplete rotation observations")
        if probe == "cpu_window_probe" and any(tag not in process.stdout for tag in
                ("IDLE_OPPORTUNITIES,100,DRAW_DELTA,0", "LOCAL_INVALIDATIONS,100,CHILDREN,16,DRAWS_PER_CHILD,1", "PENDING_AFTER_SNAPSHOT,FALSE")):
            raise RuntimeError(f"{label}: missing Window observations")
        save()
        print(label + ": checked", flush=True)

    try:
        save()
        receipt["executables"] = {p: digest(binary / p) for p in PROBES}
        before = {name: sources(repo) for name, repo in repositories.items()}
        (output / "source-before.json").write_text(json.dumps(before, indent=2))
        font_match = shutil.which("fc-match")
        if font_match:
            for family in ("sans", "DejaVu Sans"):
                match = subprocess.check_output(
                    [font_match, "-f", "%{file}\n", family], text=True).strip()
                receipt.setdefault("font_matches", {})[family] = {
                    "fontconfig_match": match,
                    "sha256": digest(Path(match)) if Path(match).is_file() else None,
                    "qualification": "fontconfig observation, not proof of Skia fallback identity"}
        for size in (1048576, 67108864):
            path = output / f"editor-{size}.txt"
            count = size // len(LINE)
            with path.open("wb") as stream:
                block = LINE * 1024
                for _ in range(count // 1024):
                    stream.write(block)
                stream.write(LINE * (count % 1024))
            receipt["inputs"][str(size)] = {
                "bytes": path.stat().st_size, "sha256": digest(path),
                "line_bytes": len(LINE), "pattern": LINE.decode(),
                "cache_state": "freshly written; OS cache not flushed or verified"}
        run("window", "cpu_window_probe", [])
        for repeat in range(1, args.repeat + 1):
            run(f"interaction-{repeat}", "cpu_interaction_probe", [output / "editor-67108864.txt"])
            run(f"blocking-{repeat}", "cpu_blocking_probe", [])
            run(f"pressure-{repeat}", "cpu_pressure_probe", [])
            run(f"churn-{repeat}", "cpu_churn_probe", [])
            for first, second in ((67108864, 67108864), (1048576, 67108864)):
                run(f"paired-{first}-{second}-{repeat}", "cpu_paired_probe",
                    [output / f"editor-{first}.txt", output / f"editor-{second}.txt"])
            for width, height, scale in ((1280, 720, 1), (3840, 2160, 2)):
                for scene in ("clear", "rectangles", "text"):
                    run(f"raster-{width}-{scene}-{repeat}", "cpu_raster_probe",
                        [width, height, scale, scene])
            for count in (1000, 1000000):
                run(f"list-{count}-{repeat}", "cpu_list_probe", [count])
            for size in (1048576, 67108864):
                run(f"editor-{size}-{repeat}", "cpu_editor_probe",
                    [output / f"editor-{size}.txt", len(LINE)])
            for size in (1048576, 67108864):
                run(f"input-{size}-{repeat}", "cpu_input_probe",
                    [output / f"editor-{size}.txt", len(LINE)])
            for family in ("sans", "DejaVu Sans"):
                for mode in ("unpinned", "pin"):
                    run(f"rotation-{family.replace(' ', '_')}-{mode}-{repeat}",
                        "cpu_rotation_probe", [mode, family])
        for probe in ("cpu_list_probe", "cpu_editor_probe", "cpu_input_probe"):
            hashes = {run["PIXEL_HASH"] for run in receipt["runs"] if run["probe"] == probe}
            if len(hashes) != 1:
                raise RuntimeError(f"{probe}: unequal matched-scene pixels")
        churn_hashes = {tuple(sorted(run["state_hashes"].items())) for run in receipt["runs"] if run["probe"] == "cpu_churn_probe"}
        if len(churn_hashes) != 1:
            raise RuntimeError("cpu_churn_probe: unequal repeated-state pixels")
        after = {name: sources(repo) for name, repo in repositories.items()}
        (output / "source-after.json").write_text(json.dumps(after, indent=2))
        receipt["source_drift"] = {
            name: sorted(path for path in set(before[name]["files"]) | set(after[name]["files"])
                         if before[name]["files"].get(path) != after[name]["files"].get(path))
            for name in before}
        if any(receipt["source_drift"].values()):
            raise RuntimeError("sources changed during baseline; inspect receipt")
        receipt["executables_after"] = {p: digest(binary / p) for p in PROBES}
        if receipt["executables_after"] != receipt["executables"]:
            raise RuntimeError("executables changed during baseline")
        receipt["status"] = "complete"
    except BaseException as error:
        receipt["status"] = "failed"
        receipt["error"] = str(error)
        raise
    finally:
        save()
        print(str(record), flush=True)


if __name__ == "__main__":
    main()
