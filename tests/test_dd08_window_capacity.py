#!/usr/bin/env python3
"""Bounded DD-08 telemetry parser and test-only clock boundary checks."""
import pathlib
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/testing"))
from dd08_window_capacity import parse_stdout


def output(cpu="0", resolution="1"):
    rows = ["Result: [SUCCESS] All test cases passed."]
    for name, count, admitted in (
        ("root2-warm", 2, "TRUE"),
        ("root256-warm", 256, "TRUE"),
        ("root257-refused", 257, "FALSE"),
    ):
        rows.append(
            f"DD08_WINDOW_COST|{name}|{count}|128|1000|{cpu}|"
            f"{resolution}|0|0|0|{admitted}"
        )
    return "\n".join(rows)


class ParserTests(unittest.TestCase):
    def test_zero_cpu_is_not_fabricated_as_one_tick(self):
        rows = parse_stdout(output())
        self.assertEqual([row["caller_cpu_ns"] for row in rows], [0, 0, 0])
        self.assertEqual(rows[0]["cpu_reported_resolution_ns"], 1)

    def test_invalid_clock_values_fail(self):
        for cpu, resolution in [("-1", "1"), ("0", "0"), ("0", "-1")]:
            with self.subTest(cpu=cpu, resolution=resolution):
                with self.assertRaises(RuntimeError):
                    parse_stdout(output(cpu, resolution))

    def test_missing_or_reordered_stages_fail(self):
        rows = output().splitlines()
        for malformed in ["\n".join(rows[:-1]),
                          "\n".join([rows[0], rows[2], rows[1], rows[3]])]:
            with self.assertRaises(RuntimeError):
                parse_stdout(malformed)

    def test_failure_and_old_schema_fail(self):
        with self.assertRaises(RuntimeError):
            parse_stdout(output().replace("[SUCCESS]", "[FAILURE]"))
        with self.assertRaises(RuntimeError):
            parse_stdout(output().replace("|1000|0|1|", "|1000|"))

    def test_non_numeric_cpu_fails(self):
        with self.assertRaises(ValueError):
            parse_stdout(output("not-a-clock"))


@unittest.skipUnless(sys.platform.startswith(("linux", "freebsd")),
                     "native clock fixture is Linux/FreeBSD only")
class ClockBoundaryTests(unittest.TestCase):
    def test_native_header_abi_and_failure_conversion(self):
        compiler = shutil.which("clang") or shutil.which("cc")
        self.assertIsNotNone(compiler, "installed native C compiler required")
        (ROOT / "build/tmp").mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(
            prefix="dd08-clock-", dir=ROOT / "build/tmp"
        ) as directory:
            directory = pathlib.Path(directory)
            source = directory / "clock-boundary.c"
            source.write_text(r"""
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <limits.h>
#include <stddef.h>
#include <time.h>

int guiyom_test_thread_cpu_sample(int resolution, long long *nanoseconds);
static int scenario;

int clock_gettime(clockid_t clock_id, struct timespec *value)
{
    if (clock_id != CLOCK_THREAD_CPUTIME_ID) return -1;
    value->tv_sec = 1;
    value->tv_nsec = 123;
    switch (scenario) {
    case 1: value->tv_sec = -1; break;
    case 2: value->tv_nsec = -1; break;
    case 3: value->tv_nsec = 1000000000L; break;
    case 4: value->tv_sec = (time_t)(LLONG_MAX / 1000000000LL + 1); break;
    case 5:
        value->tv_sec = (time_t)(LLONG_MAX / 1000000000LL);
        value->tv_nsec = (long)(LLONG_MAX % 1000000000LL);
        break;
    case 6:
        value->tv_sec = (time_t)(LLONG_MAX / 1000000000LL);
        value->tv_nsec = (long)(LLONG_MAX % 1000000000LL + 1);
        break;
    case 7: errno = EIO; return -1;
    case 8: errno = 0; return -1;
    }
    return 0;
}

int clock_getres(clockid_t clock_id, struct timespec *value)
{
    return clock_gettime(clock_id, value);
}

int main(void)
{
    long long value = -1;
    int mode;
    if (guiyom_test_thread_cpu_sample(0, NULL) != EINVAL
        || guiyom_test_thread_cpu_sample(2, &value) != EINVAL) return 1;
    for (mode = 0; mode <= 1; ++mode) {
        for (scenario = 0; scenario <= 8; ++scenario) {
            int expected = scenario == 0 || scenario == 5 ? 0
                : scenario >= 7 ? EIO : EOVERFLOW;
            if (sizeof(time_t) < 8 && scenario >= 4 && scenario <= 6) continue;
            value = -1;
            if (guiyom_test_thread_cpu_sample(mode, &value) != expected) return 2;
            if (expected != 0 && value != 0) return 3;
            if (scenario == 0 && value != 1000000123LL) return 4;
            if (scenario == 5 && value != LLONG_MAX) return 5;
        }
    }
    return 0;
}
""")
            binary = directory / "clock-boundary"
            subprocess.run(
                [compiler, "-std=c11", "-Wall", "-Wextra", "-Werror",
                 str(ROOT / "tests/platform/linux_freebsd/guiyom-test-thread-cpu.c"),
                 str(source), "-o", str(binary)],
                check=True, timeout=30, capture_output=True,
            )
            subprocess.run([str(binary)], check=True, timeout=10)

    def test_unsupported_ada_body_is_explicit(self):
        compiler = shutil.which("gnatmake")
        self.assertIsNotNone(compiler, "installed native GNAT required")
        with tempfile.TemporaryDirectory(
            prefix="dd08-clock-fallback-", dir=ROOT / "build/tmp"
        ) as directory:
            directory = pathlib.Path(directory)
            source = directory / "fallback_probe.adb"
            source.write_text("""
with Guiyom_Test_Thread_CPU;
procedure Fallback_Probe is
  observed : Boolean;
  value : Long_Long_Integer;
  pragma Unreferenced (value);
begin
  if Guiyom_Test_Thread_CPU.available then raise Program_Error; end if;
  for resolution in Boolean loop
    observed := False;
    begin
      value := (if resolution then
        Guiyom_Test_Thread_CPU.reported_resolution_nanoseconds
        else Guiyom_Test_Thread_CPU.now_nanoseconds);
    exception when Program_Error => observed := True; end;
    if not observed then raise Program_Error; end if;
  end loop;
end Fallback_Probe;
""")
            subprocess.run(
                [compiler, "-q", "-gnat2022", "-gnatwa", "-gnatwe",
                 "-I" + str(ROOT / "tests"),
                 "-I" + str(ROOT / "tests/platform/thread_cpu_unsupported"),
                 str(source)],
                cwd=directory, check=True, timeout=60, capture_output=True,
            )
            subprocess.run([str(directory / "fallback_probe")],
                           check=True, timeout=10)


class OwnershipTests(unittest.TestCase):
    def test_exited_wrapper_does_not_hide_owned_group(self):
        from unittest.mock import Mock, patch
        import dd08_window_capacity as runner
        process = Mock(pid=12345, returncode=0)
        with patch.object(runner.os, "killpg") as kill:
            self.assertEqual(runner.settle_owned_group(process), 0)
        self.assertEqual([call.args for call in kill.call_args_list],
                         [(12345, runner.signal.SIGTERM),
                          (12345, runner.signal.SIGKILL)])
        process.wait.assert_any_call(timeout=10)

    def test_only_missing_group_is_ignored(self):
        from unittest.mock import Mock, patch
        import dd08_window_capacity as runner
        process = Mock(pid=12345, returncode=0)
        with patch.object(runner.os, "killpg",
                          side_effect=ProcessLookupError):
            runner.settle_owned_group(process)
        with patch.object(runner.os, "killpg", side_effect=PermissionError):
            with self.assertRaises(PermissionError):
                runner.settle_owned_group(process)


    def test_real_exited_wrapper_child_is_stopped(self):
        import time
        import dd08_window_capacity as runner
        (ROOT / "build/tmp").mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="dd08-owned-group-",
                                         dir=ROOT / "build/tmp") as directory:
            marker = pathlib.Path(directory) / "heartbeat"
            child = ("import signal,time; from pathlib import Path; "
                     "signal.signal(signal.SIGTERM,signal.SIG_IGN); "
                     "p=Path(" + repr(str(marker)) + "); "
                     "\nwhile True:\n p.write_text(str(time.monotonic_ns()));"
                     " time.sleep(.01)\n")
            leader = ("import subprocess,sys,time; from pathlib import Path; "
                      "subprocess.Popen([sys.executable,'-c'," + repr(child) + "]); "
                      "p=Path(" + repr(str(marker)) + "); "
                      "\nwhile not p.exists(): time.sleep(.01)\n")
            process = subprocess.Popen([sys.executable, "-c", leader],
                                       stdin=subprocess.DEVNULL,
                                       stdout=subprocess.DEVNULL,
                                       stderr=subprocess.DEVNULL,
                                       start_new_session=True)
            try:
                self.assertEqual(process.wait(timeout=10), 0)
            finally:
                runner.settle_owned_group(process)
            time.sleep(.05)
            stopped = marker.read_text()
            time.sleep(.1)
            self.assertEqual(marker.read_text(), stopped)


    def test_signal_during_settlement_is_delivered_after_kill_and_reap(self):
        import os
        import signal
        import time
        from unittest.mock import patch
        import dd08_window_capacity as runner
        (ROOT / "build/tmp").mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="dd08-cleanup-signal-",
                                         dir=ROOT / "build/tmp") as directory:
            marker = pathlib.Path(directory) / "heartbeat"
            child = ("import signal,time; from pathlib import Path; "
                     "signal.signal(signal.SIGTERM,signal.SIG_IGN); "
                     "p=Path(" + repr(str(marker)) + "); "
                     "\nwhile True:\n p.write_text(str(time.monotonic_ns()));"
                     " time.sleep(.01)\n")
            process = subprocess.Popen([sys.executable, "-c", child],
                                       stdin=subprocess.DEVNULL,
                                       stdout=subprocess.DEVNULL,
                                       stderr=subprocess.DEVNULL,
                                       start_new_session=True)
            previous = {sig: signal.getsignal(sig)
                        for sig in (signal.SIGINT, signal.SIGTERM)}
            original_wait = process.wait
            def inject_signal(timeout):
                if timeout == 5:
                    os.kill(os.getpid(), signal.SIGTERM)
                    raise subprocess.TimeoutExpired("injected wait", 5)
                return original_wait(timeout=timeout)
            try:
                deadline = time.monotonic() + 10
                while not marker.exists() and time.monotonic() < deadline:
                    time.sleep(.01)
                self.assertTrue(marker.exists())
                signal.signal(signal.SIGTERM, runner.interrupted)
                with patch.object(process, "wait", inject_signal):
                    with self.assertRaisesRegex(RuntimeError, "interrupted"):
                        runner.settle_owned_group(process)
                self.assertIsNotNone(process.returncode)
                stopped = marker.read_text()
                time.sleep(.1)
                self.assertEqual(marker.read_text(), stopped)
            finally:
                for sig, handler in previous.items():
                    signal.signal(sig, handler)
                if process.poll() is None:
                    runner.settle_owned_group(process)

    def run_fixture(self, failure=None, cleanup_failure=False, profiler=None):
        import contextlib
        import json
        from unittest.mock import Mock, patch
        import dd08_window_capacity as runner
        (ROOT / "build/tmp").mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="dd08-runner-",
                                         dir=ROOT / "build/tmp") as directory:
            directory = pathlib.Path(directory)
            binary = directory / "debug/guiyom-unit-tests"
            binary.parent.mkdir()
            binary.write_bytes(b"fixture")
            destination = directory / "results"
            client = Mock(returncode=0)
            if failure == "timeout":
                client.wait.side_effect = subprocess.TimeoutExpired("fixture", 180)
            server = Mock()
            server.poll.return_value = None

            def launch(*args, **kwargs):
                kwargs["stdout"].write(output().encode())
                kwargs["stderr"].write(b" 123 maximum resident set size\n")
                self.assertTrue(kwargs["start_new_session"])
                self.assertEqual(kwargs["stdin"], subprocess.DEVNULL)
                return client

            def settle(process):
                if cleanup_failure and process is client:
                    raise OSError("injected group settlement failure")
                return 0

            argv = ["probe", "--binary", str(binary), "--profile", "debug",
                    "--runs", "1", "--output", str(destination)]
            if profiler:
                argv += ["--profiler", profiler]
            with contextlib.ExitStack() as stack:
                for target, attribute, value in [
                    (runner.sys, "argv", argv), (runner.sys, "platform", "freebsd"),
                    (runner, "digest", lambda path: "fixture-sha"),
                    (runner, "launch_xvfb", lambda log: (server, ":fixture")),
                    (runner, "open_display", lambda display: None),
                    (runner.time, "sleep", lambda delay: None),
                    (runner.subprocess, "Popen", launch),
                    (runner, "settle_owned_group", settle),
                ]:
                    stack.enter_context(patch.object(target, attribute, value))
                if failure or cleanup_failure or profiler:
                    with self.assertRaises((OSError, RuntimeError,
                                            subprocess.TimeoutExpired)):
                        runner.main()
                else:
                    runner.main()
            suffix = "-" + profiler if profiler else ""
            return json.loads((destination / ("debug" + suffix +
                              "-receipt.json")).read_text())

    def test_success_is_terminal(self):
        receipt = self.run_fixture()
        self.assertEqual(receipt["status"], "passed")
        self.assertTrue(receipt["native_cpu_acceptance"])

    def test_primary_and_cleanup_failures_are_preserved(self):
        receipt = self.run_fixture("timeout", cleanup_failure=True)
        self.assertEqual(receipt["status"], "failed")
        self.assertIn("TimeoutExpired", receipt["error"])
        self.assertFalse(receipt["native_cpu_acceptance"])
        self.assertIn("injected group", receipt["cleanup_errors"][0])

    def test_cleanup_failure_cannot_pass(self):
        receipt = self.run_fixture(cleanup_failure=True)
        self.assertEqual(receipt["status"], "failed")
        self.assertTrue(receipt["cleanup_errors"])

    def test_profiler_cannot_claim_native_cpu(self):
        receipt = self.run_fixture(profiler="massif")
        self.assertFalse(receipt["native_cpu_acceptance"])
        self.assertEqual(receipt["status"], "failed")


if __name__ == "__main__":
    unittest.main()
