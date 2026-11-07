#!/usr/bin/env python3
"""TS-09q: isolate native XCB server loss from every host desktop session.

Only the Xvfb instance spawned here can be stopped. A byte-line handshake
ensures that startup, terminal observation, retry, and replacement are distinct
evidence boundaries; all external waits have fixed monotonic deadlines.
"""
import collections
import os
import pathlib
import secrets
import struct
import selectors
import subprocess
import sys
import tempfile
import time


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def reserve_display():
    # Pick a high, currently-unused socket/lock pair. Xvfb itself atomically
    # refuses a competing owner; never remove someone else's server files.
    for number in range(470, 850):
        if not pathlib.Path(f"/tmp/.X{number}-lock").exists() and not pathlib.Path(
            f"/tmp/.X11-unix/X{number}"
        ).exists():
            return number
    raise RuntimeError("No unused isolated X display number")


def await_socket(server, number, timeout=8):
    path = pathlib.Path(f"/tmp/.X11-unix/X{number}")
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        require(server.poll() is None, f"Isolated Xvfb exited {server.returncode}")
        if path.exists():
            return
        time.sleep(0.02)
    raise RuntimeError("Isolated Xvfb did not create its server socket")


class ProbeOutput:
    def __init__(self, process, prefix, transcript):
        self.prefix = prefix
        self.transcript = transcript
        self.process = process
        self.selector = selectors.DefaultSelector()
        self.selector.register(process.stdout.fileno(), selectors.EVENT_READ)
        self.buffer = b""
        self.lines = collections.deque(maxlen=80)

    def wait(self, expected, timeout):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            # Complete lines can already be buffered from an earlier read;
            # never wait for another descriptor wakeup to consume them.
            while b"\n" in self.buffer:
                raw, self.buffer = self.buffer.split(b"\n", 1)
                line = raw.decode("utf-8", errors="replace").strip()
                self.lines.append(line)
                if line.startswith(("TS09R_RESUME_TURNS=",
                                    "TS09R_RECOVERY_DIAG ")):
                    print(line, flush=True)
                if line == expected:
                    print(f"{self.prefix}_{expected}=1", flush=True)
                    return
            for key, _ in self.selector.select(timeout=min(0.25, max(0, deadline-time.monotonic()))):
                chunk = os.read(key.fd, 65536)
                if not chunk:
                    raise RuntimeError(f"Native probe closed output before {expected}")
                self.transcript.write(chunk)
                self.transcript.flush()
                self.buffer += chunk
                require(len(self.buffer) <= 65536, "Unbounded native probe output line")
            if self.process.poll() is not None and b"\n" not in self.buffer:
                raise RuntimeError(f"Native probe exited before {expected}: {self.process.returncode}")
        raise RuntimeError(f"Native probe timed out awaiting {expected}")

    def diagnostic_tail(self):
        return "\n".join(self.lines)


def stop_owned(process):
    if process is not None and process.poll() is None:
        process.terminate()
        try:
            process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait(timeout=5)


def main():
    require(len(sys.argv) in (2, 3) and
            (len(sys.argv) == 2 or
             sys.argv[2] in ("--backpressure", "--generation",
                             "--multi-generation", "--multi-finalize",
                             "--publish-finalize", "--capacity")),
            "usage: xcb_server_loss_runner.py NATIVE_PROBE "
            "[--backpressure|--generation|--multi-generation|--multi-finalize"
            "|--publish-finalize|--capacity]")
    backpressure = len(sys.argv) == 3 and sys.argv[2] == "--backpressure"
    capacity = len(sys.argv) == 3 and sys.argv[2] == "--capacity"
    finalize_during_loss = len(sys.argv) == 3 and sys.argv[2] == "--multi-finalize"
    finalize_during_publish = (len(sys.argv) == 3 and
                               sys.argv[2] == "--publish-finalize")
    multi_generation = (len(sys.argv) == 3 and
                        sys.argv[2] in ("--multi-generation", "--multi-finalize",
                                        "--publish-finalize"))
    generation = (len(sys.argv) == 3 and sys.argv[2] == "--generation"
                  or multi_generation)
    label = ("TS09V" if capacity else
             "TS09TP" if finalize_during_publish else
             "TS09TF" if finalize_during_loss else
             ("TS09T" if multi_generation else
              ("TS09S" if generation else
               ("TS09R" if backpressure else "TS09Q"))))
    executable = pathlib.Path(sys.argv[1]).resolve()
    require(executable.is_file(), "Missing native XCB probe executable")
    tmp_root = pathlib.Path("build/tmp").resolve()
    tmp_root.mkdir(parents=True, exist_ok=True)
    number = reserve_display()
    display = f":{number}"
    workspace = pathlib.Path(
        tempfile.mkdtemp(prefix=f"{label.lower()}-xcb-", dir=tmp_root)
    )
    auth = workspace / "Xauthority"
    # A binary Xauthority record avoids xauth's dependence on a configured
    # host name (isolated FreeBSD hosts may have an empty gethostname()).
    # FamilyWild matches only for clients explicitly given this private file.
    def field(data):
        return struct.pack(">H", len(data)) + data

    cookie = secrets.token_bytes(16)
    auth.write_bytes(
        struct.pack(">H", 65535) + field(b"") + field(b"")
        + field(b"MIT-MAGIC-COOKIE-1") + field(cookie)
    )
    auth.chmod(0o600)
    env = os.environ.copy()
    env["DISPLAY"] = display
    env["XAUTHORITY"] = str(auth)
    # An explicit XCB Runtime is used, regardless of the host compositor.
    def launch_server(index):
        log = (workspace / f"xvfb-{index}.log").open("wb")
        try:
            process = subprocess.Popen(
                ["Xvfb", display, "-screen", "0", "1280x720x24",
                 "-nolisten", "tcp", "-noreset", "-auth", str(auth)],
                stdout=log, stderr=subprocess.STDOUT, env=env,
            )
        except BaseException:
            log.close()
            raise
        return process, log

    server = None
    log = None
    native = None
    output = None
    try:
        server, log = launch_server(1)
        await_socket(server, number)
        if capacity:
            probe_mode = "--isolated-xvfb-capacity"
        elif finalize_during_publish:
            probe_mode = "--isolated-xvfb-publish-finalize"
        elif finalize_during_loss:
            probe_mode = "--isolated-xvfb-multi-finalize"
        elif multi_generation:
            probe_mode = "--isolated-xvfb-multi-generation"
        elif generation:
            probe_mode = "--isolated-xvfb-generation"
        elif backpressure:
            probe_mode = "--isolated-xvfb-backpressure"
        else:
            probe_mode = "--isolated-xvfb"
        native = subprocess.Popen(
            [str(executable), probe_mode], stdin=subprocess.PIPE,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env,
            bufsize=0,
        )
        output = ProbeOutput(
            native, label, (workspace / "native.log").open("wb"))
        output.wait("READY", 15)
        if capacity:
            output.wait("CAPACITY_HELD", 8)
        if backpressure:
            output.wait("PAUSED", 8)
        if generation:
            output.wait("PRIMED", 8)
        stop_owned(server)
        server = None
        log.close()
        log = None
        native.stdin.write(b"LOSS\n")
        native.stdin.flush()
        if backpressure:
            output.wait("QUIET", 5)
        if capacity:
            output.wait("EOF_WHILE_HELD", 5)
        output.wait("TERMINAL", 8)
        if capacity:
            output.wait("ORIGINAL_CAPACITY_RETURNED", 5)
            output.wait("CAPACITY_SNAPSHOT_PUBLISHED", 5)
        output.wait("LOST", 10)
        server, log = launch_server(2)
        await_socket(server, number)
        native.stdin.write(b"RESTORED\n")
        native.stdin.flush()
        if generation:
            output.wait("VALID", 13)
        if capacity:
            output.wait("CAPACITY_RECOVERED", 13)
        output.wait("RECOVERED", 13)
        if multi_generation:
            output.wait("PRIMED_AGAIN", 8)
            stop_owned(server)
            server = None
            log.close()
            log = None
            native.stdin.write(b"LOSS_AGAIN\n")
            native.stdin.flush()
            output.wait("TERMINAL_AGAIN", 8)
            output.wait("LOST_AGAIN", 10)
            if finalize_during_loss:
                output.wait("FINALIZED", 12)
            else:
                server, log = launch_server(3)
                await_socket(server, number)
                native.stdin.write(b"RESTORED_AGAIN\n")
                native.stdin.flush()
                if finalize_during_publish:
                    output.wait("FINALIZED", 18)
                else:
                    output.wait("VALID_AGAIN", 18)
        output.wait("PASS", 10)
        require(native.wait(timeout=5) == 0, "Native probe reported failure")
        print(f"{label}_RESULT=PASS", flush=True)
    except BaseException:
        if output is not None:
            print(f"{label}_NATIVE_TAIL:\n" + output.diagnostic_tail(),
                  file=sys.stderr)
        if log is not None:
            log.flush()
            newest_log = next(
                workspace / f"xvfb-{index}.log"
                for index in (3, 2, 1)
                if (workspace / f"xvfb-{index}.log").exists()
            )
            text = newest_log.read_text(errors="replace")
            print(f"{label}_XVFB_TAIL:\n" + text[-2000:],
                  file=sys.stderr)
        raise
    finally:
        stop_owned(native)
        stop_owned(server)
        if log is not None:
            log.close()
        if output is not None:
            # The child has exited or was reaped above. Preserve any remaining
            # bytes on both success and first failure, not just the tail.
            output.transcript.write(native.stdout.read())
            output.transcript.close()
            output.selector.close()
        print(f"{label}_RECEIPTS={workspace}", flush=True)


if __name__ == "__main__":
    main()
