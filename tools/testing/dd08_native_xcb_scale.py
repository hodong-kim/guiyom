#!/usr/bin/env python3
"""Bounded, owned native XCB/DD-08 scale witness (no fake surface events)."""

import argparse
import ctypes
import ctypes.util
import hashlib
import json
import os
from pathlib import Path
import re
import select
import shutil
import signal
import struct
import subprocess
import time


PROJECT = Path(__file__).resolve().parents[2]


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def stop_owned(process):
    if process is None:
        return None
    if process.poll() is None:
        os.killpg(process.pid, signal.SIGTERM)
        try:
            process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            os.killpg(process.pid, signal.SIGKILL)
            process.wait(timeout=10)
    return process.returncode


class XSettingsOwner:
    def __init__(self, display_name, display_scale, text_dpi):
        library = ctypes.util.find_library("X11")
        if library is None:
            raise RuntimeError("libX11 is required for native XSETTINGS")
        xlib = ctypes.CDLL(library)
        ptr = ctypes.c_void_p
        ul = ctypes.c_ulong
        xlib.XOpenDisplay.argtypes = [ctypes.c_char_p]
        xlib.XOpenDisplay.restype = ptr
        xlib.XDefaultScreen.argtypes = [ptr]
        xlib.XDefaultScreen.restype = ctypes.c_int
        xlib.XRootWindow.argtypes = [ptr, ctypes.c_int]
        xlib.XRootWindow.restype = ul
        xlib.XInternAtom.argtypes = [ptr, ctypes.c_char_p, ctypes.c_int]
        xlib.XInternAtom.restype = ul
        xlib.XCreateSimpleWindow.argtypes = [
            ptr, ul, ctypes.c_int, ctypes.c_int, ctypes.c_uint,
            ctypes.c_uint, ctypes.c_uint, ul, ul
        ]
        xlib.XCreateSimpleWindow.restype = ul
        xlib.XChangeProperty.argtypes = [
            ptr, ul, ul, ul, ctypes.c_int, ctypes.c_int,
            ctypes.POINTER(ctypes.c_ubyte), ctypes.c_int
        ]
        xlib.XChangeProperty.restype = ctypes.c_int
        xlib.XSetSelectionOwner.argtypes = [ptr, ul, ul, ul]
        xlib.XGetSelectionOwner.argtypes = [ptr, ul]
        xlib.XGetSelectionOwner.restype = ul
        xlib.XSync.argtypes = [ptr, ctypes.c_int]
        xlib.XDestroyWindow.argtypes = [ptr, ul]
        xlib.XCloseDisplay.argtypes = [ptr]
        self.xlib = xlib
        # Xvfb can publish its display number before it accepts X clients.
        # Retry only this startup handshake, never a Guiyom test failure.
        deadline = time.monotonic() + 3
        self.display = None
        while time.monotonic() < deadline:
            self.display = xlib.XOpenDisplay(display_name.encode("ascii"))
            if self.display:
                break
            time.sleep(0.05)
        if not self.display:
            raise RuntimeError("Cannot connect to exclusively owned Xvfb")
        self.window = 0
        try:
            screen = xlib.XDefaultScreen(self.display)
            root = xlib.XRootWindow(self.display, screen)
            self.window = xlib.XCreateSimpleWindow(
                self.display, root, 0, 0, 1, 1, 0, 0, 0
            )
            if not self.window:
                raise RuntimeError("Cannot create private XSETTINGS owner Window")
            selection = xlib.XInternAtom(
                self.display, f"_XSETTINGS_S{screen}".encode("ascii"), 0
            )
            settings_type = xlib.XInternAtom(
                self.display, b"_XSETTINGS_SETTINGS", 0
            )
            if not selection or not settings_type:
                raise RuntimeError("XSETTINGS atoms unavailable")
            self.selection = selection
            self.settings_type = settings_type
            self.serial = 0
            self.setting_changes = {}
            self.packet_sha256 = self.publish(display_scale, text_dpi)
            xlib.XSetSelectionOwner(self.display, selection, self.window, 0)
            xlib.XSync(self.display, 0)
            if xlib.XGetSelectionOwner(self.display, selection) != self.window:
                raise RuntimeError("Independent XSETTINGS ownership was not installed")
            self.screen = screen
        except BaseException:
            self.close()
            raise

    def publish(self, display_scale, text_dpi):
        # PropertyNotify is a real XCB event on the *same* owned native Window.
        # No Guiyom tester seam or synthetic Window_Resize is used here.
        self.serial += 1
        settings = [
            ("Gdk/WindowScalingFactor", display_scale),
            ("Gdk/UnscaledDPI", text_dpi * 1024),
        ]
        packet = bytearray(
            struct.pack("<BxxxII", 0, self.serial, len(settings))
        )
        for name, value in settings:
            previous = self.setting_changes.get(name)
            changed_serial = (previous[1] if previous is not None and previous[0] == value
                              else self.serial)
            self.setting_changes[name] = (value, changed_serial)
            encoded = name.encode("ascii")
            packet.extend(struct.pack("<BBH", 0, 0, len(encoded)))
            packet.extend(encoded)
            packet.extend(b"\0" * (-len(encoded) % 4))
            packet.extend(struct.pack("<Ii", changed_serial, value))
        data = (ctypes.c_ubyte * len(packet)).from_buffer_copy(packet)
        self.xlib.XChangeProperty(
            self.display, self.window, self.settings_type, self.settings_type,
            8, 0, data, len(packet)
        )
        self.xlib.XSync(self.display, 0)
        return hashlib.sha256(packet).hexdigest()

    def close(self):
        if self.display:
            if self.window:
                self.xlib.XDestroyWindow(self.display, self.window)
                self.window = 0
            self.xlib.XCloseDisplay(self.display)
            self.display = None


def launch_xvfb(log):
    server_bin = shutil.which("Xvfb")
    if not server_bin:
        raise RuntimeError("Missing Xvfb")
    read_fd, write_fd = os.pipe()
    try:
        process = subprocess.Popen(
            [server_bin, "-displayfd", str(write_fd),
             "-screen", "0", "2400x1800x24",
             "-nolisten", "tcp", "-noreset"],
            pass_fds=[write_fd], stdin=subprocess.DEVNULL,
            stdout=log, stderr=subprocess.STDOUT, start_new_session=True,
        )
    except BaseException:
        os.close(read_fd)
        raise
    finally:
        os.close(write_fd)
    try:
        # displayfd is a newline-framed protocol. The number and newline may
        # arrive in separate writes; closing after digits can give Xvfb EPIPE.
        deadline = time.monotonic() + 20
        raw = bytearray()
        while b"\n" not in raw:
            remaining = deadline - time.monotonic()
            if remaining <= 0 or not select.select(
                    [read_fd], [], [], remaining)[0]:
                raise RuntimeError("Owned Xvfb displayfd startup timed out")
            chunk = os.read(read_fd, 32 - len(raw))
            if not chunk:
                raise RuntimeError("Owned Xvfb displayfd EOF before newline")
            raw.extend(chunk)
            if len(raw) == 32 and b"\n" not in raw:
                raise RuntimeError("Owned Xvfb displayfd frame exceeds 32 bytes")
        if not re.fullmatch(rb"[0-9]+\n", raw) or process.poll() is not None:
            raise RuntimeError(f"Owned Xvfb startup failed: {bytes(raw)!r}")
        return process, ":" + raw[:-1].decode("ascii")
    except BaseException:
        stop_owned(process)
        raise
    finally:
        os.close(read_fd)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--binary", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--display-scale", type=int, choices=[1, 2], required=True)
    parser.add_argument("--text-dpi", type=int, choices=[96, 144], required=True)
    parser.add_argument("--transition-display-scale", type=int, choices=[1, 2])
    parser.add_argument("--transition-text-dpi", type=int, choices=[96, 144])
    parser.add_argument("--demo-grid-scroll-fallback", action="store_true")
    parser.add_argument("--prepared-scroll-grid", action="store_true")
    parser.add_argument("--prepared-scroll-title-grid", action="store_true")
    parser.add_argument("--timeout", type=int, default=150)
    args = parser.parse_args()
    if sum((args.prepared_scroll_grid, args.prepared_scroll_title_grid,
            args.demo_grid_scroll_fallback)) > 1:
        parser.error("Native Scroll modes are mutually exclusive")
    prepared_scroll = args.prepared_scroll_grid or args.prepared_scroll_title_grid
    if prepared_scroll and args.transition_display_scale is not None:
        parser.error("Exact prepared Scroll live transitions are a separate gate")
    transitioning = args.transition_display_scale is not None
    if transitioning != (args.transition_text_dpi is not None):
        parser.error("Both transition scale arguments must be supplied together")
    if transitioning and (
        args.transition_display_scale == args.display_scale
        and args.transition_text_dpi == args.text_dpi
    ):
        parser.error("Transition must change at least one native scale")
    if not 1 <= args.timeout <= 300:
        parser.error("--timeout must be between 1 and 300 seconds")
    binary = args.binary.resolve(strict=True)
    output = args.output.resolve()
    build_tmp = (PROJECT / "build/tmp").resolve()
    if not output.is_relative_to(build_tmp):
        parser.error("--output must be under project build/tmp")
    if output.exists():
        parser.error("--output may not overwrite an existing receipt directory")
    output.mkdir(parents=True)
    report = {
        "schema": 1,
        "binary": str(binary),
        "binary_sha256": sha256(binary),
        "native_test_source_sha256": sha256(
            PROJECT / "tests/tests-default_ui_density.adb"
        ),
        "test_main_source_sha256": sha256(PROJECT / "tests/test_main.adb"),
        "scale_supervisor_source_sha256": sha256(Path(__file__)),
        "display_scale_requested": args.display_scale,
        "text_dpi_requested": args.text_dpi,
        "live_transition": transitioning,
        "demo_grid_scroll_fallback": args.demo_grid_scroll_fallback,
        "prepared_scroll_grid": args.prepared_scroll_grid,
        "prepared_scroll_title_grid": args.prepared_scroll_title_grid,
        "transition_target_display_scale": args.transition_display_scale,
        "transition_target_text_dpi": args.transition_text_dpi,
        "observed_native_scale": None,
        "observed_transition_scale": None,
        "transition_packet_sha256": None,
        "host_exit": None,
        "owned_xvfb_exit": None,
        "timed_out": False,
        "passed": False,
        "owned_xvfb_startup_attempts": [],
    }
    server = None
    child = None
    owner = None
    failure = None
    try:
        with (output / "xvfb.log").open("wb") as server_log:
            # Server-only startup retry: never repeat a started test binary.
            for attempt in range(1, 4):
                server_log.write(f"Xvfb startup attempt {attempt}\n".encode())
                server_log.flush()
                try:
                    server, display = launch_xvfb(server_log)
                    owner = XSettingsOwner(
                        display, args.display_scale, args.text_dpi
                    )
                except (OSError, RuntimeError) as error:
                    exit_code = stop_owned(server)
                    report["owned_xvfb_startup_attempts"].append({
                        "attempt": attempt,
                        "error": str(error),
                        "reaped_exit_code": exit_code,
                    })
                    server = None
                    if attempt == 3:
                        raise
                    time.sleep(0.3)
                else:
                    report["owned_xvfb_startup_attempts"].append({
                        "attempt": attempt,
                        "error": None,
                    })
                    break
            report["owned_display"] = display
            report["xsettings_owner_window"] = owner.window
            report["xsettings_packet_sha256"] = owner.packet_sha256
            env = dict(os.environ)
            env["DISPLAY"] = display
            env["XDG_SESSION_TYPE"] = "x11"
            env.pop("WAYLAND_DISPLAY", None)
            env.pop("GUIYOM_NATIVE_FOCUS_ONLY", None)
            env.pop("GUIYOM_DD08_NATIVE_DEMO_GRID_SCROLL_FALLBACK", None)
            env.pop("GUIYOM_NATIVE_SHARED_FORM", None)
            env.pop("GUIYOM_DD08_NATIVE_TITLE_GRID", None)
            if args.prepared_scroll_title_grid:
                env["GUIYOM_DD08_NATIVE_TITLE_GRID"] = "1"
            if args.demo_grid_scroll_fallback:
                env["GUIYOM_DD08_NATIVE_DEMO_GRID_SCROLL_FALLBACK"] = "1"
            if not prepared_scroll:
                env["GUIYOM_NATIVE_SHARED_FORM"] = "1"
            env["GUIYOM_DD08_NATIVE_EXPECT_DISPLAY_SCALE"] = str(
                args.display_scale
            )
            env["GUIYOM_DD08_NATIVE_EXPECT_TEXT_SCALE"] = (
                "1" if args.text_dpi == 96 else "3/2"
            )
            for key in (
                "GUIYOM_DD08_NATIVE_TRANSITION_READY_FILE",
                "GUIYOM_DD08_NATIVE_TRANSITION_DISPLAY_SCALE",
                "GUIYOM_DD08_NATIVE_TRANSITION_TEXT_SCALE",
            ):
                env.pop(key, None)
            ready_file = output / "transition.ready"
            if transitioning:
                env["GUIYOM_DD08_NATIVE_TRANSITION_READY_FILE"] = str(ready_file)
                env["GUIYOM_DD08_NATIVE_TRANSITION_DISPLAY_SCALE"] = str(
                    args.transition_display_scale
                )
                env["GUIYOM_DD08_NATIVE_TRANSITION_TEXT_SCALE"] = (
                    "1" if args.transition_text_dpi == 96 else "3/2"
                )
            with (output / "native.log").open("wb") as child_log:
                child = subprocess.Popen(
                    [str(binary),
                     ("--dd08-native-scroll-title-grid-probe"
                      if args.prepared_scroll_title_grid else
                      "--dd08-native-scroll-grid-probe"
                      if args.prepared_scroll_grid else
                      "--dd08-native-form-probe")],
                    env=env, stdin=subprocess.DEVNULL, stdout=child_log,
                    stderr=subprocess.STDOUT, start_new_session=True,
                )
                deadline = time.monotonic() + args.timeout
                if transitioning:
                    # Bounded one-shot handshake: never retry/restart after
                    # application admission; the child owns its callback frame.
                    while not ready_file.is_file():
                        if child.poll() is not None:
                            report["host_exit"] = child.returncode
                            raise RuntimeError(
                                "Native Form exited before scale-transition handshake"
                            )
                        if time.monotonic() >= deadline:
                            report["timed_out"] = True
                            raise RuntimeError("Native Form scale handshake timed out")
                        time.sleep(0.025)
                    if ready_file.read_text().strip() != "ready":
                        raise RuntimeError("Invalid native transition readiness marker")
                    if child.poll() is not None:
                        report["host_exit"] = child.returncode
                        raise RuntimeError(
                            "Native Form exited before XSETTINGS update"
                        )
                    report["transition_packet_sha256"] = owner.publish(
                        args.transition_display_scale, args.transition_text_dpi
                    )
                try:
                    remaining = max(0.001, deadline - time.monotonic())
                    report["host_exit"] = child.wait(timeout=remaining)
                except subprocess.TimeoutExpired:
                    report["timed_out"] = True
                    report["host_exit"] = stop_owned(child)
            log = (output / "native.log").read_text(errors="replace")
            scale_prefix = ("Native exact Scroll observed display scale:"
                            if prepared_scroll
                            else "Native observed display scale:")
            observations = re.findall(
                re.escape(scale_prefix) + r"\s*(\d+)\s*/\s*(\d+)"
                r"\s+text scale:\s*(\d+)\s*/\s*(\d+)",
                log,
            )
            report["observed_native_scale"] = observations
            expected = (
                str(args.display_scale), "1",
                "1" if args.text_dpi == 96 else "3",
                "1" if args.text_dpi == 96 else "2"
            )
            if report["host_exit"] != 0 or report["timed_out"]:
                raise RuntimeError("Native DD-08 focused process failed")
            if observations != [expected]:
                raise RuntimeError(
                    f"Native scale provenance disagrees: {observations!r}"
                )
            if transitioning:
                changed = re.findall(
                    r"Native transition observed display scale:\s*(\d+)\s*/\s*(\d+)"
                    r"\s+text scale:\s*(\d+)\s*/\s*(\d+)", log
                )
                report["observed_transition_scale"] = changed
                changed_expected = (
                    str(args.transition_display_scale), "1",
                    "1" if args.transition_text_dpi == 96 else "3",
                    "1" if args.transition_text_dpi == 96 else "2",
                )
                if changed != [changed_expected]:
                    raise RuntimeError(
                        f"Native transition scale provenance disagrees: {changed!r}"
                    )
                if not report["transition_packet_sha256"]:
                    raise RuntimeError("Native XSETTINGS update was never published")
            backend_marker = ("Native exact Scroll backend: GUIYOM.DISPLAY.XCB.CONTEXT"
                              if prepared_scroll
                              else "Native shared Form backend: GUIYOM.DISPLAY.XCB.CONTEXT")
            if backend_marker not in log:
                raise RuntimeError("Focused scenario did not run on native XCB")
            grid_marker = (
                "Native demo Grid/Scroll unsupported whole-root legacy pass"
            )
            if args.demo_grid_scroll_fallback and grid_marker not in log:
                raise RuntimeError("Native Grid/Scroll fallback witness missing")
            if not re.search(r"suites passed\s*:\s*1\s", log):
                raise RuntimeError("Focused suite was not completed")
            if prepared_scroll and \
                    "Native exact Scroll prepared Window pass" not in log:
                raise RuntimeError("Exact Scroll native publication witness missing")
            if args.prepared_scroll_title_grid and (
                    "Native titled Scroll prepared Window pass" not in log):
                raise RuntimeError("Titled Scroll native publication witness missing")
            expected_cases = 1 if prepared_scroll else 6
            if not re.search(r"cases executed\s*:\s*" + str(expected_cases) + r"\s", log):
                raise RuntimeError("Focused suite scenario count differs")
            if "Result: [SUCCESS] All test cases passed." not in log:
                raise RuntimeError("Focused suite has no passing terminal summary")
    except BaseException as error:
        failure = f"{type(error).__name__}: {error}"
    finally:
        cleanup_errors = []
        if child is not None:
            try:
                report["host_exit"] = (
                    stop_owned(child) if child.poll() is None else child.returncode
                )
            except BaseException as error:
                cleanup_errors.append(f"child reap: {error}")
        if owner is not None:
            try:
                owner.close()
            except BaseException as error:
                cleanup_errors.append(f"XSETTINGS owner close: {error}")
        if server is not None:
            try:
                report["owned_xvfb_exit"] = stop_owned(server)
            except BaseException as error:
                cleanup_errors.append(f"Xvfb reap: {error}")
        report["cleanup_errors"] = cleanup_errors
        report["native_log_sha256"] = sha256(output / "native.log") if (
            output / "native.log"
        ).exists() else None
        report["error"] = failure or (
            "; ".join(cleanup_errors) if cleanup_errors else None
        )
        report["passed"] = (
            failure is None
            and not cleanup_errors
            and report["host_exit"] == 0
            and report["owned_xvfb_exit"] == 0
            and not report["timed_out"]
        )
        (output / "receipt.json").write_text(
            json.dumps(report, indent=2, sort_keys=True) + "\n"
        )
    if not report["passed"]:
        raise RuntimeError(
            f"Native DD-08 scale acceptance failed: {report['error']}"
        )
    print(
        f"DD08_NATIVE_XCB_SCALE_PASS display={args.display_scale}/1 "
        f"text={'1/1' if args.text_dpi == 96 else '3/2'} "
        f"transition={report['observed_transition_scale']} "
        f"host_exit=0 display={report['owned_display']}"
    )


if __name__ == "__main__":
    main()
