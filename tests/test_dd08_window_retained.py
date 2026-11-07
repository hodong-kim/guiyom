#!/usr/bin/env python3
# Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
# STRICTLY CONFIDENTIAL & PROPRIETARY
"""Retained-observer accounting, native boundary and terminal-failure checks."""
import contextlib
import io
import json
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import Mock, patch

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/testing"))
import dd08_window_retained as runner
import dd08_native_xcb_scale as native_scale

TREE = """snapshot=0
mem_heap_B=10
mem_heap_extra_B=8
mem_stacks_B=0
heap_tree=detailed
n2: 10 malloc
 n0: 3 owned leaf
 n0: 7 ??? unknown leaf
"""



class DemoAssetFenceTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name).resolve()
        self.binary = self.root / "build/bin/native/debug/guiyom-demo"
        self.binary.parent.mkdir(parents=True)
        self.binary.write_bytes(b"binary")
        for source, name in runner.DEMO_ASSETS:
            canonical = self.root / source
            staged = self.binary.parent / "demo" / name
            canonical.parent.mkdir(parents=True, exist_ok=True)
            staged.parent.mkdir(parents=True, exist_ok=True)
            canonical.write_bytes(source.encode())
            staged.write_bytes(source.encode())
        patcher = patch.object(runner, "ROOT", self.root)
        patcher.start()
        self.addCleanup(patcher.stop)

    def test_exact_three_pairs_and_changed_pair(self):
        before = runner.demo_asset_state(self.binary)
        self.assertEqual(set(before), {source for source, _ in runner.DEMO_ASSETS})
        self.assertEqual(before, runner.demo_asset_state(self.binary))
        source, name = runner.DEMO_ASSETS[0]
        (self.root / source).write_bytes(b"changed")
        (self.binary.parent / "demo" / name).write_bytes(b"changed")
        self.assertNotEqual(before, runner.demo_asset_state(self.binary))

    def test_missing_source_and_stage(self):
        for source, name in runner.DEMO_ASSETS:
            for path in (self.root / source, self.binary.parent / "demo" / name):
                data = path.read_bytes()
                path.unlink()
                with self.assertRaisesRegex(RuntimeError, "Missing"):
                    runner.demo_asset_state(self.binary)
                path.write_bytes(data)

    def test_mismatch(self):
        (self.binary.parent / "demo/sample.png").write_bytes(b"wrong")
        with self.assertRaisesRegex(RuntimeError, "differs"):
            runner.demo_asset_state(self.binary)

    def test_symlink_file_and_parent(self):
        path = self.binary.parent / "demo/sample.png"
        path.unlink()
        path.symlink_to(self.root / "demo/sample.png")
        with self.assertRaisesRegex(RuntimeError, "Symlinked"):
            runner.demo_asset_state(self.binary)
        path.unlink()
        path.write_bytes(b"demo/sample.png")
        folder = self.binary.parent / "demo"
        moved = folder.with_name("held-demo")
        folder.rename(moved)
        folder.symlink_to(moved, target_is_directory=True)
        with self.assertRaisesRegex(RuntimeError, "Symlinked"):
            runner.demo_asset_state(self.binary)

    def test_outside_and_non_regular(self):
        with self.assertRaisesRegex(RuntimeError, "outside"):
            runner.demo_asset_digest(self.root.parent / "outside")
        with self.assertRaisesRegex(RuntimeError, "outside"):
            runner.demo_asset_digest(self.root / "../outside")
        path = self.root / "assets/guiyom-logo.svg"
        path.unlink()
        path.mkdir()
        with self.assertRaisesRegex(RuntimeError, "non-regular"):
            runner.demo_asset_state(self.binary)

    def test_demo_source_includes_canonical_logo(self):
        state = {name: "observer" for name in runner.DEMO_OBSERVER_INPUTS}
        with patch.object(runner, "source_state", return_value=state), \
             patch.object(runner.subprocess, "check_output", return_value=""):
            result = runner.demo_source_state()
        for source, _ in runner.DEMO_ASSETS:
            self.assertEqual(result[source], runner.digest(self.root / source))


class XvfbStartupTests(unittest.TestCase):
    """Pure handshake/ownership checks; never launch or kill a real server."""
    def exercise(self, chunks, *, times=None, ready=True, exited=False,
                 error=None):
        process = Mock()
        process.poll.return_value = 1 if exited else None
        events = []
        pieces = iter(chunks)
        def read(fd, count):
            events.append(("read", fd, count))
            value = next(pieces)
            self.assertLessEqual(len(value), count)
            return value
        def close(fd):
            events.append(("close", fd))
        with patch.object(native_scale.shutil, "which", return_value="Xvfb"), \
             patch.object(native_scale.os, "pipe", return_value=(101, 102)), \
             patch.object(native_scale.os, "close", side_effect=close), \
             patch.object(native_scale.os, "read", side_effect=read), \
             patch.object(native_scale.subprocess, "Popen", return_value=process), \
             patch.object(native_scale.select, "select",
                          return_value=([101] if ready else [], [], [])) as select_call, \
             patch.object(native_scale.time, "monotonic",
                          side_effect=times, return_value=100.0), \
             patch.object(native_scale, "stop_owned") as stop:
            if error is None:
                returned, display = native_scale.launch_xvfb(io.BytesIO())
                self.assertIs(returned, process)
                self.assertEqual(display, ":123")
                stop.assert_not_called()
            else:
                with self.assertRaisesRegex(RuntimeError, error):
                    native_scale.launch_xvfb(io.BytesIO())
                stop.assert_called_once_with(process)
        self.assertEqual(events[0], ("close", 102))
        self.assertEqual(events[-1], ("close", 101))
        self.assertEqual(events.count(("close", 101)), 1)
        self.assertEqual(events.count(("close", 102)), 1)
        return events, select_call

    def test_complete_and_split_newline_frames(self):
        for chunks in ([b"123\n"], [b"123", b"\n"],
                       [b"1", b"2", b"3", b"\n"]):
            with self.subTest(chunks=chunks):
                events, _ = self.exercise(chunks)
                self.assertEqual(sum(event[0] == "read" for event in events),
                                 len(chunks))

    def test_partial_frame_eof_and_malformed_frames_fail(self):
        for chunks in ([b""], [b"123", b""]):
            self.exercise(chunks, error="EOF before newline")
        for value in (b"\n", b" 123\n", b"123 \n", b"-1\n", b"123\nextra",
                      b"\xff\n", b"123\r\n"):
            self.exercise([value], error="startup failed")
        self.exercise([b"1" * 32], error="exceeds 32 bytes")
        self.exercise([b"123\n"], exited=True, error="startup failed")

    def test_one_deadline_covers_all_chunks_and_timeout_reaps(self):
        _, selected = self.exercise([b"123", b"\n"], times=[100, 100, 105])
        self.assertEqual([call.args[3] for call in selected.call_args_list],
                         [20, 15])
        self.exercise([], ready=False, error="timed out")
        events, selected = self.exercise([b"123"], times=[100, 100, 120],
                                         error="timed out")
        self.assertEqual(selected.call_count, 1)
        self.assertEqual(sum(event[0] == "read" for event in events), 1)


class AccountingTests(unittest.TestCase):
    def test_disjoint_leaves_do_not_double_count_ancestors(self):
        value = runner.parse_massif_snapshot(TREE)
        self.assertEqual(value["requested_live_bytes"], 10)
        self.assertEqual(sum(x["requested_live_bytes"] for x in value["leaves"]), 10)
        self.assertTrue(value["leaves"][1]["incomplete_symbols"])

    def test_truncated_or_inconsistent_trees_fail(self):
        for text in (TREE.replace("n2:", "n3:"),
                     TREE.replace("n0: 7", "n0: 6"),
                     TREE.replace("mem_heap_B=10", "mem_heap_B=11"),
                     TREE.replace(" n0: 3", "   n0: 3"),
                     TREE + TREE):
            with self.subTest(text=text), self.assertRaises(RuntimeError):
                runner.parse_massif_snapshot(text)

    def test_phase_inventory_and_teardown_fail_closed(self):
        good = "DD08_RETAINED|prepared-settled|1|7960|1|1|164640|0|2|2|3|TRUE"
        self.assertEqual(runner.parse_phase(good, 1)["snapshots"], 1)
        for line in (good.replace("|TRUE", "|FALSE"),
                     good.replace("|1|1|164640", "|0|0|0"),
                     good.replace("|0|2|2|3|", "|1|2|2|3|"),
                     good.replace("|7960|", "|-1|"),
                     good.replace("prepared-settled", "unknown")):
            with self.subTest(line=line), self.assertRaises(RuntimeError):
                runner.parse_phase(line, 1)
        with self.assertRaises(RuntimeError):
            runner.parse_phase(good, 64)
        final = "DD08_RETAINED|fixture-scope-closed|1|0|0|0|0|0|0|0|1|FALSE"
        with self.assertRaises(RuntimeError):
            runner.parse_phase(final, 1)


    def test_candidate_lifecycle_records(self):
        def row(phase, candidate=0, owned=0, owned_boxes=0,
                published=0, published_boxes=0):
            flag = lambda value: "TRUE" if value else "FALSE"
            return (f"DD08_CANDIDATE|{phase}|{candidate}|{flag(owned)}|"
                    f"{flag(owned)}|{owned}|{owned_boxes}|{flag(published)}|"
                    f"{flag(published)}|{published}|{published_boxes}|0|0|0")
        samples = {
            "initial-captured": row("initial-captured", 7088),
            "initial-prepared": row("initial-prepared", 7088, 164640),
            "initial-published": row("initial-published", 7088, published=164640),
            "initial-settled": row("initial-settled", 7088, published=164640),
            "initial-disposed": row("initial-disposed", published=164640),
            "replacement-prepared": row("replacement-prepared", 7088, 164640,
                                        1, 164640),
            "replacement-published": row("replacement-published", 7088, 164640,
                                         0, 164640, 1),
            "replacement-settled": row("replacement-settled", 7088,
                                       published=164640, published_boxes=1),
            "candidate-scope-exited": row("candidate-scope-exited"),
        }
        for phase, text in samples.items():
            self.assertEqual(runner.parse_candidate_phase(text)["phase"], phase)
        invalid = [
            row("initial-captured", owned=164640),
            row("replacement-prepared", 7088, 164640, 0, 164640),
            row("replacement-published", 7088, 164640, 1, 164640, 0),
            row("initial-disposed", 7088, published=164640),
            row("candidate-scope-exited", published=164640),
            samples["initial-prepared"] + "|extra",
            samples["initial-prepared"].replace("|TRUE|", "|MAYBE|", 1),
            samples["initial-prepared"].replace("|7088|", "|-1|"),
        ]
        for text in invalid:
            with self.subTest(text=text), self.assertRaises(RuntimeError):
                runner.parse_candidate_phase(text)

    def test_box_candidate_lifetime_inventory(self):
        def row(phase, count=30, payload=100, captured=30, parent=1,
                holds=30, candidates=30, layouts=0, paragraphs=0, refs=0):
            return (f"DD08_BOX_CANDIDATE|{phase}|{count}|{payload}|{captured}|"
                    f"{parent}|{holds}|{candidates}|{layouts}|{paragraphs}|{refs}")
        for count in (0, 1, 30, 256):
            self.assertEqual(runner.parse_box_candidate_phase(
                row("captured", count, captured=count,
                    holds=count, candidates=count), count)["parent_holds"], 1)
        runner.parse_box_candidate_phase(row("candidate-created", captured=0,
            parent=0, holds=0, candidates=0), 30)
        runner.parse_box_candidate_phase(row("settled", parent=0, holds=0, candidates=0), 30)
        runner.parse_box_candidate_phase(row("disposed", payload=0, captured=0,
            parent=0, holds=0, candidates=0, layouts=30), 30)
        for line in (
                row("captured", captured=29), row("captured", parent=0),
                row("prepared", holds=0), row("completed", candidates=0),
                row("settled", parent=0, holds=0), row("disposed"), row("unknown"),
                row("captured", payload=-1), row("captured", count=1),
                row("box-scope-exited", payload=0, captured=0, parent=0,
                    holds=0, candidates=0, refs=1), row("captured") + "|extra"):
            with self.subTest(line=line), self.assertRaises((RuntimeError, ValueError)):
                runner.parse_box_candidate_phase(line, 30)

    def test_retained_scope_count_bounds(self):
        self.assertEqual(runner.retained_counts("box-candidate", None), [0, 1, 30, 256])
        self.assertEqual(runner.retained_counts("window", None), [0, 1, 64])
        self.assertEqual(runner.retained_counts("candidate", None), [0, 1, 64])
        for scope, counts in (("box-candidate", [257]), ("box-candidate", [64]),
                              ("window", [256]), ("box-candidate", [1, 1]),
                              ("box-candidate", []), ("unknown", [0])):
            with self.subTest(scope=scope, counts=counts), self.assertRaises(ValueError):
                runner.retained_counts(scope, counts)

    def test_signal_during_sealing_finishes_failed_receipt(self):
        self.run_fixture(signal_on_seal=True)

    def test_receipt_failure_preserves_primary_and_restores_handlers(self):
        self.run_fixture(receipt_failure=True)

    def test_box_scope_receipt_and_sealing_cancellation(self):
        self.run_fixture(scope="box-candidate")
        self.run_fixture(scope="box-candidate", signal_on_seal=True)

    def test_box_scope_rejects_changing_designated_payload(self):
        self.run_fixture(scope="box-candidate", corrupt_payload=True)

    def run_fixture(self, signal_on_seal=False, receipt_failure=False, scope="window", corrupt_payload=False):
        (ROOT / "build/tmp").mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="dd08-heap-runner-",
                                         dir=ROOT / "build/tmp") as directory:
            base = Path(directory)
            destination = base / "result"
            binary = base / "binary"
            binary.write_bytes(b"fixture")
            old_handlers = {sig: signal.getsignal(sig)
                            for sig in (signal.SIGINT, signal.SIGTERM)}
            server = Mock()
            server.poll.return_value = None
            client = Mock(returncode=0)
            client.poll.return_value = 0
            def spawn(*args, **kwargs):
                lines = []
                phases = runner.BOX_CANDIDATE_PHASES if scope == "box-candidate" else runner.PHASES
                for phase in phases:
                    window = 7960 if phase in ("empty-window", "attached",
                                               "prepared-settled", "warm128") else 0
                    lines.append(f"DD08_RETAINED|{phase}|0|{window}|0|0|0|0|0|0|0|FALSE")
                    if scope == "box-candidate":
                        live = phase in ("candidate-created", "captured", "prepared", "published", "completed", "settled")
                        held = phase in ("captured", "prepared", "published", "completed")
                        lines[-1] = f"DD08_BOX_CANDIDATE|{phase}|0|{100 if live else 0}|0|{int(held)}|0|0|0|0|0"
                        if corrupt_payload and phase == "settled":
                            lines[-1] = lines[-1].replace("|0|100|", "|0|101|", 1)
                    if phase != "io-warmup":
                        (destination / (phase + ".massif")).write_text(
                            TREE.replace("mem_heap_B=10", "mem_heap_B=10000")
                            .replace("n2: 10 malloc\n n0: 3 owned leaf\n n0: 7 ??? unknown leaf",
                                     "n0: 10000 malloc"))
                lines.append("Result: [SUCCESS] All test cases passed.")
                if receipt_failure:
                    lines = ["injected original child failure"]
                kwargs["stdout"].write(("\n".join(lines) + "\n").encode())
                return client
            def digest(path):
                if signal_on_seal and path.name == "stdout.log":
                    signal.getsignal(signal.SIGTERM)(signal.SIGTERM, None)
                return "fixture-sha"
            original_write = runner.write_receipt
            writes = 0
            def write(path, value):
                nonlocal writes
                writes += 1
                if receipt_failure and writes > 1:
                    raise OSError("injected receipt write failure")
                original_write(path, value)
            error_output = io.StringIO()
            with contextlib.ExitStack() as stack:
                for target, name, value in (
                    (runner, "source_state", lambda: {}),
                    (runner, "digest", digest),
                    (runner, "write_receipt", write),
                    (runner, "launch_xvfb", lambda log: (server, ":fixture")),
                    (runner, "open_display", lambda display: None),
                    (runner, "settle_owned_group", lambda process: 0),
                    (runner.subprocess, "Popen", spawn),
                ):
                    stack.enter_context(patch.object(target, name, value))
                stack.enter_context(contextlib.redirect_stderr(error_output))
                if signal_on_seal or receipt_failure or corrupt_payload:
                    with self.assertRaises((RuntimeError, OSError)):
                        runner.run_count(binary, "debug", 0, destination, "valgrind", scope=scope)
                else:
                    result = runner.run_count(binary, "debug", 0, destination, "valgrind", scope=scope)
                    self.assertEqual(result["status"], "passed")
                    self.assertEqual(result["children"], 0)
                    self.assertNotIn("fields", result)
                    self.assertEqual(result["command"][-2:], ["--dd08-box-candidate-retained-probe", "0"])
                    self.assertEqual(len(result["phases"]), 12)
            for sig, handler in old_handlers.items():
                self.assertEqual(signal.getsignal(sig), handler)
            if corrupt_payload:
                value = json.loads((destination / "receipt.json").read_text())
                self.assertEqual(value["status"], "failed")
                self.assertIn("designated size changed", value["error"])
            if signal_on_seal:
                value = json.loads((destination / "receipt.json").read_text())
                self.assertEqual(value["status"], "failed")
                self.assertEqual(value["interrupted_signal"], signal.SIGTERM)
            if receipt_failure:
                self.assertIn("injected receipt write failure", error_output.getvalue())
                self.assertIn("Retained child failed", error_output.getvalue())


@unittest.skipUnless(sys.platform.startswith(("linux", "freebsd")),
                     "native boundary is Linux/FreeBSD only")
class NativeBoundaryTests(unittest.TestCase):
    def test_c_monitor_boundary_and_missing_headers(self):
        compiler = shutil.which("clang") or shutil.which("cc")
        self.assertIsNotNone(compiler)
        (ROOT / "build/tmp").mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="dd08-heap-c-",
                                         dir=ROOT / "build/tmp") as directory:
            base = Path(directory)
            (base / "valgrind").mkdir()
            (base / "valgrind/valgrind.h").write_text(
                "extern int running; int monitor(const char *);\n"
                "#define RUNNING_ON_VALGRIND running\n"
                "#define VALGRIND_MONITOR_COMMAND(command) monitor(command)\n")
            test = base / "probe.c"
            test.write_text(r"""
#include <errno.h>
#include <stddef.h>
#include <string.h>
int guiyom_test_heap_snapshot_available(void);
int guiyom_test_heap_snapshot(const char *);
int running;
static int rejected;
int monitor(const char *command) {
    return rejected || strncmp(command, "detailed_snapshot ", 18) != 0;
}
int main(void) {
    char path[4096];
    if (guiyom_test_heap_snapshot_available() != 0) return 1;
    if (guiyom_test_heap_snapshot("path") != ENOTSUP) return 2;
    if (guiyom_test_heap_snapshot(NULL) != EINVAL) return 3;
    running = 1;
    if (guiyom_test_heap_snapshot_available() != 1) return 4;
    if (guiyom_test_heap_snapshot("") != EINVAL ||
        guiyom_test_heap_snapshot("bad path") != EINVAL ||
        guiyom_test_heap_snapshot("bad\npath") != EINVAL ||
        guiyom_test_heap_snapshot("bad\177path") != EINVAL) return 5;
    memset(path, 'x', sizeof(path));
    path[4076] = 0;
    if (guiyom_test_heap_snapshot(path) != 0) return 6;
    path[4076] = 'x'; path[4077] = 0;
    if (guiyom_test_heap_snapshot(path) != ENAMETOOLONG) return 7;
    rejected = 1;
    if (guiyom_test_heap_snapshot("path") != EIO) return 8;
    return 0;
}
""")
            source = ROOT / "tests/platform/linux_freebsd/guiyom-test-heap-snapshot.c"
            subprocess.run([compiler, "-std=c11", "-Wall", "-Wextra", "-Werror",
                            "-I" + str(base), str(source), str(test),
                            "-o", str(base / "probe")], check=True,
                           capture_output=True, timeout=30)
            subprocess.run([str(base / "probe")], check=True, timeout=10)
            test.write_text("""
#include <errno.h>
int guiyom_test_heap_snapshot_available(void);
int guiyom_test_heap_snapshot(const char *);
int main(void) {
 return guiyom_test_heap_snapshot_available() != 0 ||
        guiyom_test_heap_snapshot("path") != ENOTSUP;
}
""")
            subprocess.run([compiler, "-std=c11", "-Wall", "-Wextra", "-Werror",
                            "-Wno-builtin-macro-redefined", "-D__has_include(x)=0",
                            str(source), str(test), "-o", str(base / "unsupported")],
                           check=True, capture_output=True, timeout=30)
            subprocess.run([str(base / "unsupported")], check=True, timeout=10)

    def test_ada_bounds_before_native_copy_and_unsupported_body(self):
        compiler = shutil.which("gnatmake")
        cc = shutil.which("clang") or shutil.which("cc")
        self.assertIsNotNone(compiler)
        self.assertIsNotNone(cc)
        (ROOT / "build/tmp").mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="dd08-heap-ada-",
                                         dir=ROOT / "build/tmp") as directory:
            base = Path(directory)
            stub = base / "stub.c"
            stub.write_text("""
#include <string.h>
static int calls;
int guiyom_test_heap_snapshot_available(void) { return 1; }
int guiyom_test_heap_snapshot(const char *path) {
 ++calls; return strlen(path) == 4000 ? 0 : 5;
}
int native_calls(void) { return calls; }
""")
            subprocess.run([cc, "-c", str(stub), "-o", str(base / "stub.o")],
                           check=True, timeout=30)
            source = base / "probe.adb"
            source.write_text("""
with Guiyom_Test_Heap_Snapshot;
with Interfaces.C;
procedure Probe is
 use type Interfaces.C.int;
 function calls return Interfaces.C.int
  with Import, Convention => C, External_Name => "native_calls";
 procedure reject(path : String) is
  rejected : Boolean := False;
 begin
  begin Guiyom_Test_Heap_Snapshot.write_snapshot(path);
  exception when Program_Error => rejected := True; end;
  if not rejected then raise Program_Error; end if;
 end reject;
begin
 if not Guiyom_Test_Heap_Snapshot.available then raise Program_Error; end if;
 reject(""); reject("bad path"); reject(String'(1 => Character'Val(0)));
 reject(String'(1 => Character'Val(127)));
 reject(String'(1 .. 4001 => 'x'));
 if calls /= 0 then raise Program_Error; end if;
 Guiyom_Test_Heap_Snapshot.write_snapshot(String'(1 .. 4000 => 'x'));
 reject("native-failure");
 if calls /= 2 then raise Program_Error; end if;
end Probe;
""")
            subprocess.run(
                [compiler, "-q", "-gnat2022", "-gnatwa", "-gnatwe",
                 "-I" + str(ROOT / "tests"),
                 "-I" + str(ROOT / "tests/platform/linux_freebsd"),
                 str(source), "-largs", str(base / "stub.o")],
                cwd=base, check=True, capture_output=True, timeout=60)
            subprocess.run([str(base / "probe")], check=True, timeout=10)
            fallback = base / "fallback"
            fallback.mkdir()
            source = fallback / "fallback_probe.adb"
            source.write_text("""
with Guiyom_Test_Heap_Snapshot;
procedure Fallback_Probe is
 rejected : Boolean := False;
begin
 if Guiyom_Test_Heap_Snapshot.available then raise Program_Error; end if;
 begin Guiyom_Test_Heap_Snapshot.write_snapshot("path");
 exception when Program_Error => rejected := True; end;
 if not rejected then raise Program_Error; end if;
end Fallback_Probe;
""")
            subprocess.run(
                [compiler, "-q", "-gnat2022", "-gnatwa", "-gnatwe",
                 "-I" + str(ROOT / "tests"),
                 "-I" + str(ROOT / "tests/platform/heap_snapshot_unsupported"),
                 str(source)], cwd=fallback, check=True, capture_output=True, timeout=60)
            subprocess.run([str(fallback / "fallback_probe")], check=True, timeout=10)


class SelectionRetainedTests(unittest.TestCase):
    def test_selection_phase_and_census(self):
        row = runner.parse_selection_phase(
            "DD08_SELECTION_RETAINED|cold-inflight| 38| 65| 12| 8| 1")
        self.assertEqual(row["census"], 38)
        self.assertEqual(row["live_widget_holds"], 65)
        for line in (
                "DD08_SELECTION_RETAINED|cold-inflight|37|65|12|8|1",
                "DD08_SELECTION_RETAINED|unknown|38|65|12|8|1",
                "DD08_SELECTION_RETAINED|cold-inflight|38|-1|12|8|1",
                "DD08_SELECTION_RETAINED|fixture-closed|0|0|0|0|1"):
            with self.assertRaises(RuntimeError):
                runner.parse_selection_phase(line)
        runner.parse_selection_phase("DD08_SELECTION_RETAINED|scope-closed|0|0|0|0|0")

    def test_selection_scope_has_one_actual_fixture(self):
        self.assertEqual(runner.retained_counts("selection", None), [1])
        self.assertEqual(runner.retained_counts("selection", [1]), [1])
        for counts in ([0], [2], [1, 1]):
            with self.assertRaises(ValueError):
                runner.retained_counts("selection", counts)

    def test_recorded_samples_are_not_exact_peak(self):
        result = runner.recorded_heap_samples(
            "desc: example\nsnapshot=0\ntime=0\nmem_heap_B=5\n"
            "snapshot=1\ntime=9\nmem_heap_B=12\n")
        self.assertEqual(result["maximum_recorded_requested_live_bytes"], 12)
        self.assertIn("not an exact", result["qualification"])
        for malformed in ("", "snapshot=0\ntime=0\n",
                          "snapshot=0\ntime=0\nmem_heap_B=1\nmem_heap_B=2\n"):
            with self.assertRaises(RuntimeError):
                runner.recorded_heap_samples(malformed)

class DemoRetainedTests(unittest.TestCase):
    @staticmethod
    def transcript():
        lines = ["DD08_DEMO_WORKLOAD| 800| 600| 128"]
        for phase, page in runner.DEMO_PHASES:
            counters = "-1|-1|-1|0" if phase == "application-closed" else (
                f"481|15|16|{128 if phase == 'warm' else 0}")
            lines.append(f"DD08_DEMO_HEAP|{phase}|{page}|{counters}")
        return "\n".join(lines + ["DD08_DEMO_HEAP_PASS"]) + "\n"

    @staticmethod
    def filenames():
        return [runner.demo_snapshot_name(*pair) for pair in runner.DEMO_PHASES]

    def test_complete_demo_protocol_and_unqueried_teardown(self):
        text = "DD08_ADMISSION_CENSUS|native-ready|...\n" + self.transcript()
        parsed = runner.parse_demo_output(text, self.filenames())
        self.assertEqual(parsed["workload"], dict(client_width=800, client_height=600,
                                                warm_prepare_calls_per_page=128))
        rows = parsed["phases"]
        self.assertEqual(len(rows), 28)
        self.assertEqual(sum(row["warm_calls"] for row in rows), 12 * 128)
        self.assertEqual(rows[-1]["descendants"], -1)
        self.assertEqual(rows[-1]["snapshot"], "application-closed.massif")
        # Native readiness need not have materialized the List yet.
        rows = runner.parse_demo_output(text.replace("481|15|16|0", "466|0|16|0", 1),
                                        self.filenames())["phases"]
        self.assertEqual(rows[0]["list_rows"], 0)

    def test_demo_rejects_phase_order_count_and_terminal_errors(self):
        good = self.transcript()
        lines = good.splitlines()
        invalid = [
            "\n".join(lines[1:]), "\n".join(lines[1:2] + lines[:1] + lines[2:]),
            good.replace("|cold|OVERVIEW_PAGE|", "|cold|BASICS_PAGE|", 1),
            good.replace("native-ready", "unknown", 1),
            good.replace("481|15|16|0", "482|15|16|0", 1),
            good.replace("481|15|16|128", "481|15|16|127", 1),
            good.replace("481|15|16|128", "482|16|16|128", 1),
            good.replace("|16|", "|15|", 1),
            good.replace("|-1|-1|-1|0", "|0|0|0|0"),
            good.replace("DD08_DEMO_HEAP_PASS", ""),
            good + "DD08_DEMO_HEAP_PASS\n", "DD08_DEMO_HEAP_PASS\n" + good,
            good + lines[0] + "\n", good + "DD08_DEMO_CPU_PASS\n",
            good + "DD08_ADMISSION_PROBE_GREEN_PASS\n",
            good.replace("|481|", "|+481|", 1),
            good.replace("|481|", "|-481|", 1),
            good.replace("|NONE|", "|../escape|", 1),
            good.replace("| 800|", "| 0|", 1),
            good.replace("| 800|", "| 9223372036854775808|", 1),
            good.replace("| 128", "| 127", 1),
            lines[0] + "\n" + good,
        ]
        for text in invalid:
            with self.subTest(text=text), self.assertRaises(RuntimeError):
                runner.parse_demo_output(text, self.filenames())

    def test_demo_rejects_missing_extra_or_unsafe_snapshot_names(self):
        names = self.filenames()
        for bad in (names[:-1], names + ["extra.massif"], names + names[:1],
                    ["../" + names[0]] + names[1:],
                    [names[0].upper()] + names[1:]):
            with self.subTest(names=bad), self.assertRaises(RuntimeError):
                runner.parse_demo_output(self.transcript(), bad)
        with self.assertRaises(RuntimeError):
            runner.demo_snapshot_name("cold", "../escape")

    def test_demo_counts_and_fixed_binary_allowlist(self):
        self.assertEqual(runner.retained_counts("demo", None), [1])
        for counts in ([], [0], [1], [128]):
            with self.assertRaises(ValueError):
                runner.retained_counts("demo", counts)
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            binary = root / "build/bin/native/debug/guiyom-demo"
            binary.parent.mkdir(parents=True)
            binary.write_bytes(b"fixed-demo")
            other = binary.with_name("arbitrary")
            other.write_bytes(b"other")
            noncanonical = root / "build/tmp/arbitrary/debug/guiyom-demo"
            noncanonical.parent.mkdir(parents=True)
            noncanonical.write_bytes(b"misnamed")
            with patch.object(runner, "ROOT", root):
                runner.validate_binary(binary, "debug", "demo")
                for path, profile, scope in ((other, "debug", "demo"),
                        (noncanonical, "debug", "demo"),
                        (binary, "release", "demo"), (binary, "debug", "window")):
                    with self.assertRaises(ValueError):
                        runner.validate_binary(path, profile, scope)

    def test_demo_source_fence_requires_observers_and_demo_inputs(self):
        names = runner.DEMO_OBSERVER_INPUTS
        with patch.object(runner, "source_state", return_value=dict.fromkeys(names, "sha")), \
             patch.object(runner.subprocess, "check_output", return_value=""), \
             patch.object(runner, "demo_asset_digest", return_value="asset-sha"):
            self.assertEqual(set(runner.demo_source_state()),
                             set(names) | {source for source, _ in runner.DEMO_ASSETS})
        for missing in names:
            state = {name: "sha" for name in names if name != missing}
            with self.subTest(missing=missing), \
                 patch.object(runner, "source_state", return_value=state), \
                 patch.object(runner.subprocess, "check_output", return_value=""), \
                 patch.object(runner, "demo_asset_digest", return_value="asset-sha"), \
                 self.assertRaisesRegex(RuntimeError, "Missing Demo/diagnostic"):
                runner.demo_source_state()

    def test_aggregated_leaf_retains_exact_root_partition(self):
        aggregated = TREE.replace("??? unknown leaf",
            "in 3 places, all below massif's threshold (0.1%)")
        result = runner.parse_massif_snapshot(aggregated)
        self.assertEqual(result["requested_live_bytes"], 10)
        self.assertEqual(result["estimated_overhead_bytes"], 8)
        self.assertEqual(sum(leaf["requested_live_bytes"] for leaf in result["leaves"]), 10)
        self.assertTrue(result["leaves"][1]["aggregated"])
        with self.assertRaises(RuntimeError):
            runner.parse_massif_snapshot(aggregated.replace("n0: 7", "n0: 6"))

    def test_original_scopes_keep_zero_threshold(self):
        for scope in ("window", "candidate", "box-candidate", "selection"):
            with self.subTest(scope=scope), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary)
                binary = root / "guiyom-unit-tests"
                binary.write_bytes(b"fixture")
                server = Mock()
                server.poll.return_value = None
                commands = []
                def spawn(command, **kwargs):
                    commands.append(command)
                    raise RuntimeError("stop after command inspection")
                with patch.object(runner, "source_state", return_value={}), \
                     patch.object(runner, "launch_xvfb", return_value=(server, ":fixture")), \
                     patch.object(runner, "open_display"), \
                     patch.object(runner, "settle_owned_group", return_value=0), \
                     patch.object(runner.subprocess, "Popen", side_effect=spawn):
                    with self.assertRaises(RuntimeError):
                        runner.run_count(binary, "debug", 1, root / "result", "valgrind", scope)
                self.assertEqual(len(commands), 1)
                self.assertIn("--threshold=0", commands[0])
                self.assertNotIn("--threshold=0.1", commands[0])

    def test_demo_runner_receipt_and_failure_cleanup(self):
        for failure in (None, "cleanup", "missing-observer", "missing-snapshot",
                        "duplicate-pass", "symlink", "live-snapshot-budget",
                        "live-aggregate-budget", "live-lifetime-budget", "changed-asset",
                        "cleanup-asset", "missing-asset", "prelaunch-asset"):
            with self.subTest(failure=failure), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary)
                binary = root / "build/bin/native/debug/guiyom-demo"
                binary.parent.mkdir(parents=True)
                binary.write_bytes(b"demo")
                for source, name in runner.DEMO_ASSETS:
                    canonical = root / source
                    staged = binary.parent / "demo" / name
                    canonical.parent.mkdir(parents=True, exist_ok=True)
                    staged.parent.mkdir(parents=True, exist_ok=True)
                    canonical.write_bytes(source.encode())
                    staged.write_bytes(source.encode())
                if failure == "missing-asset":
                    (binary.parent / "demo/sample.png").unlink()
                destination = root / "result"
                server, child = Mock(), Mock(returncode=0)
                server.poll.return_value = None
                child.poll.return_value = 0
                settled = []
                launched = []
                def open_fixture_display(display):
                    if failure == "prelaunch-asset":
                        (binary.parent / "demo/sample.png").write_bytes(b"changed")
                def settle(process):
                    settled.append(process)
                    if failure == "cleanup-asset" and process is child:
                        (binary.parent / "demo/sample.png").write_bytes(b"changed")
                    if failure == "cleanup" and process is child:
                        raise RuntimeError("injected cleanup uncertainty")
                    return 0
                def spawn(command, **kwargs):
                    launched.append(command)
                    self.assertEqual(command[-2:], [str(binary), "--dd08-demo-retained-probe"])
                    self.assertIn("--threshold=0.1", command)
                    self.assertNotIn("--threshold=0", command)
                    for name in self.filenames():
                        (destination / name).write_text(TREE)
                    if failure == "missing-snapshot":
                        (destination / self.filenames()[0]).unlink()
                    if failure == "symlink":
                        name = destination / self.filenames()[0]
                        name.unlink()
                        name.symlink_to(destination / self.filenames()[1])
                    (destination / "lifetime.out").write_text(
                        "snapshot=0\ntime=0\nmem_heap_B=10\n")
                    if failure in ("live-snapshot-budget", "live-aggregate-budget",
                                   "live-lifetime-budget"):
                        child.poll.return_value = None
                        names = (self.filenames()[:5] if failure == "live-aggregate-budget"
                                 else ["lifetime.out"] if failure == "live-lifetime-budget"
                                 else self.filenames()[:1])
                        size = (60 if failure == "live-aggregate-budget" else
                                129 if failure == "live-lifetime-budget" else 65) * 1024**2
                        for name in names:
                            with (destination / name).open("wb") as oversized:
                                oversized.truncate(size)
                    if failure == "changed-asset":
                        # Even an equal source/stage replacement is not the
                        # originally fenced workload and must fail acceptance.
                        (root / "assets/guiyom-logo.svg").write_bytes(b"changed")
                        (binary.parent / "demo/guiyom-logo.svg").write_bytes(b"changed")
                    text = self.transcript()
                    if failure == "duplicate-pass":
                        text += "DD08_DEMO_HEAP_PASS\n"
                    kwargs["stdout"].write(text.encode())
                    return child
                sources = Mock(return_value={"demo/main.adb": "sha"})
                if failure == "missing-observer":
                    sources.side_effect = RuntimeError("Missing Demo/diagnostic observer source input")
                with contextlib.ExitStack() as stack:
                    for target, name, value in (
                        (runner, "ROOT", root), (runner, "demo_source_state", sources),
                        (runner, "launch_xvfb", lambda log: (server, ":fixture")),
                        (runner, "open_display", open_fixture_display),
                        (runner, "settle_owned_group", settle),
                        (runner.subprocess, "Popen", spawn)):
                        stack.enter_context(patch.object(target, name, value))
                    if failure is None:
                        result = runner.run_count(binary, "debug", 1, destination, "valgrind", "demo")
                        self.assertEqual(result["status"], "passed")
                        self.assertEqual(len(result["phases"]), 28)
                        self.assertEqual(len(result["runtime_assets"]), 3)
                        self.assertTrue(result["runtime_assets_unchanged"])
                        self.assertNotIn("fields", result)
                        self.assertIn("0.1%", result["call_tree"])
                        self.assertIn("no fine attribution", result["call_tree"])
                        self.assertEqual(result["snapshot_budget"]["total_bytes"], 256 * 1024**2)
                        self.assertEqual(result["phases"][-1]["massif"]["requested_live_bytes"], 10)
                    else:
                        with self.assertRaises(RuntimeError):
                            runner.run_count(binary, "debug", 1, destination, "valgrind", "demo")
                    receipt = json.loads((destination / "receipt.json").read_text())
                    self.assertEqual(receipt["status"], "passed" if failure is None else "failed")
                    if failure in ("missing-observer", "missing-asset"):
                        self.assertEqual(settled, [])
                        self.assertEqual(launched, [])
                    elif failure == "prelaunch-asset":
                        self.assertEqual(settled, [server])
                        self.assertEqual(launched, [])
                    else:
                        self.assertEqual(settled, [child, server])
                    if failure == "cleanup":
                        self.assertEqual(len(receipt["cleanup_errors"]), 1)
                    if failure and failure.startswith("live-"):
                        self.assertIn("output budget exceeded", receipt["error"])
                        self.assertEqual(receipt["phases"], [])



if __name__ == "__main__":
    unittest.main()
