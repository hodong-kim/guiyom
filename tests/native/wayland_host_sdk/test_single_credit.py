"""Acceptance-marker negative controls for the bounded native runner."""
import unittest
from single_credit import markers, verify

class EvidenceTests(unittest.TestCase):
    def test_all_paths(self):
        for mode in ("single-credit", "single-credit-cancel"):
            for slot in range(3):
                for selected in (False, True):
                    verify("\n".join(markers(mode, slot, selected)),
                           mode, slot, selected)

    def test_missing_duplicate_and_reordered(self):
        expected = markers("single-credit", 0, False)
        for lines in (expected[:-1], expected + [expected[-1]],
                      list(reversed(expected)), ["PASS unexpected"] + expected):
            with self.assertRaises(ValueError):
                verify("\n".join(lines), "single-credit", 0, False)

    def test_failure_before_success(self):
        with self.assertRaises(ValueError):
            verify("FAIL native ownership\n" +
                   "\n".join(markers("single-credit", 0, False)),
                   "single-credit", 0, False)

    def test_diagnostic_is_not_acceptance(self):
        verify("controlled-peer diagnostic\n" +
               "\n".join(markers("single-credit-cancel", 2, True)),
               "single-credit-cancel", 2, True)


class SupervisorTests(unittest.TestCase):
    def run_fixture(self, cancel=False, bad_exit=False):
        import json
        import os
        from pathlib import Path
        import signal
        import subprocess
        import sys
        import tempfile
        import time
        from soak import settle_group
        root = Path(__file__).resolve().parents[3]
        with tempfile.TemporaryDirectory(prefix="credit-runner-test-", dir=root / "build/tmp") as directory:
            base = Path(directory)
            fake = base / "fake"
            fake.write_text("#!" + sys.executable + "\n" +
                "import os\nfrom pathlib import Path\n"
                "runtime=Path(os.environ['XDG_RUNTIME_DIR'])\n"
                "assert runtime.parent==Path(os.environ['TMPDIR'])\n"
                "assert runtime.stat().st_mode & 0o777 == 0o700\n"
                "assert 'DISPLAY' not in os.environ and 'WAYLAND_DISPLAY' not in os.environ\n" + (
                "import os,time\nfrom pathlib import Path\n"
                "Path(os.environ['TMPDIR'],'child.pid').write_text(str(os.getpid()))\n"
                "time.sleep(60)\n" if cancel else
                "import sys\nmode,slot,selected=sys.argv[1:]\n"
                "queue='selected' if selected=='True' else 'default'\n"
                "outcome='cancelled' if mode.endswith('-cancel') else 'recovered'\n"
                "print(f'CREDIT slot {slot} {queue} {outcome}')\n"
                "print(f'PASS borrowed-busy {queue}')\n"
                "print(f'PASS borrowed-{mode} {slot} {queue}')\n"
                f"sys.exit({1 if bad_exit else 0})\n"))
            fake.chmod(0o700)
            output = base / "result"
            process = subprocess.Popen(
                [sys.executable, str(Path(__file__).with_name("single_credit.py")),
                 str(fake), "--output", str(output)],
                stdout=subprocess.PIPE, stderr=subprocess.PIPE, start_new_session=True)
            child_pid = None
            try:
                if cancel:
                    deadline = time.monotonic() + 10
                    while not (output / "child.pid").exists():
                        if time.monotonic() > deadline or process.poll() is not None:
                            self.fail("fake child did not start")
                        time.sleep(.02)
                    child_pid = int((output / "child.pid").read_text())
                    process.send_signal(signal.SIGTERM)
                stdout, stderr = process.communicate(timeout=40)
                self.assertEqual(process.returncode, 1 if cancel or bad_exit else 0,
                                 (stdout, stderr))
                result = json.loads((output / "result.json").read_text())
                self.assertEqual(result["status"], "incomplete" if cancel or bad_exit else "passed")
                self.assertEqual(len(result["cases"]), 0 if cancel or bad_exit else 12)
                if child_pid is not None:
                    with self.assertRaises(ProcessLookupError):
                        os.kill(child_pid, 0)
            finally:
                if process.poll() is None:
                    process.terminate()
                    try:
                        process.communicate(timeout=15)
                    except subprocess.TimeoutExpired:
                        process.kill()
                        process.communicate(timeout=5)
                settle_group(process)
                # The child owns a separate process group. Preserve cleanup even
                # if the test fails before its normal supervisor assertion.
                witness = output / "child.pid"
                if witness.exists():
                    pid = int(witness.read_text())
                    for sig in (signal.SIGTERM, signal.SIGKILL):
                        try:
                            os.killpg(pid, sig)
                        except ProcessLookupError:
                            break
                        deadline = time.monotonic() + 5
                        while time.monotonic() < deadline:
                            try:
                                os.killpg(pid, 0)
                            except ProcessLookupError:
                                break
                            time.sleep(.02)
                    with self.assertRaises(ProcessLookupError):
                        os.killpg(pid, 0)

    def test_supervised_success(self):
        self.run_fixture()

    def test_success_markers_do_not_hide_failed_exit(self):
        self.run_fixture(bad_exit=True)

    def test_cancellation_settles_owned_child(self):
        self.run_fixture(cancel=True)

if __name__ == "__main__":
    unittest.main()
