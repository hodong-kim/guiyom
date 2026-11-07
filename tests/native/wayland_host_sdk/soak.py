#!/usr/bin/env python3
"""One owned persistent installed consumer; incomplete/aborted runs never pass."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import selectors
import signal
import subprocess
import time

PATHS = ["cancel default", "select default", "cancel selected", "select selected"]
RESOURCE = re.compile(r"FACADE_RESOURCE ITERATIONS (\d+) CASES (\d+) ELAPSED_US (\d+) FD (\d+) RSS (\d+) VSIZE (\d+) PEAK_RSS (\d+) USER_US (\d+) SYSTEM_US (\d+)")
TERMINAL = re.compile(r"PASS native-facade-repeat (\d+) CASES (\d+) FD (\d+)-> (\d+)")
KEYS = "iterations cases elapsed_us fd rss vsize peak_rss user_us system_us".split()

def require(condition, message):
    if not condition:
        raise ValueError(message)

def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def group_exists(identifier):
    try:
        os.killpg(identifier, 0)
        return True
    except ProcessLookupError:
        return False

def settle_group(child):
    # The leader may have exited while an owned descendant keeps stdout open.
    for sig in (signal.SIGTERM, signal.SIGKILL):
        try:
            os.killpg(child.pid, sig)
        except ProcessLookupError:
            pass
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            child.poll()  # Reap our direct child, including a terminated leader.
            if not group_exists(child.pid):
                child.wait(timeout=1)
                return
            time.sleep(0.02)
    raise RuntimeError("owned process group did not settle")

class Evidence:
    def __init__(self, iterations, progress, warmup, rss, growth, minimum, aged=False):
        require(1 <= iterations <= 50000 and 1 <= progress <= iterations,
                "invalid finite count/cadence")
        require(warmup in range(1, iterations + 1) and
                (warmup == 1 or warmup % progress == 0), "warm-up is not a checkpoint")
        require(rss > 0 and growth >= 0 and minimum >= 0, "invalid resource limits")
        require(not aged or iterations >= 2, "aged owner requires multiple targets")
        self.aged = aged
        self.paths = ["cancel selected", "select selected"] if aged else PATHS
        self.width = 1 if aged else 4
        self.case_prefix = "PASS native-facade-aged " if aged else "PASS native-facade "
        self.resource_prefix = "FACADE_AGED_RESOURCE" if aged else "FACADE_RESOURCE"
        self.terminal_prefix = "PASS native-facade-aged-repeat" if aged else "PASS native-facade-repeat"
        self.iterations, self.rss, self.growth, self.minimum = iterations, rss, growth, minimum
        self.warmup = warmup
        self.expected = sorted({1, iterations, *range(progress, iterations + 1, progress)})
        self.cases = 0
        self.ledger = None
        self.ledger_pending = False
        self.samples = []
        self.warmed = None
        self.terminal = False

    def line(self, line):
        require("FAIL" not in line, "explicit fixture failure")
        if line.startswith("FACADE_AGED_LEDGER"):
            require(self.aged and not self.terminal and not self.ledger_pending, "ledger admission")
            require(not (self.expected and self.cases == self.expected[0]),
                    "missing quiescent checkpoint before next cycle ledger")
            match = re.fullmatch(r"FACADE_AGED_LEDGER CYCLE (\d+) REQUEST (\d+) INSTANCE (\d+) OBJECTS (\d+) SEQUENCE (\d+) EPOCH (\d+) HOST (\d+) ROLE (\d+) SURFACE (\d+)", line)
            require(match is not None, "ledger grammar")
            current = dict(zip("cycle request instance objects sequence epoch host role surface".split(),map(int,match.groups())))
            require(current["cycle"] == self.cases+1 and all(v>0 for v in current.values()) and
                    current["host"] != current["surface"], "ledger tuple")
            prior = self.ledger or dict(request=0,instance=0,objects=0,sequence=0,host=current["host"])
            require(current["request"]>prior["request"] and current["instance"]>prior["instance"] and
                    2 <= current["objects"]-prior["objects"] <= 4 and
                    current["sequence"]>prior["sequence"] and current["host"]==prior["host"], "ledger monotonicity")
            self.ledger=current;self.ledger_pending=True
        elif line.startswith(self.case_prefix):
            require(not self.terminal, "case after terminal")
            require(line == self.case_prefix + self.paths[self.cases % len(self.paths)], "case order")
            require(self.cases < self.width * self.iterations, "extra case")
            # A checkpoint must precede the next iteration's first case.
            require(not (self.cases % self.width == 0 and self.expected and
                         self.cases // self.width == self.expected[0]), "missing checkpoint")
            require(not self.aged or self.ledger_pending, "missing completed-cycle ledger")
            self.ledger_pending=False
            self.cases += 1
        elif line.startswith(self.resource_prefix):
            match = RESOURCE.fullmatch(line.replace(self.resource_prefix, "FACADE_RESOURCE", 1))
            require(match is not None and not self.terminal, "resource grammar/order")
            sample = dict(zip(KEYS, map(int, match.groups())))
            require(bool(self.expected) and sample["iterations"] == self.expected.pop(0),
                    "checkpoint order")
            require(sample["cases"] == self.cases == sample["iterations"] * self.width, "checkpoint count")
            # Independent OS accounting snapshots can differ;
            # never clamp the lifetime peak to the current RSS value.
            require(0 < sample["rss"] <= self.rss and
                    0 < sample["peak_rss"] <= self.rss and
                    sample["vsize"] >= sample["rss"], "resource ceiling/shape")
            if self.samples:
                previous = self.samples[-1]
                require(sample["fd"] == previous["fd"], "descriptor growth")
                for field in ("elapsed_us", "peak_rss", "user_us", "system_us"):
                    require(sample[field] >= previous[field], "nonmonotonic " + field)
            if sample["iterations"] == self.warmup:
                self.warmed = sample["rss"]
            if self.warmed is not None:
                require(sample["rss"] <= self.warmed + self.growth, "post-warm RSS growth")
            self.samples.append(sample)
        elif line.startswith(self.terminal_prefix):
            if self.aged:
                match = re.fullmatch(r"PASS native-facade-aged-repeat (\d+) CASES (\d+) ACTIVE_FD (\d+) FD (\d+)-> (\d+)", line)
            else:
                match = TERMINAL.fullmatch(line)
            require(match is not None and not self.terminal and not self.ledger_pending, "terminal grammar/duplicate")
            if self.aged:
                count, cases, active, before, after = map(int, match.groups())
                require(bool(self.samples) and active == self.samples[-1]["fd"], "persistent descriptor balance")
            else:
                count, cases, before, after = map(int, match.groups())
            require(not self.expected and self.samples and
                    count == self.iterations and cases == self.cases == self.width * count,
                    "incomplete terminal")
            require(before == after and (self.aged or after == self.samples[-1]["fd"]), "terminal descriptor balance")
            require(self.samples[-1]["elapsed_us"] >= self.minimum * 1000000,
                    "declared active duration not reached")
            self.terminal = True
        elif line.startswith(("PASS", "FACADE_")):
            raise ValueError("unexpected acceptance marker")
        # Controlled-peer stderr is retained verbatim, not counted as acceptance.

    def finish(self):
        require(self.terminal and not self.expected and self.warmed is not None,
                "missing complete evidence")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--aged", action="store_true", help="one persistent owner, fresh target each cycle")
    parser.add_argument("stage", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--iterations", type=int, required=True)
    parser.add_argument("--progress", type=int, default=100)
    parser.add_argument("--warmup", type=int, default=100)
    parser.add_argument("--rss-limit", type=int, required=True)
    parser.add_argument("--growth-limit", type=int, required=True)
    parser.add_argument("--min-seconds", type=int, required=True)
    parser.add_argument("--timeout", type=int, required=True)
    args = parser.parse_args()
    evidence = Evidence(args.iterations, args.progress, args.warmup,
                        args.rss_limit, args.growth_limit, args.min_seconds, args.aged)
    require(0 < args.timeout <= 3540 and args.min_seconds < args.timeout,
            "owned execution deadline must leave settlement margin below one hour")
    root = Path(__file__).resolve().parents[3]
    temporary = (root / "build/tmp").resolve()
    stage = args.stage.resolve(strict=True)
    output = args.output.absolute()
    require(output.parent.resolve(strict=True).is_relative_to(temporary) and
            not output.exists(), "output must be fresh under build/tmp")
    build = stage / "build-receipt.json"
    receipt = json.loads(build.read_text())
    executable = stage / "bin/consumer"
    require(receipt["status"] == "built_not_executed" and
            sha(executable) == receipt["executable_sha256"], "staged executable identity")
    for relative, digest in receipt["artifacts"].items():
        require(sha(stage / relative) == digest, "staged artifact changed: " + relative)
    output.mkdir(mode=0o700)
    environment = dict(os.environ)
    for key in list(environment):
        if key.startswith(("DISPLAY", "WAYLAND", "DBUS", "ADA_", "GPR_", "LD_")) or key in ("XAUTHORITY", "SESSION_MANAGER"):
            environment.pop(key)
    for key, name in (("HOME", "home"), ("XDG_RUNTIME_DIR", "runtime"),
                      ("XDG_CONFIG_HOME", "config"), ("XDG_CACHE_HOME", "cache"),
                      ("XDG_DATA_HOME", "data"),
                      ("TMPDIR", "tmp")):
        directory = output / name
        directory.mkdir(mode=0o700)
        environment[key] = str(directory)
    environment["TMP"] = environment["TEMP"] = environment["TMPDIR"]
    environment["NO_AT_BRIDGE"] = "1"
    command = [str(executable), str(args.iterations), str(args.progress), str(args.rss_limit)]
    if args.aged:
        command.append("aged")
    plan = {**vars(args), "stage": str(stage), "output": str(output),
            "command": command, "build_sha256": sha(build),
            "executable_sha256": sha(executable), "supervisor_sha256": sha(__file__),
            "scope": ("controlled-peer same-owner aging" if args.aged else "controlled-peer persistent lifecycle") + ", not compositor/heap/hostile qualification"}
    (output / "plan.json").write_text(json.dumps(plan, indent=2))
    start = time.monotonic()
    child = None
    failure = None
    success = False
    cancelled = []
    previous_handlers = {}
    def cancel(signum, frame):
        cancelled.append(signum)
    for signum in (signal.SIGINT, signal.SIGTERM):
        previous_handlers[signum] = signal.signal(signum, cancel)
    external_peak = 0
    try:
        with (output / "run.log").open("wb") as log, (output / "monitor.jsonl").open("w") as monitor:
            child = subprocess.Popen(command, cwd=stage, env=environment,
                                     stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                     start_new_session=True)
            selector = selectors.DefaultSelector()
            selector.register(child.stdout, selectors.EVENT_READ)
            pending = b""
            size = 0
            next_observation = start
            while selector.get_map():
                require(not cancelled, "supervisor cancelled by signal")
                now = time.monotonic()
                require(now - start < args.timeout, "owned wall deadline exceeded")
                if now >= next_observation and child.poll() is None:
                    observed = subprocess.run(["ps", "-o", "rss=", "-p", str(child.pid)],
                                              capture_output=True, text=True, timeout=5)
                    if child.poll() is None:
                        require(observed.returncode == 0 and observed.stdout.strip().isdigit(),
                                "external RSS observation failed")
                        rss = int(observed.stdout.strip()) * 1024
                        require(0 < rss <= args.rss_limit, "external RSS ceiling")
                        external_peak = max(external_peak, rss)
                        monitor.write(json.dumps({"elapsed": now-start, "rss_bytes": rss}) + "\n")
                        monitor.flush()
                    next_observation = now + 1
                for key, _ in selector.select(0.2):
                    chunk = os.read(key.fd, 65536)
                    if not chunk:
                        selector.unregister(key.fileobj)
                        continue
                    size += len(chunk)
                    require(size <= 64*1024*1024, "bounded log exceeded")
                    log.write(chunk)
                    log.flush()
                    pending += chunk
                    require(len(pending) <= 1024*1024, "bounded line exceeded")
                    while b"\n" in pending:
                        line, pending = pending.split(b"\n", 1)
                        evidence.line(line.decode("utf-8", errors="strict").rstrip("\r"))
            require(not pending, "unterminated output")
            require(child.wait(timeout=5) == 0, "consumer nonzero exit")
            require(not group_exists(child.pid), "owned descendants remain after leader exit")
            evidence.finish()
            require(sha(build) == plan["build_sha256"] and
                    sha(__file__) == plan["supervisor_sha256"],
                    "receipt/supervisor changed during execution")
            for relative, digest in receipt["artifacts"].items():
                require(sha(stage / relative) == digest,
                        "staged artifact changed during execution: " + relative)
            require(not cancelled, "supervisor cancelled by signal")
            success = True
    except BaseException as error:
        failure = type(error).__name__ + ": " + str(error)
    finally:
        try:
            if child is not None and (not success or group_exists(child.pid)):
                settle_group(child)
        except BaseException as error:
            success = False
            failure = (failure or "") + "; cleanup uncertain: " + repr(error)
        if cancelled:
            success = False
            failure = failure or "supervisor cancelled by signal"
        for signum, handler in previous_handlers.items():
            signal.signal(signum, handler)
        result = {"status": "passed" if success else "incomplete_failed",
                  "failure": failure, "exit": child.returncode if child else None,
                  "elapsed_seconds": time.monotonic()-start,
                  "completed_paths": evidence.cases, "samples": evidence.samples,
                  "external_peak_rss_bytes": external_peak,
                  "plan_sha256": sha(output/"plan.json"),
                  "run_sha256": sha(output/"run.log"),
                  "monitor_sha256": sha(output/"monitor.jsonl")}
        (output / "result.json").write_text(json.dumps(result, indent=2))
        print(json.dumps({k:v for k,v in result.items() if k != "samples"}), flush=True)
    return 0 if success else 1

if __name__ == "__main__":
    raise SystemExit(main())
