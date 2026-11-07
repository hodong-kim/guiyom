#!/usr/bin/env python3
"""Bounded same-owner paired Session soak, with FreeBSD process RSS observations."""
import argparse
import json
import os
from pathlib import Path
import platform
import subprocess
import sys
import tempfile
import time

sys.dont_write_bytecode = True
from run_cpu_baseline import ROOT, LINE, digest, sources, describe


def stop_child(child):
    """Settle exactly the child we started; never confuse signal success with reap."""
    if child.poll() is not None:
        return {"reaped": True, "returncode": child.returncode, "forced": False}
    errors = []
    for name, operation in (("terminate", child.terminate), ("kill", child.kill)):
        try:
            operation()
        except OSError as error:
            errors.append(f"{name}: {error}")
        try:
            child.wait(timeout=5)
            return {"reaped": True, "returncode": child.returncode, "forced": True,
                    "signal": name, "signal_errors": errors}
        except subprocess.TimeoutExpired:
            pass
    return {"reaped": False, "forced": True, "signal": "kill", "signal_errors": errors}


def validate_output(path, rounds):
    timing_tags = ("OWNER1_COMMIT_SECONDS", "OWNER1_PUBLICATION_SECONDS",
                   "OWNER2_COMMIT_SECONDS", "OWNER2_PUBLICATION_SECONDS")
    timings = {tag: [] for tag in timing_tags}
    checkpoints, fields = [], {}
    with path.open() as stream:
        for line in stream:
            row = [part.strip() for part in line.rstrip("\n").split(",")]
            if row[0] in timings:
                if len(row) != 3 or int(row[1]) != len(timings[row[0]]) + 1:
                    raise RuntimeError("invalid timing sequence")
                timings[row[0]].append(float(row[2]) * 1000)
            elif row[0] == "CHECKPOINT":
                if len(row) != 15:
                    raise RuntimeError("invalid checkpoint shape")
                checkpoints.append(row)
            elif len(row) == 2:
                fields[row[0]] = row[1]
    expected = {"SOAK_ROUNDS": str(rounds), "SOAK_WARMUP": "16",
                "SHARED_RUNTIME_SESSIONS": "2", "SHARED_BUDGET": "TRUE",
                "OWNER1_COMPLETIONS": str(rounds + 16),
                "OWNER2_COMPLETIONS": str(rounds + 32), "PEER_AFTER_CLOSE": "16",
                "FINAL_RUNTIME_SESSIONS": "0", "CLEANUP": "OK"}
    if any(fields.get(key) != value for key, value in expected.items()):
        raise RuntimeError("missing exact final settlement")
    expected_rounds = sorted(set([0, rounds, *range(1024, rounds + 1, 1024)]))
    if len(checkpoints) != 2 * len(expected_rounds):
        raise RuntimeError("missing checkpoints")
    previous = {}
    for row, (round_number, owner) in zip(
            checkpoints, ((r, o) for r in expected_rounds for o in (1, 2))):
        if (int(row[1]), int(row[2])) != (round_number, owner):
            raise RuntimeError("checkpoint ordering mismatch")
        elapsed, revision, requested, published = float(row[3]), *map(int, row[4:7])
        paragraphs, staged = map(int, row[7:9])
        if (requested != published or row[9:11] != ["FALSE", "TRUE"]
                or list(map(int, row[11:14])) != [0, 0, 0]
                or int(row[14]) != round_number + 16
                or not 0 < paragraphs <= 26 or not 0 < staged <= 1482):
            raise RuntimeError("checkpoint publication/resource mismatch")
        if owner in previous:
            old_round, old_elapsed, old_revision, old_generation = previous[owner]
            if (revision - old_revision != round_number - old_round
                    or elapsed <= old_elapsed or requested <= old_generation):
                raise RuntimeError("checkpoint did not make exact monotonic progress")
        previous[owner] = (round_number, elapsed, revision, requested)
    if any(len(values) != rounds for values in timings.values()):
        raise RuntimeError("incomplete timings")
    summary = {}
    for tag, values in timings.items():
        stats = describe(values)
        stats.pop("samples_ms")
        summary[tag] = stats
    return {"checkpoints": checkpoints, "fields": fields, "timings": summary,
            "timing_units": "milliseconds", "raw_timing_units": "seconds"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bin-dir", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--profile", choices=("debug", "release"), required=True)
    parser.add_argument("--rounds", type=int, default=65536)
    parser.add_argument("--deadline-seconds", type=int, default=900)
    parser.add_argument("--rss-limit-mib", type=int, default=1024)
    args = parser.parse_args()
    if not 128 <= args.rounds <= 65536:
        parser.error("rounds must be 128..65536")
    if not 1 <= args.deadline_seconds <= 900:
        parser.error("deadline must be 1..900 seconds")
    if not 1 <= args.rss_limit_mib <= 1024:
        parser.error("RSS observed stop threshold must be 1..1024 MiB")
    if platform.system() != "FreeBSD":
        parser.error("RSS collector is explicitly FreeBSD-only")
    binary = args.bin_dir.resolve() / "cpu_paired_probe"
    if not binary.is_file():
        parser.error(f"missing executable: {binary}")
    args.output.mkdir(parents=True, exist_ok=True)
    output = Path(tempfile.mkdtemp(prefix="soak-", dir=args.output.resolve()))
    receipt = {"status": "preparing", "profile": args.profile, "rounds": args.rounds,
               "warmup": 16, "peer_rounds": 16, "deadline_seconds": args.deadline_seconds,
               "rss_limit_mib": args.rss_limit_mib, "rss_interval_seconds": 1,
               "rss_units": "KiB from FreeBSD ps rss; sampled whole-process retention",
               "scope": "same two independent Session executors on one Runtime; no native presentation or raster-budget competition",
               "platform": platform.platform(), "reaped": False,
               "time_origins": {"rss": "immediately before Popen",
                                "checkpoint": "child after initial Window/focus staging",
                                "post_warmup": "RSS sample starts after host observed child checkpoint0"},
               "deadline_scope": "stop-request threshold; ps timeout2s and termination/reap waits up to5s each are additional"}
    record = output / "receipt.json"
    child = None

    def save():
        record.write_text(json.dumps(receipt, indent=2) + "\n")

    try:
        save()
        receipt["executable_sha256"] = digest(binary)
        repositories = {"guiyom": ROOT}
        for name in ("clair", "cim"):
            if (ROOT.parent / name / ".git").exists():
                repositories[name] = ROOT.parent / name
        before = {name: sources(repo) for name, repo in repositories.items()}
        (output / "source-before.json").write_text(json.dumps(before, indent=2))
        path = output / "editor-67108864.txt"
        count = 67108864 // len(LINE)
        with path.open("wb") as stream:
            for _ in range(count // 1024):
                stream.write(LINE * 1024)
            stream.write(LINE * (count % 1024))
        receipt["input"] = {"bytes": path.stat().st_size, "sha256": digest(path),
                            "line_bytes": len(LINE), "pattern": LINE.decode(),
                            "cache": "freshly written; not flushed or verified"}
        env = os.environ.copy()
        env.update(LC_ALL="C", TMPDIR=str(output), TMP=str(output), TEMP=str(output))
        command = [str(binary), str(path), str(path), str(args.rounds)]
        receipt["command"] = command
        samples = []
        with (output / "raw.csv").open("w") as out, (output / "stderr.txt").open("w") as err, (output / "rss.csv").open("w") as rss:
            started = time.monotonic()
            child = subprocess.Popen(command, env=env, stdout=out, stderr=err)
            receipt.update(status="running", pid=child.pid)
            save()
            rss.write("process_elapsed_seconds,pid,rss_kib\n")
            while child.poll() is None:
                elapsed = time.monotonic() - started
                if elapsed >= args.deadline_seconds:
                    raise RuntimeError("wall deadline reached")
                observed = subprocess.run(
                    ["/bin/ps", "-o", "rss=", "-p", str(child.pid)],
                    capture_output=True, text=True, timeout=2, env=env)
                if observed.returncode or not observed.stdout.strip():
                    if child.poll() is not None:
                        break
                    raise RuntimeError("RSS observation failed for live owned child")
                value = int(observed.stdout.strip())
                if "warmup_observed_seconds" not in receipt:
                    # Bounded prefix read: the first settled checkpoint follows warmup.
                    with (output / "raw.csv").open() as progress:
                        prefix = progress.read(4096)
                    for line in prefix.splitlines():
                        row = [part.strip() for part in line.split(",")]
                        if len(row) == 15 and row[:3] == ["CHECKPOINT", "0", "2"]:
                            receipt["warmup_observed_seconds"] = time.monotonic() - started
                            save()
                            break
                samples.append((elapsed, value))
                rss.write(f"{elapsed:.6f},{child.pid},{value}\n")
                rss.flush()
                if value >= args.rss_limit_mib * 1024:
                    raise RuntimeError("observed RSS safety threshold reached")
                time.sleep(min(1, max(0, args.deadline_seconds - (time.monotonic() - started))))
            child.wait(timeout=5)
            receipt.update(reaped=True, returncode=child.returncode,
                           process_wall_seconds=time.monotonic() - started)
        if child.returncode:
            raise RuntimeError(f"child failed: {child.returncode}")
        receipt["results"] = validate_output(output / "raw.csv", args.rounds)
        receipt["rss"] = {"samples": len(samples), "first_kib": samples[0][1],
                          "last_kib": samples[-1][1], "peak_kib": max(v for _, v in samples)}
        warm = receipt.get("warmup_observed_seconds")
        post_warmup = [(t, v) for t, v in samples if warm is not None and t >= warm]
        receipt["rss"]["post_warmup_samples"] = len(post_warmup)
        receipt["rss"]["post_warmup"] = (
            {"first_kib": post_warmup[0][1], "last_kib": post_warmup[-1][1],
             "peak_kib": max(v for _, v in post_warmup)}
            if post_warmup else None)
        if not post_warmup:
            raise RuntimeError("no post-warmup RSS observations")
        after = {name: sources(repo) for name, repo in repositories.items()}
        (output / "source-after.json").write_text(json.dumps(after, indent=2))
        receipt["source_drift"] = {
            name: sorted(p for p in set(before[name]["files"]) | set(after[name]["files"])
                         if before[name]["files"].get(p) != after[name]["files"].get(p))
            for name in before}
        receipt["executable_after_sha256"] = digest(binary)
        if any(receipt["source_drift"].values()) or receipt["executable_after_sha256"] != receipt["executable_sha256"]:
            raise RuntimeError("source or executable drift during soak")
        receipt["status"] = "complete"
    except BaseException as error:
        receipt.update(status="failed", error=str(error))
        raise
    finally:
        if child is not None and not receipt["reaped"]:
            try:
                settlement = stop_child(child)
                receipt["child_settlement"] = settlement
                receipt["reaped"] = settlement["reaped"]
            except BaseException as cleanup_error:
                receipt["child_settlement_error"] = str(cleanup_error)
        save()
        print(record, flush=True)


if __name__ == "__main__":
    main()
