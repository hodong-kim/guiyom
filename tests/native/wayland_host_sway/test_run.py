"""Deterministic regression checks for owned-group settlement, without a desktop."""
import importlib.util
from pathlib import Path
import signal
import socket
import json
import hashlib
import os
import unittest
import tempfile
from unittest.mock import Mock, patch

spec = importlib.util.spec_from_file_location("sway_supervisor", Path(__file__).with_name("run.py"))
supervisor = importlib.util.module_from_spec(spec)
spec.loader.exec_module(supervisor)


class Settlement(unittest.TestCase):
    def exercise(self, disappear_on):
        process = Mock(pid=12345)
        process.poll.return_value = 0  # Leader exit alone must not settle descendants.
        live = True
        sent = []

        def killpg(pid, sig):
            nonlocal live
            self.assertEqual(pid, process.pid)
            if not live:
                raise ProcessLookupError
            if sig:
                sent.append(sig)
                if sig == disappear_on:
                    live = False

        tick = 0

        def monotonic():
            nonlocal tick
            tick += 0.5
            return tick

        with patch.object(supervisor.os, "killpg", side_effect=killpg), \
             patch.object(supervisor.time, "monotonic", side_effect=monotonic), \
             patch.object(supervisor.time, "sleep"):
            result = supervisor.settle(process)
        return result, sent, process

    def test_absent_owner(self):
        self.assertTrue(supervisor.settle(None))

    def test_term_settles(self):
        result, sent, process = self.exercise(signal.SIGTERM)
        self.assertTrue(result)
        self.assertEqual(sent, [signal.SIGTERM])
        process.wait.assert_called_once_with(timeout=1)

    def test_exited_leader_does_not_hide_live_descendant(self):
        result, sent, process = self.exercise(signal.SIGKILL)
        self.assertTrue(result)
        self.assertEqual(sent, [signal.SIGTERM, signal.SIGKILL])
        self.assertGreater(process.poll.call_count, 0)

    def test_unsettled_group_is_failure(self):
        result, sent, process = self.exercise(None)
        self.assertFalse(result)
        self.assertEqual(sent, [signal.SIGTERM, signal.SIGKILL])
        process.wait.assert_not_called()

    def test_already_absent_group_reaps_exact_leader(self):
        process = Mock(pid=12345)
        with patch.object(supervisor.os, "killpg", side_effect=ProcessLookupError):
            self.assertTrue(supervisor.settle(process))
        process.wait.assert_called_once_with(timeout=1)


class OwnedLoss(unittest.TestCase):
    def test_wire_audit_allows_no_post_stop_requests(self):
        log = "[before] -> wl_display.sync()\nSWAY_DISPATCH_STOP error=32\nlocal retirement\n"
        self.assertEqual(supervisor.post_stop_requests(log), 0)

    def test_wire_audit_counts_product_or_fixture_requests(self):
        log = "SWAY_DISPATCH_STOP error=32\n[after] -> wl_surface.commit()\n"
        self.assertEqual(supervisor.post_stop_requests(log), 1)

    def test_wire_audit_requires_exact_stop_receipt(self):
        for log in ("no stop", "SWAY_DISPATCH_STOP a\nSWAY_DISPATCH_STOP b"):
            with self.assertRaises(RuntimeError):
                supervisor.post_stop_requests(log)

    def test_missing_marker(self):
        with tempfile.TemporaryDirectory() as directory:
            self.assertFalse(supervisor.loss_ready(Path(directory)))

    def test_exact_marker(self):
        with tempfile.TemporaryDirectory() as directory:
            stage = Path(directory)
            (stage / "loss-ready").write_bytes(b"guiyom-owned-loss-v1\n")
            self.assertTrue(supervisor.loss_ready(stage))

    def test_wrong_payload(self):
        with tempfile.TemporaryDirectory() as directory:
            stage = Path(directory)
            (stage / "loss-ready").write_bytes(b"x" * len(b"guiyom-owned-loss-v1\n"))
            with self.assertRaises(RuntimeError):
                supervisor.loss_ready(stage)

    def test_symlink_marker_refused(self):
        with tempfile.TemporaryDirectory() as directory:
            stage = Path(directory)
            (stage / "target").write_bytes(b"guiyom-owned-loss-v1\n")
            (stage / "loss-ready").symlink_to(stage / "target")
            with self.assertRaises(RuntimeError):
                supervisor.loss_ready(stage)

    def test_only_exact_live_group_is_signalled(self):
        process = Mock(pid=12345)
        process.poll.return_value = None
        with patch.object(supervisor, "loss_ready", return_value=True), \
             patch.object(supervisor.os, "getpgid", return_value=12345), \
             patch.object(supervisor.os, "killpg") as kill:
            result = supervisor.inject_owned_loss(process, Path("/unused"))
        kill.assert_called_once_with(12345, signal.SIGTERM)
        self.assertTrue(result["loss_injected"])
        self.assertEqual(result["loss_pid"], 12345)

    def test_no_signal_without_ready_live_exact_owner(self):
        for ready, exit_code, group in ((False, None, 12345), (True, 0, 12345), (True, None, 67890)):
            process = Mock(pid=12345)
            process.poll.return_value = exit_code
            with patch.object(supervisor, "loss_ready", return_value=ready), \
                 patch.object(supervisor.os, "getpgid", return_value=group), \
                 patch.object(supervisor.os, "killpg") as kill:
                with self.assertRaises(RuntimeError):
                    supervisor.inject_owned_loss(process, Path("/unused"))
                kill.assert_not_called()


class LateInput(unittest.TestCase):
    LOG = """SWAY_LATE_HOLD surface=9 epoch=1 request=1
SWAY_LATE_CONTROL_DONE
SWAY_LATE_BARRIER surface=9 prepared=0 depth=0
SWAY_LATE_REVOKE role_retired=1 target_returned=0
SWAY_LATE_DISPATCH_BEGIN surface=9
[time] {Default Queue} wl_pointer#8.enter(13, wl_surface#9, 52.00000000, 19.00000000)
[time] {Default Queue} wl_pointer#8.button(14, 2501, 272, 1)
[time] {Default Queue} wl_pointer#8.button(15, 2502, 272, 0)
SWAY_LATE_DISPATCH_END surface=9
"""

    def exercise_main_failure(self, consumer_failure=False, expired=False, expire_before_client=False, late_exit=None, mode="late-input"):
        # No external process or desktop: fake only process launch/settlement,
        # retaining the real supervisor control flow and result-file publication.
        temporary = Path.cwd() / "build/tmp"
        with tempfile.TemporaryDirectory(dir=temporary, prefix="t") as directory:
            root = Path(directory)
            script = root / "tests/native/wayland_host_sway/run.py"
            script.parent.mkdir(parents=True)
            script.write_text("test supervisor identity")
            stage = root / "build/tmp/sdk"
            consumer = stage / "bin/consumer"
            consumer.parent.mkdir(parents=True)
            consumer.write_text("test consumer identity")
            consumer.chmod(0o700)
            (stage / "build-receipt.json").write_text("{}")
            launched = []
            real_deadline = supervisor.phase_deadline
            budget_calls = 0
            def budget(execution_deadline, seconds):
                nonlocal budget_calls
                budget_calls += 1
                if expire_before_client and seconds == 90:
                    raise RuntimeError("owned execution deadline exhausted")
                return real_deadline(execution_deadline, seconds)

            def launch(argv, **kwargs):
                process = Mock(pid=12345 + len(launched))
                if not launched:
                    path = Path(kwargs["env"]["XDG_RUNTIME_DIR"]) / "wayland-test"
                    connection = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
                    connection.bind(str(path))
                    connection.close()
                    process.poll.return_value = None
                    process.returncode = late_exit
                else:
                    kwargs["stdout"].write(b"FAIL capture deadline before selection\n" if consumer_failure
                                           else f"PASS sway-public-host {mode} default\n".encode())
                    kwargs["stdout"].flush()
                    process.poll.return_value = 87 if consumer_failure else 0
                    process.returncode = 87 if consumer_failure else 0
                launched.append(process)
                return process

            with patch.object(supervisor, "__file__", str(script)), \
                 patch("sys.argv", ["run.py", str(consumer), "--mode", mode]), \
                 patch.object(supervisor.subprocess, "check_output", side_effect=["head\n", "sway 1.12\n", ""]), \
                 patch.object(supervisor.subprocess, "Popen", side_effect=launch), \
                 patch.object(supervisor, "settle", return_value=True), \
                 patch.object(supervisor, "phase_deadline", side_effect=budget), \
                 patch.object(supervisor, "pin_source_objects", return_value={}), \
                 patch.object(supervisor, "verify_source_objects"), \
                 patch.object(supervisor, "audit_clipped_hit" if mode=="clipped-hit" else "audit_late_input", return_value={}, side_effect=None if late_exit is not None
                              else RuntimeError("injected audit refusal")):
                result = supervisor.main(execution_deadline=0 if expired else None)
            receipts = list((root / "build/tmp").glob("sway-run-*/result.json"))
            self.assertEqual(len(receipts), 1)
            receipt = json.loads(receipts[0].read_text())
            self.assertEqual(receipt["error"], "unexpected compositor exit during settlement" if late_exit is not None
                             else "owned execution deadline exhausted" if expired or expire_before_client
                             else "consumer failed: FAIL capture deadline before selection"
                             if consumer_failure else "injected audit refusal")
            self.assertEqual(len(launched), 0 if expired else 1 if expire_before_client else 2)
            self.assertFalse(receipt["passed"])
            self.assertEqual(result, 1)

    def test_audit_exception_cannot_preserve_consumer_success(self):
        self.exercise_main_failure()

    def test_clipped_hit_main_launches_before_audit_and_preserves_failure(self):
        self.exercise_main_failure(mode="clipped-hit")

    def test_consumer_failure_precedes_missing_later_audit(self):
        self.exercise_main_failure(consumer_failure=True)

    def test_expired_budget_launches_no_owned_child(self):
        self.exercise_main_failure(expired=True)

    def test_budget_expiring_after_startup_launches_no_consumer(self):
        self.exercise_main_failure(expire_before_client=True)

    def test_phase_budget_uses_only_remaining_time(self):
        with patch.object(supervisor.time, "monotonic", return_value=100):
            self.assertEqual(supervisor.phase_deadline(102, 12), 102)
            self.assertEqual(supervisor.phase_deadline(102, 90), 102)
            self.assertEqual(supervisor.phase_deadline(None, 12), 112)
            with self.assertRaisesRegex(RuntimeError, "deadline exhausted"):
                supervisor.phase_deadline(100, 90)

    def test_late_compositor_crash_or_unowned_termination_refuses_pass(self):
        for code in (-11, -15):
            with self.subTest(code=code):
                self.exercise_main_failure(late_exit=code)

    def test_only_exact_authorized_loss_allows_sigterm(self):
        result = {"sway_exit": -15, "loss_injected": True, "sway_pid": 42,
                  "loss_pid": 42, "loss_pgid": 42, "loss_signal": 15}
        self.assertTrue(supervisor.compositor_exit_accepted("compositor-loss", result))
        self.assertFalse(supervisor.compositor_exit_accepted("late-input", result))
        for key, value in (("loss_injected", False), ("loss_pid", 43), ("loss_signal", 9),
                           ("sway_exit", -11)):
            with self.subTest(key=key):
                self.assertFalse(supervisor.compositor_exit_accepted("compositor-loss", dict(result, **{key: value})))
        self.assertTrue(supervisor.compositor_exit_accepted("late-input", {"sway_exit": 0}))

    def test_exact_live_native_sequence(self):
        result = supervisor.audit_late_input(self.LOG)
        self.assertEqual(result["surface"], 9)
        self.assertEqual(result["pointer"], 8)
        self.assertEqual(result["undiscarded_buttons"], 2)

    def test_missing_duplicate_or_reordered_boundaries(self):
        for changed in (
            self.LOG.replace("SWAY_LATE_CONTROL_DONE\n", ""),
            self.LOG + "SWAY_LATE_BARRIER surface=9 prepared=0 depth=0\n",
            self.LOG.replace("SWAY_LATE_CONTROL_DONE", "TEMP").replace(
                "SWAY_LATE_BARRIER surface=9 prepared=0 depth=0", "SWAY_LATE_CONTROL_DONE").replace(
                "TEMP", "SWAY_LATE_BARRIER surface=9 prepared=0 depth=0"),
        ):
            with self.subTest(changed=changed), self.assertRaises(RuntimeError):
                supervisor.audit_late_input(changed)

    def test_wrong_identity_or_missing_button(self):
        for changed in (
            self.LOG.replace("wl_surface#9", "wl_surface#10"),
            self.LOG.replace("wl_pointer#8.button(15", "wl_pointer#7.button(15"),
            self.LOG.replace("[time] {Default Queue} wl_pointer#8.button(15, 2502, 272, 0)\n", ""),
            self.LOG.replace("2501, 272, 1", "2501, 272, 0"),
            self.LOG.replace("surface=9 prepared=0", "surface=9 prepared=1"),
            self.LOG.replace("target_returned=0", "target_returned=1"),
            self.LOG.replace("epoch=1", "epoch=0"),
        ):
            with self.subTest(changed=changed), self.assertRaises(RuntimeError):
                supervisor.audit_late_input(changed)

    def test_discarded_early_or_destroyed_events(self):
        for changed in (
            self.LOG.replace("wl_pointer#8.enter", "discarded wl_pointer#8.enter"),
            self.LOG.replace("SWAY_LATE_CONTROL_DONE", "discarded [zombie]#8.[event 0]\nSWAY_LATE_CONTROL_DONE"),
            self.LOG.replace("SWAY_LATE_BARRIER", "[time] wl_pointer#8.frame()\nSWAY_LATE_BARRIER"),
            self.LOG.replace("SWAY_LATE_DISPATCH_BEGIN", "[time] -> wl_surface#9.destroy()\nSWAY_LATE_DISPATCH_BEGIN"),
        ):
            with self.subTest(changed=changed), self.assertRaises(RuntimeError):
                supervisor.audit_late_input(changed)

    def test_duplicate_enter_or_button(self):
        for event in (
            "[time] wl_pointer#8.enter(13, wl_surface#9, 52.0, 19.0)\n",
            "[time] wl_pointer#8.button(15, 2502, 272, 0)\n",
        ):
            with self.subTest(event=event), self.assertRaises(RuntimeError):
                supervisor.audit_late_input(self.LOG.replace("SWAY_LATE_DISPATCH_END", event + "SWAY_LATE_DISPATCH_END"))


class BufferRetirement(unittest.TestCase):
    PIN = {"sway": {"version": "1.12-1"}, "libwlroots-0.20": {"version": "0.20.2-1"},
           "libwayland-server0": {"version": "1.26.0-1"},
           "libwayland-client0": {"version": "1.26.0-1"},
           "libpixman-1-0": {"version": "0.46.4-1+b2"}}
    COMPOSITOR = "Sway version 1.12\nCreating pixman renderer\n"
    LOG = """[time] {Default Queue} -> wl_shm_pool#11.create_buffer(new id wl_buffer#12, 0, 240, 192, 960, 0)
[time] {Default Queue} -> wl_surface#9.attach(wl_buffer#12, 0, 0)
[time] {Default Queue} -> wl_surface#9.commit()
SWAY_BUFFER_FENCE_REQUEST surface=9 foreign=14,13,15,0 queues=isolated
SWAY_BUFFER_FENCE_DONE surface=9
SWAY_BUFFER_HOLD surface=9
[time] {Default Queue} -> wl_surface#9.attach(nil, 0, 0)
[time] {Default Queue} -> wl_surface#9.commit()
SWAY_BUFFER_ROLE_RETURNED target_returned=0
[time] {Default Queue} -> wl_surface#9.destroy()
SWAY_BUFFER_NATIVE_RETURNED target_returned=0
SWAY_BUFFER_PRE_RELEASE_HELD target_returned=0
SWAY_BUFFER_BARRIER surface=9 prepared=0 depth=0
SWAY_BUFFER_DISPATCH_BEGIN surface=9
[time] {Default Queue} wl_buffer#12.release()
SWAY_BUFFER_DISPATCH_END surface=9
SWAY_BUFFER_IN_TURN_HELD target_returned=0
SWAY_BUFFER_TARGET_RETURNED count=1
"""

    def test_exact_original_and_release_lifetime(self):
        result = supervisor.audit_buffer_retirement(self.LOG, self.COMPOSITOR, self.PIN)
        self.assertEqual(result["buffer"], 12)
        self.assertTrue(result["original_shm_retained_while_mapped"])
        self.assertTrue(result["target_held_inside_release_turn"])

    def test_equal_numeric_foreign_id_is_not_host_identity(self):
        log = self.LOG.replace("foreign=14,13,15,0", "foreign=14,13,12,0").replace(
            "SWAY_BUFFER_FENCE_DONE", "[time] {Sway Control} wl_buffer#12.release()\nSWAY_BUFFER_FENCE_DONE")
        result = supervisor.audit_buffer_retirement(log, self.COMPOSITOR, self.PIN)
        self.assertEqual(result["undiscarded_release"], 1)

    def test_foreign_or_unqualified_release_cannot_satisfy_host(self):
        for tag in ("Sway Control", "Sway App", "Other"):
            log = self.LOG.replace("[time] {Default Queue} wl_buffer#12.release()",
                                   "[time] {" + tag + "} wl_buffer#12.release()")
            with self.subTest(tag=tag), self.assertRaises(RuntimeError):
                supervisor.audit_buffer_retirement(log, self.COMPOSITOR, self.PIN)
        log = self.LOG.replace("[time] {Default Queue} wl_buffer#12.release()", "[time] wl_buffer#12.release()")
        with self.assertRaises(RuntimeError):
            supervisor.audit_buffer_retirement(log, self.COMPOSITOR, self.PIN)

    def test_source_or_renderer_mismatch(self):
        for log, pin in (
            (self.COMPOSITOR.replace("pixman", "gles2"), self.PIN),
            (self.COMPOSITOR + "Creating pixman renderer\n", self.PIN),
            (self.COMPOSITOR.replace("1.12", "1.11"), self.PIN),
            (self.COMPOSITOR, {}),
            (self.COMPOSITOR, dict(self.PIN, **{"libwlroots-0.20": {"version": "0.20.0"}})),
        ):
            with self.subTest(log=log, pin=pin), self.assertRaises(RuntimeError):
                supervisor.audit_buffer_retirement(self.LOG, log, pin)

    def test_wrong_or_colliding_buffer_identity(self):
        for changed in (
            self.LOG.replace(" queues=isolated", ""),
            self.LOG.replace("foreign=14,13,15,0", "foreign=14,13,15,16"),
            self.LOG.replace("240, 192, 960", "1280, 720, 5120"),
            self.LOG.replace("wl_surface#9.attach(wl_buffer#12", "wl_surface#8.attach(wl_buffer#12"),
            self.LOG.replace("wl_buffer#12.release", "wl_buffer#13.release"),
        ):
            with self.subTest(changed=changed), self.assertRaises(RuntimeError):
                supervisor.audit_buffer_retirement(changed, self.COMPOSITOR, self.PIN)

    def test_release_must_be_actual_pending_live_closure(self):
        event = "[time] {Default Queue} wl_buffer#12.release()\n"
        for changed in (
            self.LOG.replace(event, ""),
            self.LOG.replace(event, event * 2),
            self.LOG.replace(event, "[time] {Default Queue} discarded wl_buffer#12.release()\n"),
            self.LOG.replace(event, "[time] {Default Queue} -> wl_buffer#12.release()\n"),
            self.LOG.replace(event, "").replace("SWAY_BUFFER_FENCE_DONE", event + "SWAY_BUFFER_FENCE_DONE"),
            self.LOG.replace(event, "").replace("SWAY_BUFFER_TARGET_RETURNED", event + "SWAY_BUFFER_TARGET_RETURNED"),
        ):
            with self.subTest(changed=changed), self.assertRaises(RuntimeError):
                supervisor.audit_buffer_retirement(changed, self.COMPOSITOR, self.PIN)

    def test_no_vacuous_or_premature_lifetime(self):
        for changed in (
            self.LOG.replace("SWAY_BUFFER_NATIVE_RETURNED target_returned=0\n", ""),
            self.LOG.replace("SWAY_BUFFER_IN_TURN_HELD target_returned=0", "SWAY_BUFFER_IN_TURN_HELD target_returned=1"),
            self.LOG.replace("[time] {Default Queue} -> wl_surface#9.destroy()\n", ""),
            self.LOG.replace("SWAY_BUFFER_DISPATCH_BEGIN", "[time] {Default Queue} -> wl_buffer#12.destroy()\nSWAY_BUFFER_DISPATCH_BEGIN"),
            self.LOG.replace("SWAY_BUFFER_PRE_RELEASE_HELD", "SWAY_BUFFER_NATIVE_RETURNED target_returned=0\nSWAY_BUFFER_PRE_RELEASE_HELD"),
            self.LOG.replace("prepared=0", "prepared=1"),
        ):
            with self.subTest(changed=changed), self.assertRaises(RuntimeError):
                supervisor.audit_buffer_retirement(changed, self.COMPOSITOR, self.PIN)

    def test_foreign_freeze_and_single_attachment(self):
        for event in (
            "[time] {Default Queue} -> wl_shm_pool#13.create_buffer(new id wl_buffer#14, 0, 1280, 720, 5120, 1)\n",
            "[time] {Sway Control} -> wl_buffer#13.destroy()\n",
            "[time] {Default Queue} -> wl_surface#9.attach(wl_buffer#18, 0, 0)\n",
            "[time] {Default Queue} -> wl_surface#18.attach(wl_buffer#12, 0, 0)\n",
        ):
            changed = self.LOG.replace("SWAY_BUFFER_FENCE_DONE", event + "SWAY_BUFFER_FENCE_DONE")
            with self.subTest(event=event), self.assertRaises(RuntimeError):
                supervisor.audit_buffer_retirement(changed, self.COMPOSITOR, self.PIN)


class SourceLibraries(unittest.TestCase):
    def exercise(self, failure=None):
        temporary = Path.cwd() / "build/tmp"
        with tempfile.TemporaryDirectory(dir=temporary, prefix="source-pin-") as directory:
            root = Path(directory)
            files = {"sway": root / "sway", "libwlroots-0.20": root / "libwlroots-0.20.so",
                     "libwayland-server0": root / "libwayland-server.so.0.26.0",
                     "libwayland-client0": root / "libwayland-client.so.0.26.0",
                     "libpixman-1-0": root / "libpixman-1.so.0.46.4"}
            maps, manifests = [], {}
            for package, path in files.items():
                data = package.encode()
                path.write_bytes(data)
                st = path.stat()
                maps.append(f"1000-2000 r-xp 00000000 {os.major(st.st_dev):02x}:{os.minor(st.st_dev):02x} {st.st_ino} {path}")
                manifests[package + ":amd64.md5sums"] = hashlib.md5(
                    data, usedforsecurity=False).hexdigest() + "  " + str(path).lstrip("/")
            if failure == "content":
                files["libwlroots-0.20"].write_bytes(b"changed package object")
            if failure == "missing":
                maps = maps[1:]
            if failure == "oversized":
                with files["libwlroots-0.20"].open("ab") as stream:
                    stream.truncate(17 * 1024 * 1024)
            process = Mock(pid=12345)
            process.poll.return_value = None
            real_read = Path.read_text
            real_stat = Path.stat
            real_open = Path.open

            def opened(path, mode="r", *args, **kwargs):
                if mode == "rb" and path == files["libwlroots-0.20"] and failure in ("growth", "shrink"):
                    with real_open(path, "r+b") as changed:
                        changed.truncate(17 * 1024 * 1024 if failure == "growth" else 1)
                stream = real_open(path, mode, *args, **kwargs)
                if mode == "rb":
                    bounded = Mock(wraps=stream)
                    def bounded_read(size=-1):
                        self.assertEqual(size, 16 * 1024 * 1024 + 1)
                        return stream.read(size)
                    bounded.read.side_effect = bounded_read
                    wrapper = Mock()
                    wrapper.__enter__ = Mock(return_value=bounded)
                    wrapper.__exit__ = Mock(side_effect=lambda *unused: stream.close())
                    return wrapper
                return stream

            def stat(path, *args, **kwargs):
                return real_stat(files["sway"] if str(path) == "/proc/12345/exe" else path, *args, **kwargs)

            def read(path, *args, **kwargs):
                if str(path) == "/proc/12345/maps":
                    return "\n".join(maps)
                if path.parent == Path("/var/lib/dpkg/info"):
                    return manifests[path.name]
                return real_read(path, *args, **kwargs)

            budgets = []
            tick = 0

            def monotonic():
                nonlocal tick
                tick += 5 if failure == "deadline" else 0.01
                return tick

            def query(argv, **kwargs):
                self.assertNotEqual(failure, "deadline", "query after exhausted deadline")
                if len(budgets) % (len(files) * 2):
                    self.assertLessEqual(kwargs["timeout"], budgets[-1])
                budgets.append(kwargs["timeout"])
                self.assertGreater(kwargs["timeout"], 0)
                self.assertLessEqual(kwargs["timeout"], 5)
                if failure == "timeout":
                    raise supervisor.subprocess.TimeoutExpired(argv, kwargs["timeout"])
                package = argv[-1]
                if "binary:Package" in argv[2]:
                    return package + ":amd64"
                return "unreviewed" if failure == "version" else BufferRetirement.PIN[package]["version"]

            with patch.object(supervisor.os, "getpgid", return_value=12345), \
                 patch.object(supervisor.os, "readlink", return_value=str(files["sway"])), \
                 patch.object(Path, "stat", stat), \
                 patch.object(Path, "read_text", read), \
                 patch.object(Path, "open", opened), \
                 patch.object(supervisor.time, "monotonic", side_effect=monotonic), \
                 patch.object(supervisor.subprocess, "check_output", side_effect=query):
                result = supervisor.pin_source_objects(process)
                supervisor.verify_source_objects(result, process)
                if failure == "after":
                    files["libwlroots-0.20"].write_bytes(b"changed after pin")
                    supervisor.verify_source_objects(result, process)
                return result

    def test_exact_loaded_file_package_and_hash(self):
        result = self.exercise()
        self.assertEqual(set(result), set(BufferRetirement.PIN))
        self.assertTrue(all(len(record["sha256"]) == 64 for record in result.values()))

    def test_concurrent_growth_is_bounded_and_rejected(self):
        with self.assertRaisesRegex(RuntimeError, "source-pin object size bound"):
            self.exercise("growth")

    def test_concurrent_shrink_is_rejected(self):
        with self.assertRaisesRegex(RuntimeError, "size changed during pin"):
            self.exercise("shrink")

    def test_exhausted_shared_deadline_rejects_before_query(self):
        with self.assertRaisesRegex(RuntimeError, "source-pin package query deadline"):
            self.exercise("deadline")

    def test_missing_changed_or_unreviewed_sources_fail_closed(self):
        for failure in ("content", "missing", "version", "after", "timeout", "oversized"):
            with self.subTest(failure=failure), self.assertRaises(RuntimeError):
                self.exercise(failure)



class MetadataBudget(unittest.TestCase):
    def test_query_remaining_budget_and_exhaustion(self):
        with patch.object(supervisor.time, "monotonic", return_value=100), \
             patch.object(supervisor.subprocess, "check_output", return_value="value\n") as query:
            self.assertEqual(supervisor.metadata_query(["tool"], 102), "value")
            self.assertEqual(query.call_args.kwargs["timeout"], 2)
        with patch.object(supervisor.time, "monotonic", side_effect=[100, 102]), \
             patch.object(supervisor.subprocess, "check_output") as query:
            with self.assertRaisesRegex(RuntimeError, "metadata query deadline"):
                supervisor.metadata_query(["tool"], 102)
            query.assert_not_called()
        with patch.object(supervisor.time, "monotonic", return_value=100), \
             patch.object(supervisor.subprocess, "check_output",
                          side_effect=supervisor.subprocess.TimeoutExpired(["tool"], 2)):
            with self.assertRaisesRegex(RuntimeError, "metadata query deadline"):
                supervisor.metadata_query(["tool"], 102)

    def test_hash_constant_read_bound_and_changes(self):
        with tempfile.TemporaryDirectory(dir=Path.cwd() / "build/tmp") as directory:
            path = Path(directory) / "input"
            path.write_bytes(b"abc")
            deadline = supervisor.time.monotonic() + 10
            self.assertEqual(supervisor.metadata_hash(path, deadline), hashlib.sha256(b"abc").hexdigest())
            real_open = Path.open
            for replacement in (b"changed beyond original length", b"x"):
                path.write_bytes(b"abc")
                def changed(p, mode="r", *args, **kwargs):
                    stream = real_open(p, mode, *args, **kwargs)
                    if p == path and mode == "rb":
                        bounded = Mock(wraps=stream)
                        def changed_read(size):
                            self.assertLessEqual(size, 1024 * 1024)
                            with real_open(path, "wb") as writer:
                                writer.write(replacement)
                            return stream.read(size)
                        bounded.read.side_effect = changed_read
                        wrapper = Mock()
                        wrapper.__enter__ = Mock(return_value=bounded)
                        wrapper.__exit__ = Mock(side_effect=lambda *unused: stream.close())
                        return wrapper
                    return stream
                with self.subTest(replacement=replacement), patch.object(Path, "open", changed), \
                     self.assertRaisesRegex(RuntimeError, "metadata file (grew|changed)"):
                    supervisor.metadata_hash(path, deadline)
            with real_open(path, "wb") as stream:
                stream.truncate(256 * 1024 * 1024 + 1)
            with self.assertRaisesRegex(RuntimeError, "size/type bound"):
                supervisor.metadata_hash(path, deadline)
            with self.assertRaisesRegex(RuntimeError, "deadline exhausted"):
                supervisor.metadata_hash(path, 0)


class ScrollSelection(unittest.TestCase):
    LOG = ("SWAY_SCROLL_SELECTED expected= 128 observed= 128 count=1 hidden=1\n"
           "SWAY_ACTIONS count= 1 destroyed= 258 stale_rejected= 0\n")

    def test_actual_identity_and_all_payload_destruction(self):
        self.assertEqual(supervisor.audit_scroll_selection(self.LOG, 128)["observed_id"], 128)

    def test_wrong_duplicate_stale_or_missing_selection_fails(self):
        for log in ("", self.LOG * 2, self.LOG.replace("observed= 128", "observed= 127"),
                    self.LOG.replace("count=1", "count=2"), self.LOG.replace("hidden=1", "hidden=0"),
                    self.LOG.replace("destroyed= 258", "destroyed= 257"),
                    self.LOG.replace("stale_rejected= 0", "stale_rejected= 1")):
            with self.subTest(log=log), self.assertRaises(RuntimeError):
                supervisor.audit_scroll_selection(log, 128)
        for identity in (0, 1, 257):
            with self.subTest(identity=identity), self.assertRaises(RuntimeError):
                supervisor.audit_scroll_selection(self.LOG, identity)


class WheelAudit(unittest.TestCase):
    @staticmethod
    def log():
        lines = []
        for stage in range(3):
            sign = 0 if stage == 0 else -1 if stage == 1 else 1
            lines.append(f"SWAY_WHEEL_SENT stage={stage} sign={sign} surface=20")
            if stage == 0:
                lines.append("wl_pointer#8.enter(1, wl_surface#20, 40, 90)")
            else:
                lines += ["wl_pointer#8.axis_source(0)",
                          f"wl_pointer#8.axis_discrete(0, {-sign})",
                          f"wl_pointer#8.axis({2600+stage}, 0, {-sign*10:.8f})",
                          "wl_pointer#8.frame()"]
            lines.append(f"SWAY_WHEEL_DELIVERED stage={stage} surface=20")
            lines.append(f"SWAY_WHEEL_ACCEPT stage={stage} shift={sign*40} motif=28,99,230,122 stationary=1")
        lines.append("SWAY_ACTIONS count= 0 destroyed= 258 stale_rejected= 0")
        return "\n".join(lines)

    def test_exact_native_wheel_receipts(self):
        self.assertEqual(supervisor.audit_scroll_wheel(self.log())["shifts"], [0, -40, 40])

    def test_missing_duplicate_stale_or_wrong_axis_fails(self):
        source = self.log()
        bad = [source.replace("wl_pointer#8.axis_discrete(0, 1)", ""),
               source.replace("wl_pointer#8.axis_discrete(0, 1)", "wl_pointer#8.axis_discrete(0, -1)"),
               source.replace("wl_pointer#8.frame()", "wl_pointer#8.frame()\nwl_pointer#8.frame()"),
               source.replace("wl_pointer#8.axis(2601", "wl_pointer#9.axis(2601"),
               source.replace("wl_pointer#8.axis(2601, 0, 10.00000000)", "wl_pointer#8.axis(2601, 0, 20.00000000)"),
               source.replace("SWAY_WHEEL_DELIVERED stage=1", "discarded closure\nSWAY_WHEEL_DELIVERED stage=1"),
               source.replace("shift=40 ", "shift=20 "),
               source.replace("SWAY_WHEEL_ACCEPT stage=1", "wl_pointer#8.motion(2, 3, 4)\nSWAY_WHEEL_ACCEPT stage=1"),
               source.replace("destroyed= 258", "destroyed= 257"),
               source.replace("SWAY_WHEEL_DELIVERED stage=1", "wl_pointer#8.motion(2, 3, 4)\nSWAY_WHEEL_DELIVERED stage=1")]
        for log in bad:
            with self.subTest(log=log), self.assertRaises(RuntimeError):
                supervisor.audit_scroll_wheel(log)


class NegativeAudit(unittest.TestCase):
    @staticmethod
    def log():
        text = WheelAudit.log().replace("stationary=1", "wheel_segment_stationary=1")
        text = " -> zwlr_virtual_pointer_v1#7.motion_absolute(2800, 70, 75, 320, 240)\n" + text
        text = text.replace("40, 90)", "50, 55)")
        for stage, kind, box, point in (
                (1, "disabled", "40,70,100,80", "70,75"),
                (2, "separator", "28,60,230,60", "100,60")):
            x, y = point.split(",")
            sent = f"SWAY_WHEEL_SENT stage={stage}"
            text = text.replace(sent,
                f"SWAY_NEGATIVE_TARGET stage={stage} kind={kind} bounds={box} point={point} surface=20\n"
                f" -> zwlr_virtual_pointer_v1#7.motion_absolute({2800+stage*10}, {x}, {y}, 320, 240)\n"+sent)
            marker = f"SWAY_WHEEL_SENT stage={stage} sign={-1 if stage==1 else 1} surface=20"
            buttons = (f"\nwl_pointer#8.button(1, {2801+stage*10}, 272, 1)\nwl_pointer#8.frame()\n"
                       f"wl_pointer#8.button(2, {2802+stage*10}, 272, 0)\nwl_pointer#8.frame()")
            motion = f"\nwl_pointer#8.motion({2800+stage*10}, {int(x)-20}, {int(y)-20})"
            text = text.replace(marker, marker+motion+buttons)
            text = text.replace(f"axis({2600+stage},", f"axis({2803+stage*10},")
            accept = f"SWAY_WHEEL_ACCEPT stage={stage} shift={-40 if stage==1 else 40} motif=28,99,230,122 wheel_segment_stationary=1"
            text = text.replace(accept,accept+f"\nSWAY_NEGATIVE_CONFIRMED stage= {stage} actions=0 pending=1 visible=1 current=1")
        return text

    def test_buttons_then_nonactivating_wheel_witness(self):
        result = supervisor.audit_scroll_wheel(self.log(), negative=True)
        self.assertIn("disabled and separator", result["scope"])

    def test_missing_duplicate_wrong_target_or_early_result_fails(self):
        source = self.log()
        bad = [
            source.replace("wl_pointer#8.button(2, 2812, 272, 0)", ""),
            source.replace("wl_pointer#8.button(1, 2811, 272, 1)", "wl_pointer#9.button(1, 2811, 272, 1)"),
            source.replace("kind=disabled", "kind=separator"),
            source.replace("SWAY_WHEEL_SENT stage=1", "wl_pointer#8.axis(2809, 0, 10)\nSWAY_WHEEL_SENT stage=1"),
            source.replace("motion(2810, 50, 55)", "motion(2810, 51, 55)"),
            source.replace("SWAY_WHEEL_ACCEPT stage=1", "wl_pointer#8.motion(2814, 51, 55)\nSWAY_WHEEL_ACCEPT stage=1"),
            source.replace("point=70,75", "point=170,75"),
            source.replace("motion_absolute(2810, 70, 75", "motion_absolute(2810, 71, 75"),
            source.replace("actions=0 pending=1", "actions=1 pending=1"),
            source.replace("SWAY_WHEEL_DELIVERED stage=1", "wl_pointer#8.leave(4, wl_surface#20)\nSWAY_WHEEL_DELIVERED stage=1"),
            source.replace("SWAY_NEGATIVE_CONFIRMED stage= 1 actions=0 pending=1 visible=1 current=1", ""),
        ]
        # A delivered button pair after the wheel is not a causal negative proof.
        moved = source.replace("wl_pointer#8.button(2, 2812, 272, 0)\n", "")
        bad.append(moved.replace("SWAY_WHEEL_DELIVERED stage=1",
                                 "wl_pointer#8.button(2, 2812, 272, 0)\nSWAY_WHEEL_DELIVERED stage=1"))
        for log in bad:
            with self.subTest(log=log), self.assertRaises(RuntimeError):
                supervisor.audit_scroll_wheel(log, negative=True)
        with self.assertRaises(RuntimeError):
            supervisor.audit_scroll_wheel(source)  # ordinary B1 forbids these buttons

class NegativePixels(unittest.TestCase):
    def test_actual_colored_pixels_not_white_bounding_gap(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            targets = []
            for stage,color in ((1,b"\x00\xff\xff"),(2,b"\x00\xff\x00")):
                data = bytearray(b"\xff"*(320*240*3))
                points = [(x,y) for y in (range(40,45) if stage==1 else [72])
                          for x in range(28,60) if stage==2 or (x+y)%2==0]
                for x,y in points: data[(y*320+x)*3:(y*320+x)*3+3] = color
                target = {"stage":stage,"bounds":[28,min(y for x,y in points),59,max(y for x,y in points)],"point":list(points[0])}
                targets.append(target)
                (root/f"capture-{9+stage}.ppm").write_bytes(b"P6\n320 240\n255\n"+data)
            self.assertEqual(supervisor.audit_negative_pixels(root,targets)["captured_targets"],2)
            for field,value in (("point",[29,40]),("bounds",[28,40,60,44])):
                bad = [dict(t) for t in targets];bad[0][field]=value
                with self.assertRaises(RuntimeError): supervisor.audit_negative_pixels(root,bad)
            path=root/"capture-11.ppm"
            path.write_bytes(path.read_bytes()[:-1])
            with self.assertRaises(RuntimeError): supervisor.audit_negative_pixels(root,targets)


class ClippingAudit(unittest.TestCase):
    @staticmethod
    def log():
        text=WheelAudit.log().replace("shift=-40", "shift=-120").replace("shift=40", "shift=120")
        text=" -> zwlr_virtual_pointer_v1#7.motion_absolute(3000, 60, 130, 320, 240)\n"+text
        for old,new in (("axis_discrete(0, 1)","axis_discrete(0, 3)"),("axis_discrete(0, -1)","axis_discrete(0, -3)"),
                        ("axis(2601, 0, 10.00000000)","axis(3001, 0, 30.00000000)"),
                        ("axis(2602, 0, -10.00000000)","axis(3002, 0, -30.00000000)")):
            text=text.replace(old,new)
        return text

    def test_exact_three_notch_delivery(self):
        result=supervisor.audit_scroll_wheel(self.log(),clipping=True)
        self.assertEqual(result["shifts"],[0,-120,120]);self.assertEqual(result["negative_origin"],(20,40))
        for old,new in (("shift=-120","shift=-119"),("axis_discrete(0, 3)","axis_discrete(0, 1)"),
                        ("30.00000000","10.00000000"),("axis(3001","axis(3009")):
            with self.assertRaises(RuntimeError):supervisor.audit_scroll_wheel(self.log().replace(old,new),clipping=True)

    def test_nonvacuous_split_and_exact_padding(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);app=bytearray(bytes((32,48,64))*(320*240));base=bytearray(app)
            def put(data,x,y,c):data[(y*320+x)*3:(y*320+x)*3+3]=c
            for y in range(40,232):
                for x in range(20,260):put(base,x,y,b"\xff\xff\xff")
            for a,b,mod in ((160,169,3),(192,201,5)):
                for y in range(a,b+1):
                    for x in range(35,75):
                        if (x+y)%mod:put(base,x,y,b"\x00\x00\x00")
            now=bytearray(base)
            for y in range(44,108):
                for x in range(30,134):put(now,x,y,base[((y+120)*320+x)*3:((y+120)*320+x)*3+3])
            def save(number,data):(root/f"capture-{number}.ppm").write_bytes(b"P6\n320 240\n255\n"+data)
            for number,data in ((0,app),(2,app),(10,base),(11,now),(12,base)):save(number,data)
            log=("SWAY_CLIP_REFERENCE popup=20,40,259,231 edge=44 split=30,160,133,169 witness=30,192,133,201\n"
                 "wl_shm_pool#11.create_buffer(new id wl_buffer#12, 0, 240, 192, 960, 0)\n"
                 "wl_surface#20.attach(wl_buffer#12, 0, 0)\n")
            log+="".join(f"SWAY_CLIP_SCALE stage= {n} display=1/1 flat=1 back=0\n" for n in range(3))
            native={"surface":20,"negative_origin":(20,40)}
            result=supervisor.audit_clipping_pixels(root,log,native)
            self.assertGreaterEqual(result["outside_dark"],4);self.assertGreaterEqual(result["inside_dark"],4)
            for bad in (log.replace("edge=44","edge=45"),log.replace("display=1/1","display=2/1"),
                        log+"wl_surface#20.set_buffer_scale(2)",log.replace("240, 192, 960","120, 96, 480"),
                        log.replace("wl_buffer#12, 0, 240", "wl_buffer#12, 4, 240"),
                        log+"wl_shm_pool#11.create_buffer(new id wl_buffer#12, 0, 1, 1, 4, 0)\n"):
                with self.assertRaises(RuntimeError):supervisor.audit_clipping_pixels(root,bad,native)
            for x,y in ((40,42),(40,46),(40,75)):
                bad=bytearray(now);put(bad,x,y,b"\x77\x77\x77");save(11,bad)
                with self.assertRaises(RuntimeError):supervisor.audit_clipping_pixels(root,log,native)
            bad=bytearray(now)
            for y in range(192,202):
                for x in range(30,134):put(bad,x,y-80,base[(y*320+x)*3:(y*320+x)*3+3])
            save(11,bad)
            with self.assertRaises(RuntimeError):supervisor.audit_clipping_pixels(root,log,native)
            save(11,now);save(12,now)
            with self.assertRaises(RuntimeError):supervisor.audit_clipping_pixels(root,log,native)
            # Same immutable glyph/row identity, negative padding then positive fragment.
            for x in range(28,136):put(base,x,154,b"\xff\x00\xff");put(base,x,178,b"\xff\x00\xff")
            for y in range(154,179):put(base,28,y,b"\xff\x00\xff");put(base,135,y,b"\xff\x00\xff")
            middle=bytearray(base)
            for y in range(44,152):
                for x in range(30,134):put(middle,x,y,base[((y+80)*320+x)*3:((y+80)*320+x)*3+3])
            for number,data in ((10,base),(11,now),(12,middle),(13,now)):save(number,data)
            hitlog=log+"SWAY_CLIP_SCALE stage= 3 display=1/1 flat=1 back=0\n"
            hitnative={**native,'cue':[28,154,135,178],'targets':{
                'outside':{'source':[35,161],'point':[35,41],'edge':44},
                'inside':{'source':[35,164],'point':[35,44],'edge':44}}}
            supervisor.audit_clipping_pixels(root,hitlog,hitnative,hit=True)
            for side in ['outside','inside']:
                bad=json.loads(json.dumps(hitnative));bad['targets'][side]['point'][1]+=1
                with self.assertRaises(RuntimeError):supervisor.audit_clipping_pixels(root,hitlog,bad,hit=True)
            bad={**hitnative,'cue':[28,165,135,178]}
            with self.assertRaises(RuntimeError):supervisor.audit_clipping_pixels(root,hitlog,bad,hit=True)
            save(13,middle)
            with self.assertRaises(RuntimeError):supervisor.audit_clipping_pixels(root,hitlog,hitnative,hit=True)


class ClippedHitAudit(unittest.TestCase):
    @staticmethod
    def log():
        lines=['SWAY_CLIPPED_IDENTITY expected=3 first=1 next=2',
               ' -> zwlr_virtual_pointer_v1#7.motion_absolute(3200, 60, 130, 320, 240)']
        for n,shift in enumerate([0,-120,40,-40]):
            if n==2:
                lines+=['SWAY_CLIPPED_TARGET side=outside source=35,161 point=35,41 edge=44 surface=20',
                        ' -> zwlr_virtual_pointer_v1#7.motion_absolute(3220, 35, 41, 320, 240)',
                        'SWAY_CLIPPED_SENTINEL point=81,76 surface=20',
                        ' -> zwlr_virtual_pointer_v1#7.motion_absolute(3223, 81, 76, 320, 240)']
            lines.append(f'SWAY_WHEEL_SENT stage={n} sign={0 if not n else 1 if n==2 else -1} surface=20')
            if not n:
                lines+=['wl_pointer#8.enter(1, wl_surface#20, 40, 90)',
                        'SWAY_CLIPPED_CUE bounds=28,154,135,178 expected=3 closed=1 enclosed_ink=1']
            else:
                if n==2:
                    lines+=['wl_pointer#8.motion(3220, 15, 1)','wl_pointer#8.frame()',
                            'wl_pointer#8.button(2, 3221, 272, 1)','wl_pointer#8.frame()',
                            'wl_pointer#8.button(3, 3222, 272, 0)','wl_pointer#8.frame()',
                            'wl_pointer#8.motion(3223, 61, 36)','wl_pointer#8.frame()']
                d=3 if n==1 else -1 if n==2 else 1;t=3224 if n==2 else 3200+n*10
                lines+=['wl_pointer#8.axis_source(0)',f'wl_pointer#8.axis_discrete(0, {d})',
                        f'wl_pointer#8.axis({t}, 0, {d*10})','wl_pointer#8.frame()']
            lines += [f'SWAY_WHEEL_DELIVERED stage={n} surface=20',
                      f'SWAY_WHEEL_ACCEPT stage={n} shift={shift} motif=30,72,133,81 wheel_segment_stationary=1',
                      f'SWAY_CLIPPED_CONFIRMED stage= {n} attempts=0 effects=0 pending=1 visible=1 current=1']
        lines+=['SWAY_CLIPPED_TARGET side=inside source=35,164 point=35,44 edge=44 surface=20',
                ' -> zwlr_virtual_pointer_v1#7.motion_absolute(2500, 35, 44, 320, 240)',
                'wl_pointer#8.motion(2500, 15, 4)','wl_pointer#8.frame()',
                'wl_pointer#8.button(4, 2501, 272, 1)','wl_pointer#8.frame()',
                'wl_pointer#8.button(5, 2502, 272, 0)','wl_pointer#8.frame()',
                'SWAY_SCROLL_SELECTED expected= 3 observed= 3 count=1 hidden=1',
                'SWAY_ACTIONS count= 1 destroyed= 258 stale_rejected= 0',
                'SWAY_CLIPPED_FINAL attempts=1 effects=1 observed=3']
        return '\n'.join(lines)

    def test_causal_native_negative_then_positive(self):
        with patch.object(supervisor,'audit_clipping_pixels',return_value={'test_pixels_separate':True}):
            result=supervisor.audit_clipped_hit(Path('.'),self.log())
            self.assertEqual(result['shifts'],[0,-120,40,-40])
            self.assertEqual(result['negative_origin'],(20,40))

    def test_wrong_order_target_attempts_and_extra_events_reject(self):
        changes=[('expected=3 first=1 next=2','expected=4 first=1 next=3'),
                 ('stage=1 sign=-1 surface=20','stage=1 sign=-1 surface=21'),
                 ('wl_pointer#8.button(4, 2501','wl_pointer#8.motion(2500, 20, 20)\nwl_pointer#8.button(4, 2501'),
                 ('motion_absolute(2500, 35, 44','motion_absolute(2500, 36, 44'),
                 ('motion(3220, 15, 1)','motion(3220, 15, 5)'),
                 ('3221, 272, 1','3221, 272, 0'),('axis(3224, 0, -10)','axis(3224, 0, -20)'),
                 ('stage= 2 attempts=0','stage= 2 attempts=1'),
                 ('SWAY_CLIPPED_FINAL attempts=1','SWAY_CLIPPED_FINAL attempts=2'),
                 ('motion(2500, 15, 4)','motion(2500, 16, 4)'),
                 ('observed= 3 count=1','observed= 4 count=1'),
                 ('wl_pointer#8.axis(3230','wl_pointer#9.axis(3230'),
                 ('SWAY_WHEEL_ACCEPT stage=2','wl_pointer#8.button(4, 3229, 272, 1)\nSWAY_WHEEL_ACCEPT stage=2')]
        with patch.object(supervisor,'audit_clipping_pixels',return_value={}):
            for old,new in changes:
                with self.subTest(old=old),self.assertRaises(RuntimeError):
                    supervisor.audit_clipped_hit(Path('.'),self.log().replace(old,new))

class PressCancelAudit(unittest.TestCase):
    @staticmethod
    def log():
        lines=[]
        for n in range(4):
            if n==0:lines += ["zwlr_virtual_pointer_v1#7.motion_absolute(3100, 300, 220, 320, 240)"]
            if n==1:lines += ["SWAY_PRESS_TARGET cue=30,50,140,75 point=85,62 surface=20",
                             "zwlr_virtual_pointer_v1#7.motion_absolute(3101, 85, 62, 320, 240)"]
            if n==2:lines += ["zwlr_virtual_pointer_v1#7.button(3102, 272, 1)"]
            if n==3:lines += ["SWAY_PRESS_DISMISS visible=0 attempts=0 effects=0",
                             "wl_surface#20.attach(nil, 0, 0)",
                             "wl_surface#20.destroy()",
                             "SWAY_PRESS_RETIRED role=1 target=1 attempts=0",
                             "SWAY_PRESS_RESTORED before_release=1 popup_live=0",
                             "zwlr_virtual_pointer_v1#7.button(3103, 272, 0)"]
            lines += [f"SWAY_PRESS_SENT stage={n} surface=20"]
            if n==0:lines += ["SWAY_APP_POINTER_ENTER count=1"]
            if n==1:lines += ["wl_pointer#8.enter(1, wl_surface#20, 65, 22)"]
            if n==2:lines += ["wl_pointer#8.button(2, 3102, 272, 1)"]
            lines += [f"SWAY_PRESS_CONTROL_DONE stage={n}",f"SWAY_PRESS_APP_DONE stage={n} enters=1 buttons=0",
                      f"SWAY_PRESS_DELIVERED stage={n} surface=20"]
            if n==0:lines += ["SWAY_PRESS_APP_BASELINE enters=1 buttons=0"]
            if n==1:lines += ["SWAY_PRESS_CAPTURE stage=1 yellow=0 ink=160"]
            if n==2:lines += ["SWAY_PRESS_CAPTURE stage=2 yellow=1940 ink=160"]
            if n==3:lines += ["SWAY_PRESS_RELEASE_COMPLETE app_buttons=0"]
        lines += ["SWAY_ACTIONS count= 0 destroyed= 258 stale_rejected= 0",
                  "SWAY_PRESS_FINAL app_buttons= 0 attempts= 0 effects= 0"]
        return "\n".join(lines)

    @staticmethod
    def images(root):
        app=bytearray(bytes((32,48,64))*(320*240));base=bytearray(app)
        def put(data,x,y,c):data[(y*320+x)*3:(y*320+x)*3+3]=c
        for y in range(40,232):
            for x in range(20,260):put(base,x,y,b"\xff\xff\xff")
        for y in range(50,76):
            for x in range(30,141):
                if x in (30,31,139,140) or y in (50,51,74,75):put(base,x,y,b"\xff\x00\xff")
        down=bytearray(base)
        # Real pointer modality hides the pre-press focus cue.
        for y in range(50,76):
            for x in range(30,141):put(down,x,y,b"\xff\xff\xff")
        for y in range(53,73):
            for x in range(33,138):put(down,x,y,b"\xff\xff\x00")
        for y in range(58,66):
            for x in range(40,70):
                if (x+y)%3:
                    put(base,x,y,b"\x00\x00\x00");put(down,x,y,b"\x00\x00\x00")
        for n,data in ((0,app),(2,app),(10,base),(11,down),(12,app)):
            (root/f"capture-{n}.ppm").write_bytes(b"P6\n320 240\n255\n"+data)

    def test_processed_press_then_postretirement_release(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);self.images(root)
            result=supervisor.audit_press_cancel(root,self.log())
            self.assertEqual(result["app_buttons"],0);self.assertGreaterEqual(result["yellow"],100)


    def test_retained_roi_rejects_moved_or_unrelated_pressed_pixels(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)
            for kind in ("outside", "popup", "row", "ink"):
                self.images(root)
                path=root/"capture-11.ppm";data=bytearray(path.read_bytes())
                def put(x,y,c):data[15+(y*320+x)*3:15+(y*320+x)*3+3]=c
                if kind=="outside":
                    for y in range(53,73):
                        for x in range(33,138):put(x,y,b"\xff\xff\xff")
                    for y in range(100,120):
                        for x in range(33,138):put(x,y,b"\xff\xff\x00")
                elif kind=="popup":put(260,100,b"\xff\xff\xff")
                elif kind=="row":
                    for x in range(40,70):put(x,58,b"\xff\xff\x00")
                else:
                    for y in range(53,73):
                        for x in range(33,138):put(x,y,b"\xff\xff\x00")
                path.write_bytes(data)
                with self.subTest(kind=kind),self.assertRaises(RuntimeError):
                    supervisor.audit_press_cancel(root,self.log())

    def test_orphan_early_release_missing_press_or_guard_attempt_fails(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);self.images(root);source=self.log()
            bad=[source+"\nSWAY_APP_POINTER_BUTTON time=3103 button=272 state=0 count=1",
                 source.replace("attempts= 0 effects= 0","attempts= 1 effects= 0"),
                 source.replace("enters=1 buttons=0","enters=0 buttons=0"),
                 source.replace("SWAY_PRESS_CONTROL_DONE stage=3",""),
                 source.replace("SWAY_APP_POINTER_ENTER count=1", ""),
                 source.replace("wl_surface#20.destroy()", ""),
                 source.replace("SWAY_PRESS_DISMISS", "wl_pointer#8.button(3, 3103, 272, 0)\nSWAY_PRESS_DISMISS"),
                 source.replace("SWAY_PRESS_CAPTURE stage=2", "wl_pointer#8.motion(3102, 65, 22)\nSWAY_PRESS_CAPTURE stage=2"),
                 source.replace("wl_pointer#8.button(2, 3102, 272, 1)",""),
                 source.replace("65, 22)","66, 22)"),
                 source.replace("point=85,62","point=185,62"),
                 source.replace("yellow=1940","yellow=0"),
                 source.replace("SWAY_PRESS_RESTORED before_release=1 popup_live=0",""),
                 source.replace("destroyed= 258","destroyed= 257")]
            release="zwlr_virtual_pointer_v1#7.button(3103, 272, 0)"
            bad.append(source.replace(release,"").replace("SWAY_PRESS_DISMISS",release+"\nSWAY_PRESS_DISMISS"))
            for log in bad:
                with self.subTest(log=log),self.assertRaises(RuntimeError):supervisor.audit_press_cancel(root,log)
            (root/"capture-11.ppm").write_bytes((root/"capture-10.ppm").read_bytes())
            with self.assertRaises(RuntimeError):supervisor.audit_press_cancel(root,source)
            self.images(root);(root/"capture-12.ppm").write_bytes((root/"capture-11.ppm").read_bytes())
            with self.assertRaises(RuntimeError):supervisor.audit_press_cancel(root,source)


class PressedLateAudit(unittest.TestCase):
    @staticmethod
    def log():
        source=PressCancelAudit.log()
        prefix=source[:source.index("SWAY_PRESS_DISMISS")]
        return prefix+"\n".join([
            "SWAY_PRESSED_DRAIN name=initial count= 2 ready=0 work= 8",
            "SWAY_PRESSED_WORK count= 9",
            "SWAY_PRESSED_DRAIN name=quiesce count= 1 ready=0 work= 9",
            "SWAY_PRESSED_QUIET work= 9 handle= 4294967297 session=0 command=0",
            "SWAY_PRESSED_HOLD surface=20 epoch=1 request=1",
            "zwlr_virtual_pointer_v1#7.button(3104, 272, 0)",
            "SWAY_PRESSED_BARRIER pending=1 work= 9",
            "SWAY_PRESS_DISMISS visible=0 attempts=0 effects=0",
            "SWAY_PRESSED_DRAIN name=hidden count= 1 ready=0 work= 9",
            "SWAY_PRESSED_PREQUEUE ready=0 hidden=1 native=1 work= 9",
            "SWAY_PRESSED_DISPATCH_BEGIN surface=20",
            "wl_pointer#8.button(3, 3104, 272, 0)",
            "wl_pointer#8.frame()",
            "SWAY_PRESSED_DISPATCH_END surface=20",
            "SWAY_PRESSED_ENQUEUED ready=1 hidden=1 native=1 work= 9",
            "SWAY_PRESSED_DRAIN name=release count= 1 ready=0 work= 9",
            "SWAY_PRESSED_CONSUMED count= 1 ready=0 hidden=1 native=1 attempts=0 effects=0 work= 9",
            "wl_surface#20.attach(nil, 0, 0)",
            "wl_surface#20.destroy()",
            "SWAY_ACTIONS count= 0 destroyed= 258 stale_rejected= 0",
            "SWAY_PRESS_FINAL app_buttons= 0 attempts= 0 effects= 0"])

    def test_original_release_completes_while_hidden_native_target_retained(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);PressCancelAudit.images(root)
            result=supervisor.audit_press_cancel(root,self.log(),late=True)
            self.assertIn("source-qualified",result["scope"])
            # Allowed non-FIFO callbacks cannot substitute for the release.
            log=self.log().replace("wl_pointer#8.frame()", "wl_buffer#31.release()\nwl_pointer#8.frame()")
            supervisor.audit_press_cancel(root,log,late=True)

    def test_readiness_without_exact_admission_or_completion_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);PressCancelAudit.images(root);source=self.log()
            bad=[
                source.replace("SWAY_PRESSED_WORK count= 9",""),
                source.replace("name=initial count= 2","name=initial count= 513"),
                source.replace("session=0 command=0","session=1 command=0"),
                source.replace("SWAY_PRESSED_PREQUEUE ready=0","SWAY_PRESSED_PREQUEUE ready=1"),
                source.replace("wl_pointer#8.button(3, 3104, 272, 0)",""),
                source.replace("wl_pointer#8.frame()",""),
                source.replace("wl_pointer#8.frame()","wl_pointer#8.axis(3104, 0, 10)\nwl_pointer#8.frame()"),
                source.replace("wl_pointer#8.frame()","wl_surface#20.preferred_buffer_scale(2)\nwl_pointer#8.frame()"),
                source.replace("wl_pointer#8.frame()","wl_display#1.error(20, 1, bad)\nwl_pointer#8.frame()"),
                source.replace("SWAY_PRESSED_ENQUEUED ready=1","SWAY_PRESSED_ENQUEUED ready=0"),
                source.replace("name=release count= 1","name=release count= 0"),
                source.replace("SWAY_PRESSED_CONSUMED count= 1 ready=0","SWAY_PRESSED_CONSUMED count= 0 ready=1"),
                source.replace("effects=0 work= 9","effects=0 work= 10"),
                source.replace("attempts=0 effects=0 work= 9","attempts=1 effects=0 work= 9"),
                source+"\nGuiyom: callback failure",
                source.replace("wl_pointer#8.frame()", "-> wl_surface#20.commit()\nwl_pointer#8.frame()"),
            ]
            # A forged outgoing release is never counted as an incoming callback.
            bad.append(source.replace("wl_pointer#8.button(3, 3104, 272, 0)","-> wl_pointer#8.button(3, 3104, 272, 0)"))
            consumed="SWAY_PRESSED_CONSUMED count= 1 ready=0 hidden=1 native=1 attempts=0 effects=0 work= 9"
            bad.append(source.replace("wl_surface#20.attach(nil, 0, 0)","").replace(consumed,"wl_surface#20.attach(nil, 0, 0)\n"+consumed))
            for log in bad:
                with self.subTest(log=log),self.assertRaises(RuntimeError):
                    supervisor.audit_press_cancel(root,log,late=True)


if __name__ == "__main__":
    unittest.main()
