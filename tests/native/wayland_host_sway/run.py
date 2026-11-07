#!/usr/bin/env python3
"""Bounded owned headless compositor acceptance; never use a desktop socket."""
import argparse
import hashlib
import json
import os
import re
from pathlib import Path
import signal
import stat
import subprocess
import tempfile
import time


def settle(process):
    if process is None:
        return True
    def alive():
        try:
            os.killpg(process.pid, 0)
            return True
        except ProcessLookupError:
            return False
    for sig in (signal.SIGTERM, signal.SIGKILL):
        try:
            os.killpg(process.pid, sig)
        except ProcessLookupError:
            pass
        deadline = time.monotonic() + 5
        while alive() and time.monotonic() < deadline:
            process.poll()  # Reap the exact leader without assuming descendants exited.
            time.sleep(0.02)
        if not alive():
            process.wait(timeout=1)
            return True
    return False



def loss_ready(stage):
    path = stage / "loss-ready"
    try:
        metadata = path.lstat()
    except FileNotFoundError:
        return False
    expected = b"guiyom-owned-loss-v1\n"
    if not stat.S_ISREG(metadata.st_mode) or metadata.st_size != len(expected):
        raise RuntimeError("invalid owned-loss readiness marker")
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW)
    try:
        opened = os.fstat(fd)
        if not stat.S_ISREG(opened.st_mode) or (opened.st_dev, opened.st_ino) != (metadata.st_dev, metadata.st_ino):
            raise RuntimeError("owned-loss readiness identity changed")
        if os.read(fd, len(expected) + 1) != expected:
            raise RuntimeError("invalid owned-loss readiness payload")
    finally:
        os.close(fd)
    return True


def inject_owned_loss(sway, stage):
    if not loss_ready(stage) or sway.pid <= 1 or sway.poll() is not None:
        raise RuntimeError("owned compositor not live at loss boundary")
    if os.getpgid(sway.pid) != sway.pid:
        raise RuntimeError("owned compositor process-group identity changed")
    os.killpg(sway.pid, signal.SIGTERM)
    return {"loss_injected": True, "loss_pid": sway.pid, "loss_pgid": sway.pid,
            "loss_signal": int(signal.SIGTERM), "loss_injected_monotonic": time.monotonic()}



def post_stop_requests(log):
    marker = "SWAY_DISPATCH_STOP "
    if log.count(marker) != 1:
        raise RuntimeError("expected one irreversible dispatch-stop receipt")
    after_stop = log.split(marker, 1)[1]
    # WAYLAND_DEBUG=client is fixed by this supervisor. This checks both the
    # fixture and linked product boundary, unlike fixture entrypoint counters.
    return sum(" -> " in line for line in after_stop.splitlines())


def audit_late_input(log):
    """Require actual live-listener events, not just an unrelated pending queue."""
    names = ("SWAY_LATE_HOLD ", "SWAY_LATE_CONTROL_DONE",
             "SWAY_LATE_BARRIER ", "SWAY_LATE_REVOKE ",
             "SWAY_LATE_DISPATCH_BEGIN ", "SWAY_LATE_DISPATCH_END ")
    positions = []
    lines = log.splitlines()
    for name in names:
        found = [i for i, line in enumerate(lines) if line.startswith(name)]
        if len(found) != 1:
            raise RuntimeError("late-input requires one " + name.strip())
        positions.append(found[0])
    if positions != sorted(set(positions)):
        raise RuntimeError("late-input boundary ordering")
    hold, control, barrier, revoke, begin, end = positions
    match = re.fullmatch(r"SWAY_LATE_HOLD surface=(\d+) epoch=(\d+) request=(\d+)", lines[hold])
    if not match or not all(int(value) > 0 for value in match.groups()):
        raise RuntimeError("late-input exact target identity")
    surface, epoch, request = map(int, match.groups())
    if lines[barrier] != f"SWAY_LATE_BARRIER surface={surface} prepared=0 depth=0" or \
       lines[revoke] != "SWAY_LATE_REVOKE role_retired=1 target_returned=0" or \
       lines[begin] != f"SWAY_LATE_DISPATCH_BEGIN surface={surface}" or \
       lines[end] != f"SWAY_LATE_DISPATCH_END surface={surface}":
        raise RuntimeError("late-input retained ownership receipt")
    relevant = lines[hold:end + 1]
    if any("discarded " in line for line in relevant):
        raise RuntimeError("late-input discarded native closure")
    if any(re.search(r"wl_pointer#\d+\.", line) for line in lines[hold:begin]):
        raise RuntimeError("late-input pointer dispatched before revocation")
    events = lines[begin + 1:end]
    enters = [(i, re.search(r"(?<! -> )wl_pointer#(\d+)\.enter\(\d+, wl_surface#(\d+),", line))
              for i, line in enumerate(events) if re.search(r"wl_pointer#\d+\.enter\(", line)]
    if len(enters) != 1 or not enters[0][1] or int(enters[0][1].group(2)) != surface:
        raise RuntimeError("late-input exact surface enter")
    pointer = int(enters[0][1].group(1))
    buttons = [(i, re.search(r"wl_pointer#(\d+)\.button\(\d+, (\d+), (\d+), (\d+)\)", line))
               for i, line in enumerate(events) if re.search(r"wl_pointer#\d+\.button\(", line)]
    if len(buttons) != 2 or any(not match for _, match in buttons):
        raise RuntimeError("late-input exact button pair")
    values = [tuple(map(int, match.groups())) for _, match in buttons]
    if values != [(pointer, 2501, 272, 1), (pointer, 2502, 272, 0)] or \
       not enters[0][0] < buttons[0][0] < buttons[1][0]:
        raise RuntimeError("late-input pointer identity/button ordering")
    if any(" -> " in line and re.search(rf"wl_surface#{surface}\.destroy\(", line)
           for line in relevant):
        raise RuntimeError("late-input surface destroyed before native dispatch")
    return {"surface": surface, "pointer": pointer, "epoch": epoch,
            "request": request, "undiscarded_enter": 1, "undiscarded_buttons": 2}


def pin_source_objects(process):
    """Pin the owned live renderer's actual loader objects, not build-time text."""
    if process.poll() is not None or os.getpgid(process.pid) != process.pid:
        raise RuntimeError("source pin requires exact live compositor group")
    deadline = time.monotonic() + 5

    def package_field(field, package):
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise RuntimeError("source-pin package query deadline")
        try:
            return subprocess.check_output(
                ["/usr/bin/dpkg-query", "-W", "-f=" + "${" + field + "}", package],
                text=True, timeout=remaining)
        except subprocess.TimeoutExpired as error:
            raise RuntimeError("source-pin package query deadline") from error

    executable = Path(os.readlink(f"/proc/{process.pid}/exe"))
    executable_stat = Path(f"/proc/{process.pid}/exe").stat()
    expected = {
        "sway": ("1.12-1", r"sway"),
        "libwlroots-0.20": ("0.20.2-1", r"libwlroots-0\.20\.so(?:\.\d+)*"),
        "libwayland-server0": ("1.26.0-1", r"libwayland-server\.so\.0(?:\.\d+)*"),
        "libwayland-client0": ("1.26.0-1", r"libwayland-client\.so\.0(?:\.\d+)*"),
        "libpixman-1-0": ("0.46.4-1+b2", r"libpixman-1\.so\.0(?:\.\d+)*"),
    }
    mappings = []
    for line in Path(f"/proc/{process.pid}/maps").read_text().splitlines():
        fields = line.split(maxsplit=5)
        if len(fields) == 6:
            mappings.append(fields)
    result = {}
    for package, (version, pattern) in expected.items():
        candidates = [fields for fields in mappings
                      if re.fullmatch(pattern, Path(fields[5]).name)]
        paths = {fields[5] for fields in candidates}
        if len(paths) != 1:
            raise RuntimeError("missing/ambiguous loaded source library " + package)
        path = Path(paths.pop())
        before = path.stat()
        if package == "sway" and (path != executable or
                (before.st_dev, before.st_ino) != (executable_stat.st_dev, executable_stat.st_ino)):
            raise RuntimeError("loaded Sway executable identity mismatch")
        if any(int(fields[4]) != before.st_ino or
               tuple(int(part, 16) for part in fields[3].split(":")) !=
               (os.major(before.st_dev), os.minor(before.st_dev)) for fields in candidates):
            raise RuntimeError("loaded library inode identity mismatch")
        actual = package_field("Version", package)
        binary = package_field("binary:Package", package)
        if actual != version or not re.fullmatch(r"[a-z0-9.+:-]+", binary):
            raise RuntimeError("unreviewed loaded source package " + package)
        checksums = {}
        for line in Path("/var/lib/dpkg/info", binary + ".md5sums").read_text().splitlines():
            digest, name = line.split(maxsplit=1)
            checksums[name] = digest
        limit = 16 * 1024 * 1024
        if not 0 < before.st_size <= limit:
            raise RuntimeError("source-pin object size bound")
        # The file may grow after stat: bound the read itself, not just the
        # expected size. Never hash a truncated prefix as the loaded object.
        with path.open("rb") as stream:
            data = stream.read(limit + 1)
        if len(data) > limit:
            raise RuntimeError("source-pin object size bound")
        if len(data) != before.st_size:
            raise RuntimeError("loaded library size changed during pin")
        after = path.stat()
        if (before.st_dev, before.st_ino, before.st_size, before.st_mtime_ns) != \
           (after.st_dev, after.st_ino, after.st_size, after.st_mtime_ns):
            raise RuntimeError("loaded library changed during pin")
        if checksums.get(str(path).lstrip("/")) != hashlib.md5(data, usedforsecurity=False).hexdigest():
            raise RuntimeError("loaded library differs from installed package")
        result[package] = {"path": str(path), "package": binary, "version": actual,
                           "sha256": hashlib.sha256(data).hexdigest(),
                           "inode": before.st_ino, "device": before.st_dev}
        if time.monotonic() > deadline:
            raise RuntimeError("source-pin interval deadline")
    return result


def verify_source_objects(pin, process):
    # Re-pin actual live mappings/executable and package/file identity at the
    # other end of the interval, not just unchanged path contents.
    if pin_source_objects(process) != pin:
        raise RuntimeError("source-pinned live objects changed")


def audit_buffer_retirement(log, compositor_log, pin):
    expected = {"sway": "1.12-1", "libwlroots-0.20": "0.20.2-1", "libwayland-server0": "1.26.0-1",
                "libwayland-client0": "1.26.0-1", "libpixman-1-0": "0.46.4-1+b2"}
    if set(pin) != set(expected) or any(pin[p]["version"] != v for p, v in expected.items()):
        raise RuntimeError("buffer oracle requires reviewed runtime source versions")
    if compositor_log.count("Creating pixman renderer") != 1 or \
       len(re.findall(r"Creating \w+ renderer", compositor_log)) != 1 or \
       "Sway version 1.12\n" not in compositor_log:
        raise RuntimeError("buffer oracle requires one reviewed pixman renderer")
    names = ("FENCE_REQUEST", "FENCE_DONE", "HOLD", "ROLE_RETURNED", "NATIVE_RETURNED",
             "PRE_RELEASE_HELD", "BARRIER", "DISPATCH_BEGIN", "DISPATCH_END",
             "IN_TURN_HELD", "TARGET_RETURNED")
    lines = log.splitlines()
    host = [line if re.match(r"^\[[^]]+\] \{Default Queue\} ", line) else "" for line in lines]
    positions = {}
    for name in names:
        matches = [i for i, line in enumerate(lines) if line.startswith("SWAY_BUFFER_" + name + " ")]
        if len(matches) != 1:
            raise RuntimeError("buffer oracle unique " + name)
        positions[name] = matches[0]
    if list(positions.values()) != sorted(set(positions.values())):
        raise RuntimeError("buffer oracle phase ordering")
    request = re.fullmatch(r"SWAY_BUFFER_FENCE_REQUEST surface=(\d+) foreign=(\d+),(\d+),(\d+),(\d+) queues=isolated",
                           lines[positions["FENCE_REQUEST"]])
    if not request:
        raise RuntimeError("buffer oracle foreign identity receipt")
    surface, *foreign = map(int, request.groups())
    if not surface or not all(foreign[:3]) or foreign[3]:
        raise RuntimeError("buffer oracle exact app/two-capture ownership")
    for name in ("FENCE_DONE", "HOLD", "DISPATCH_BEGIN", "DISPATCH_END"):
        if lines[positions[name]] != f"SWAY_BUFFER_{name} surface={surface}":
            raise RuntimeError("buffer oracle surface identity")
    if lines[positions["BARRIER"]] != f"SWAY_BUFFER_BARRIER surface={surface} prepared=0 depth=0":
        raise RuntimeError("buffer oracle balanced barrier")
    for name in ("ROLE_RETURNED", "NATIVE_RETURNED", "PRE_RELEASE_HELD", "IN_TURN_HELD"):
        if lines[positions[name]] != f"SWAY_BUFFER_{name} target_returned=0":
            raise RuntimeError("buffer oracle premature target return")
    if lines[positions["TARGET_RETURNED"]] != "SWAY_BUFFER_TARGET_RETURNED count=1":
        raise RuntimeError("buffer oracle exact final target return")
    creations = [(i, re.search(r" -> wl_shm_pool#\d+\.create_buffer\(new id wl_buffer#(\d+), 0, 240, 192, 960, 0\)", line))
                 for i, line in enumerate(host[:positions["FENCE_REQUEST"]])
                 if re.search(r"create_buffer\(new id wl_buffer#\d+, 0, 240, 192, 960, 0\)", line)]
    if len(creations) != 1 or not creations[0][1]:
        raise RuntimeError("buffer oracle unique original SHM")
    created, match = creations[0]
    buffer = int(match.group(1))
    begin, end = positions["DISPATCH_BEGIN"], positions["DISPATCH_END"]
    attached = [i for i in range(created, positions["FENCE_REQUEST"])
                if re.search(rf" -> wl_surface#{surface}\.attach\(wl_buffer#{buffer}, 0, 0\)", host[i])]
    if len(attached) != 1 or not any(
        re.search(rf" -> wl_surface#{surface}\.commit\(\)", line)
        for line in host[attached[0] + 1:positions["FENCE_REQUEST"]]):
        raise RuntimeError("buffer oracle exact original publication")
    relevant = host[created:end + 1]
    if any("discarded " in line for line in lines[created:end + 1]):
        raise RuntimeError("buffer oracle discarded native closure")
    releases = [i for i in range(created, end)
                if re.search(rf"wl_buffer#{buffer}\.release\(\)", host[i])]
    if len(releases) != 1 or not begin < releases[0] < end or " -> " in host[releases[0]]:
        raise RuntimeError("buffer oracle exact pending-only release")
    if any(re.search(rf" -> wl_buffer#{buffer}\.destroy\(", line) for line in relevant):
        raise RuntimeError("buffer oracle premature buffer destruction")
    target_attaches = [i for i in range(created, end)
                      if re.search(rf" -> wl_surface#{surface}\.attach\(", host[i])]
    if len(target_attaches) != 2 or target_attaches[0] != attached[0] or \
       not positions["HOLD"] < target_attaches[1] < positions["ROLE_RETURNED"] or \
       not re.search(rf" -> wl_surface#{surface}\.attach\(nil, 0, 0\)", host[target_attaches[1]]):
        raise RuntimeError("buffer oracle changed/ambiguous content")
    if sum(bool(re.search(rf"\.attach\(wl_buffer#{buffer},", line)) for line in relevant) != 1:
        raise RuntimeError("buffer oracle shared original buffer")
    destroys = [i for i in range(created, end)
                if re.search(rf" -> wl_surface#{surface}\.destroy\(", host[i])]
    if len(destroys) != 1 or not positions["ROLE_RETURNED"] < destroys[0] < positions["NATIVE_RETURNED"]:
        raise RuntimeError("buffer oracle common-native phase")
    for i in range(created, end):
        if re.search(rf"wl_buffer#{buffer}\.release\(", lines[i]) and not host[i] and not any(
            "{" + name + "}" in lines[i] for name in ("Sway App", "Sway Control")):
            raise RuntimeError("buffer oracle unqualified release queue")
    frozen = lines[positions["FENCE_REQUEST"]:end + 1]
    foreign_by_queue = {"Sway App": foreign[:1], "Sway Control": foreign[1:]}
    if any("create_buffer(" in line or any(
        "{" + queue + "}" in line and re.search(rf" -> wl_buffer#{value}\.destroy\(", line)
        for queue, values in foreign_by_queue.items() for value in values if value)
        for line in frozen):
        raise RuntimeError("buffer oracle foreign allocation/reuse during freeze")
    return {"surface": surface, "buffer": buffer, "foreign_buffers": foreign,
            "original_shm_retained_while_mapped": True, "undiscarded_release": 1,
            "target_held_inside_release_turn": True}


def audit_scroll_selection(log, expected_id):
    matches = re.findall(r"^SWAY_SCROLL_SELECTED expected= *(\d+) observed= *(\d+) count=1 hidden=1$", log, re.M)
    if expected_id not in range(1, 257) or matches != [(str(expected_id), str(expected_id))]:
        raise RuntimeError("scroll exact observed Action identity")
    effects = re.findall(r"^SWAY_ACTIONS count= *(\d+) destroyed= *(\d+) stale_rejected= *(\d+)$", log, re.M)
    if effects != [("1", "258", "0")]:
        raise RuntimeError("scroll exact Action payload lifetime")
    return {"expected_id": expected_id, "observed_id": int(matches[0][1]),
            "selected_once": True, "payloads_destroyed": 258,
            "scope": "caller-semantic reveal plus actual captured-row pointer selection"}

def audit_scroll_wheel(log, negative=False, clipping=False):
    """Exact native delivery precedes each positive captured wheel witness."""
    if negative and clipping: raise RuntimeError("distinct scroll fixture modes")
    steps = 3 if clipping else 1
    lines = log.splitlines()
    boundaries = []
    for stage in range(3):
        positions = []
        for prefix in ("SWAY_WHEEL_SENT", "SWAY_WHEEL_DELIVERED", "SWAY_WHEEL_ACCEPT"):
            found = [i for i, line in enumerate(lines) if line.startswith(f"{prefix} stage={stage} ")]
            if len(found) != 1:
                raise RuntimeError("wheel unique stage receipt")
            positions.append(found[0])
        if positions != sorted(set(positions)) or (boundaries and positions[0] <= boundaries[-1][-1]):
            raise RuntimeError("wheel stage order")
        boundaries.append(positions)
    first = boundaries[0]
    match = re.fullmatch(r"SWAY_WHEEL_SENT stage=0 sign=0 surface=(\d+)", lines[first[0]])
    if not match or int(match[1]) == 0:
        raise RuntimeError("wheel live surface")
    surface = int(match[1])
    entered = re.findall(r"wl_pointer#(\d+)\.enter\(\d+, wl_surface#(\d+),",
                         "\n".join(lines[first[0]:first[1]]))
    if len(entered) != 1 or int(entered[0][1]) != surface:
        raise RuntimeError("wheel pointer baseline not settled")
    pointer = int(entered[0][0])
    origin = None
    targets_observed = []
    if negative or clipping:
        initial_time = 3000 if clipping else 2800
        moves = re.findall(rf"zwlr_virtual_pointer_v1#\d+\.motion_absolute\({initial_time}, (\d+), (\d+), 320, 240\)", log)
        enters = re.findall(rf"wl_pointer#{pointer}\.enter\(\d+, wl_surface#{surface}, ([\d.]+), ([\d.]+)\)", "\n".join(lines[first[0]:first[1]]))
        if len(moves) != 1 or len(enters) != 1:
            raise RuntimeError("negative baseline coordinate origin")
        origin = tuple(float(a)-float(b) for a,b in zip(moves[0], enters[0]))
    shifts = []
    for stage, (sent, delivered, accepted) in enumerate(boundaries):
        sign = 0 if stage == 0 else -1 if stage == 1 else 1
        if lines[sent] != f"SWAY_WHEEL_SENT stage={stage} sign={sign} surface={surface}" or \
           lines[delivered] != f"SWAY_WHEEL_DELIVERED stage={stage} surface={surface}":
            raise RuntimeError("wheel exact receipt")
        stationary_field = "wheel_segment_stationary" if negative else "stationary"
        match = re.fullmatch(rf"SWAY_WHEEL_ACCEPT stage={stage} shift=(-?\d+) motif=(\d+),(\d+),(\d+),(\d+) {stationary_field}=1",
                             lines[accepted])
        if not match:
            raise RuntimeError("wheel capture receipt")
        shift = int(match[1])
        if (stage == 0 and shift != 0) or (stage and not 1 <= shift * sign <= (160 if clipping else 64)):
            raise RuntimeError("wheel signed pixel shift")
        shifts.append(shift)
        interval = "\n".join(lines[sent:delivered])
        if "discarded " in interval:
            raise RuntimeError("wheel discarded closure")
        if stage:
            stationary = "\n".join(lines[boundaries[stage-1][2]+1:accepted])
            if not negative and re.search(r"wl_pointer#\d+\.(enter|leave|motion|button)\(", stationary):
                raise RuntimeError("wheel pointer not stationary")
            if negative:
                if re.search(r"wl_pointer#\d+\.(enter|leave)\(", stationary):
                    raise RuntimeError("negative target focus changed")
                targets = re.findall(rf"^SWAY_NEGATIVE_TARGET stage={stage} kind=(disabled|separator) bounds=(\d+),(\d+),(\d+),(\d+) point=(\d+),(\d+) surface=(\d+)$", log, re.M)
                if len(targets) != 1:
                    raise RuntimeError("negative unique captured target")
                target = targets[0]
                kind = "disabled" if stage == 1 else "separator"
                l, t, r, b, x, y, target_surface = map(int, target[1:])
                if target[0] != kind or target_surface != surface or not (0 <= l <= x <= r < 320 and 0 <= t <= y <= b < 240):
                    raise RuntimeError("negative captured target bounds")
                requests = re.findall(rf"zwlr_virtual_pointer_v1#\d+\.motion_absolute\({2800+stage*10}, (\d+), (\d+), 320, 240\)", log)
                if requests != [(str(x), str(y))]:
                    raise RuntimeError("negative actual target motion")
                buttons = list(re.finditer(r"wl_pointer#(\d+)\.button\(\d+, (\d+), (\d+), ([01])\)", interval))
                expected_buttons = [(pointer, 2801+stage*10, 272, 1), (pointer, 2802+stage*10, 272, 0)]
                if [tuple(map(int,m.groups())) for m in buttons] != expected_buttons:
                    raise RuntimeError("negative real press release")
                if len(re.findall(r"wl_pointer#\d+\.(axis_source|axis_discrete|axis)\(", stationary)) != 3:
                    raise RuntimeError("negative extra wheel event")
                all_buttons = re.findall(r"wl_pointer#(\d+)\.button\(\d+, (\d+), (\d+), ([01])\)", stationary)
                motions = re.findall(r"wl_pointer#(\d+)\.motion\((\d+), ([\d.]+), ([\d.]+)\)", stationary)
                if [tuple(map(int,v)) for v in all_buttons] != expected_buttons or len(motions) > 1:
                    raise RuntimeError("negative extra button or motion")
                if motions and (int(motions[0][0]) != pointer or int(motions[0][1]) != 2800+stage*10):
                    raise RuntimeError("negative unexpected motion identity")
                axes = list(re.finditer(r"wl_pointer#\d+\.axis_source\(", interval))
                if len(axes) != 1 or buttons[-1].end() >= axes[0].start():
                    raise RuntimeError("negative buttons must precede wheel sentinel")
                confirmed = [i for i,line in enumerate(lines) if line == f"SWAY_NEGATIVE_CONFIRMED stage= {stage} actions=0 pending=1 visible=1 current=1"]
                if len(confirmed) != 1 or confirmed[0] <= accepted or (stage == 1 and confirmed[0] >= boundaries[2][0]):
                    raise RuntimeError("negative result before downstream raster witness")
                before_press = "\n".join(lines[first[0]:sent]) + "\n" + interval[:buttons[0].start()]
                positions = re.findall(rf"wl_pointer#{pointer}\.(?:enter\(\d+, wl_surface#{surface},|motion\(\d+,) ([\d.]+), ([\d.]+)\)", before_press)
                if not positions or tuple(float(v)+o for v,o in zip(positions[-1], origin)) != (x,y):
                    raise RuntimeError("negative HOST coordinates disagree with captured target")
                following = interval[buttons[0].end():] + "\n" + "\n".join(lines[delivered:accepted])
                if re.search(r"wl_pointer#\d+\.(enter|leave|motion)\(", following):
                    raise RuntimeError("negative pointer moved after press")
                if re.search(r"wl_pointer#\d+\.button\(", "\n".join(lines[delivered:accepted])):
                    raise RuntimeError("negative late button")
                targets_observed.append({"stage":stage,"kind":kind,"bounds":[l,t,r,b],"point":[x,y]})
                interval = interval[axes[0].start():]
            events = re.findall(r"wl_pointer#(\d+)\.(axis_source|axis_discrete|axis|frame)\(([^)]*)\)", interval)
            timestamp = (2803+stage*10) if negative else (3000+stage) if clipping else (2600+stage)
            expected = {
                "axis_source": "0", "axis_discrete": f"0, {-sign*steps}",
                "axis": f"{timestamp}, 0, {-sign*steps*10:.8f}", "frame": ""
            }
            if len(events) != 4 or any(int(p) != pointer for p, _, _ in events):
                raise RuntimeError("wheel native event count/identity")
            actual = {kind: args for _, kind, args in events}
            # Wayland's debug fixed-point formatting may omit trailing zeroes.
            axis = actual.get("axis", "").split(", ")
            if len(axis) != 3 or axis[:2] != [str(timestamp), "0"] or float(axis[2]) != -sign*steps*10:
                raise RuntimeError("wheel native continuous axis")
            expected.pop("axis"); actual.pop("axis", None)
            if actual != expected or events[-1][1] != "frame":
                raise RuntimeError("wheel discrete/source/frame")
    if clipping and shifts != [0,-120,120]:
        raise RuntimeError("clipping exact displacement")
    if shifts[1] != -shifts[2]:
        raise RuntimeError("wheel reverse equality")
    if re.findall(r"^SWAY_ACTIONS count= *(\d+) destroyed= *(\d+) stale_rejected= *(\d+)$", log, re.M) != [("0", "258", "0")]:
        raise RuntimeError("wheel no-selection payload lifetime")
    return {"surface": surface, "pointer": pointer, "shifts": shifts,
            "native_wheel_frames": 2, "automatic_capture_stages": 3,
            "negative_targets": targets_observed, "negative_origin": origin,
            "scope": ("source-pinned top viewport clipping only" if clipping else
                      "one disabled and separator hit with downstream wheel witnesses" if negative else
                      "one native forward/reverse step; not all-item wheel coverage")}

def audit_negative_pixels(stage, targets):
    """Verify native hit point against the retained pre-input output pixels."""
    for target in targets:
        path = stage / f"capture-{9+target['stage']}.ppm"
        if path.stat().st_size != 230415:
            raise RuntimeError("negative capture size")
        raw = path.read_bytes()
        if not raw.startswith(b"P6\n320 240\n255\n"):
            raise RuntimeError("negative capture format")
        data = raw[15:]
        color = b"\x00\xff\xff" if target["stage"] == 1 else b"\x00\xff\x00"
        points = [(i % 320, i // 320) for i in range(320*240) if data[3*i:3*i+3] == color]
        if not points:
            raise RuntimeError("negative missing captured color")
        bounds = [min(x for x,y in points), min(y for x,y in points),
                  max(x for x,y in points), max(y for x,y in points)]
        if bounds != target["bounds"] or tuple(target["point"]) not in points:
            raise RuntimeError("negative hit is not actual captured target")
        if target["stage"] == 1 and not (len(points) >= 12 and 3 <= bounds[3]-bounds[1] <= 28):
            raise RuntimeError("negative unique disabled glyph")
        if target["stage"] == 2 and (bounds[1] != bounds[3] or len(points) != bounds[2]-bounds[0]+1):
            raise RuntimeError("negative complete separator line")
    return {"captured_targets": len(targets), "positive_color_hits": True}

def audit_clipping_pixels(stage, log, native, hit=False):
    references = re.findall(r"^SWAY_CLIP_REFERENCE popup=(\d+),(\d+),(\d+),(\d+) edge=(\d+) split=(\d+),(\d+),(\d+),(\d+) witness=(\d+),(\d+),(\d+),(\d+)$",log,re.M)
    if len(references)!=1:raise RuntimeError("unique clipping reference")
    px,py,pr,pb,edge,l,t,r,b,wl,wt,wr,wb=map(int,references[0])
    if not(0<=px<pr<320 and 0<=py<pb<240 and pr-px+1==240 and pb-py+1==192 and edge==py+4 and
           px+4<=l==wl<r==wr<pr-4 and py<=t-120<edge<=b-120 and edge+4<=wt-120<=wb-120<pb-4):
        raise RuntimeError("clipping pinned geometry")
    if list(native["negative_origin"]) != [px,py]:raise RuntimeError("clipping actual HOST origin")
    if re.findall(r"^SWAY_CLIP_SCALE stage= ([0123]) display=1/1 flat=1 back=0$",log,re.M)!=(["0","1","2","3"] if hit else ["0","1","2"]):
        raise RuntimeError("clipping unit noncompact scene")
    if re.search(r"\.(set_buffer_scale|set_buffer_transform|get_viewport|set_source|set_destination)\(",log):
        raise RuntimeError("clipping unsupported surface transformation")
    surface=native["surface"]
    # Three displays have independent numeric-ID namespaces. Allocation roles
    # are inferred from source-pinned disjoint sizes, NEVER an ID subset join.
    requests=re.findall(r"wl_shm_pool#\d+\.create_buffer\(([^)]*)\)",log)
    host_sizes=0
    if not requests:raise RuntimeError("clipping missing SHM allocation")
    for request in requests:
        match=re.fullmatch(r"new id wl_buffer#\d+, (-?\d+), (\d+), (\d+), (\d+), (\d+)",request)
        if not match:raise RuntimeError("clipping unknown SHM allocation")
        dimensions=tuple(map(int,match.groups()))
        if dimensions==(0,240,192,960,0):host_sizes+=1
        elif dimensions not in ((0,320,240,1280,0),(0,320,240,1280,1)):
            raise RuntimeError("clipping unsupported SHM layout")
    if not host_sizes or not re.search(rf"wl_surface#{surface}\.attach\(wl_buffer#\d+, 0, 0\)",log):
        raise RuntimeError("clipping positive source-qualified HOST allocation")
    def pixels(number):
        path=stage/f"capture-{number}.ppm"
        if path.stat().st_size!=230415:raise RuntimeError("clipping capture size")
        raw=path.read_bytes()
        if not raw.startswith(b"P6\n320 240\n255\n"):raise RuntimeError("clipping capture format")
        return raw[15:]
    app,base,now,reverse=(pixels(n) for n in (0,10,11,12))
    def color(data,x,y):return data[(y*320+x)*3:(y*320+x)*3+3]
    changed=[(i%320,i//320) for i in range(320*240) if app[3*i:3*i+3]!=base[3*i:3*i+3]]
    if [min(x for x,y in changed),min(y for x,y in changed),max(x for x,y in changed),max(y for x,y in changed)]!=[px,py,pr,pb]:
        raise RuntimeError("clipping captured popup bounds")
    matches=[]
    for dy in range(1,161):
        if wt-dy<edge+4:continue
        if all(color(base,x,y)==color(now,x,y-dy) for y in range(wt,wb+1) for x in range(l,r+1)):matches.append(dy)
    if matches!=[120]:raise RuntimeError("clipping unique contained motion motif")
    dark=lambda c:max(c)<32
    outside=inside=witness=0
    for y in range(t,b+1):
        for x in range(l,r+1):
            source=color(base,x,y);old=color(base,x,y-120);actual=color(now,x,y-120)
            if y-120<edge:
                if actual!=old:raise RuntimeError("clipping leaked outside viewport")
                if dark(source) and source!=old:outside+=1
            else:
                if actual!=source:raise RuntimeError("clipping inside projection mismatch")
                if dark(source):inside+=1
    witness=sum(dark(color(base,x,y)) for y in range(wt,wb+1) for x in range(l,r+1))
    if min(outside,inside)<4 or witness<12:raise RuntimeError("clipping vacuous ink")
    if any(color(base,x,y)!=color(now,x,y) for y in range(py,edge) for x in range(l,r+1)):
        raise RuntimeError("clipping padding changed")
    if hit:
        ql,qt,qr,qb=native['cue']
        if not(0<=ql<l<r<qr<320 and 0<=qt<t<=b<qb<240):raise RuntimeError("clipped hit identity contains complete split glyph")
        for x in range(ql,qr+1):
            if color(base,x,qt)!=b'\xff\x00\xff' or color(base,x,qb)!=b'\xff\x00\xff':raise RuntimeError("clipped hit closed identity cue")
        for y in range(qt,qb+1):
            if color(base,ql,y)!=b'\xff\x00\xff' or color(base,qr,y)!=b'\xff\x00\xff':raise RuntimeError("clipped hit closed identity cue")
        for number,distance in [(12,80),(13,120)]:
            image=pixels(number)
            matches=[dy for dy in range(1,161) if wt-dy>=edge+4 and all(color(base,x,y)==color(image,x,y-dy) for y in range(wt,wb+1) for x in range(l,r+1))]
            if matches!=[distance]:raise RuntimeError("clipped hit exact sentinel/reverse motif")
            for y in range(t,b+1):
                for x in range(l,r+1):
                    yy=y-distance;expected=color(base,x,yy if yy<edge else y)
                    if color(image,x,yy)!=expected:raise RuntimeError("clipped hit split reconstruction")
        for side,target in native['targets'].items():
            x,y=target['point'];sx,sy=target['source'];image=now if side=='outside' else pixels(13)
            if not(x==sx and sy-y==120 and l<=sx<=r and t<=sy<=b and dark(color(base,sx,sy)) and target['edge']==edge):raise RuntimeError("clipped hit positive reference ink")
            if side=='outside':
                if not(py<y<edge) or color(image,x,y)!=color(base,x,y) or color(image,x,y)==color(base,sx,sy):raise RuntimeError("clipped hit suppressed padding point")
            elif not(edge<=y<pb-4) or color(image,x,y)!=color(base,sx,sy):raise RuntimeError("clipped hit visible projected ink")
    elif base!=reverse:raise RuntimeError("clipping reverse")
    if app!=pixels(2):raise RuntimeError("clipping restoration")
    return {"popup":[px,py,pr,pb],"viewport_top":edge,"outside_dark":outside,"inside_dark":inside,
            "witness_dark":witness,"shift":-120,"scope":"top viewport boundary in source-pinned unit-scale flat scene"}

def audit_clipped_hit(stage, log):
    """Native top-padding rejection plus the same visible row's exact Action."""
    lines=log.splitlines()
    def one(pattern):
        found=list(re.finditer(pattern,log,re.M))
        if len(found)!=1:raise RuntimeError("clipped hit unique receipt")
        return found[0]
    identity=one(r"^SWAY_CLIPPED_IDENTITY expected=3 first=1 next=2$")
    cue=one(r"^SWAY_CLIPPED_CUE bounds=(\d+),(\d+),(\d+),(\d+) expected=3 closed=1 enclosed_ink=1$")
    boundaries=[]
    for n,shift in enumerate([0,-120,40,-40]):
        sent=one(rf"^SWAY_WHEEL_SENT stage={n} sign={0 if not n else 1 if n==2 else -1} surface=(\d+)$")
        if boundaries and int(sent[1])!=surface:raise RuntimeError("clipped hit changed stage surface")
        surface=int(sent[1])
        delivered=one(rf"^SWAY_WHEEL_DELIVERED stage={n} surface={surface}$")
        accepted=one(rf"^SWAY_WHEEL_ACCEPT stage={n} shift={shift} motif=\d+,\d+,\d+,\d+ wheel_segment_stationary=1$")
        confirmed=one(rf"^SWAY_CLIPPED_CONFIRMED stage= {n} attempts=0 effects=0 pending=1 visible=1 current=1$")
        if not(sent.start()<delivered.start()<accepted.start()<confirmed.start()):
            raise RuntimeError("clipped hit downstream order")
        if boundaries and boundaries[-1][3].end()>=sent.start():raise RuntimeError("clipped hit stage order")
        boundaries.append((sent,delivered,accepted,confirmed))
    if not(identity.end()<boundaries[0][0].start()<cue.start()<boundaries[0][2].start()):
        raise RuntimeError("clipped hit public identity before captured reference")
    initial=log[boundaries[0][0].start():boundaries[0][2].end()]
    enters=re.findall(r"wl_pointer#(\d+)\.enter\(\d+, wl_surface#(\d+), ([\d.]+), ([\d.]+)\)",initial)
    moves=re.findall(r"zwlr_virtual_pointer_v1#\d+\.motion_absolute\(3200, (\d+), (\d+), 320, 240\)",log)
    if len(enters)!=1 or len(moves)!=1 or int(enters[0][1])!=surface:raise RuntimeError("clipped hit initial native target")
    pointer=int(enters[0][0]);origin=tuple(float(a)-float(b) for a,b in zip(moves[0],enters[0][2:]))
    targets={}
    for side in ['outside','inside']:
        m=one(rf"^SWAY_CLIPPED_TARGET side={side} source=(\d+),(\d+) point=(\d+),(\d+) edge=(\d+) surface={surface}$")
        sx,sy,x,y,edge=map(int,m.groups());targets[side]={'source':[sx,sy],'point':[x,y],'edge':edge,'offset':m.start()}
        if sx!=x or sy-y!=120:raise RuntimeError("clipped hit source projection")
    sentinel=one(rf"^SWAY_CLIPPED_SENTINEL point=(\d+),(\d+) surface={surface}$")
    for n in range(1,4):
        start=boundaries[n-1][3].end();end=boundaries[n][2].start();interval=log[start:end]
        if re.search(r"wl_pointer#\d+\.(enter|leave)\(|discarded ",interval):raise RuntimeError("clipped hit changed native target")
        events=list(re.finditer(r"wl_pointer#(\d+)\.(motion|button|axis_source|axis_discrete|axis|frame)\(([^)]*)\)",interval))
        if any(int(m[1])!=pointer for m in events):raise RuntimeError("clipped hit pointer identity")
        axes=[m for m in events if m[2].startswith('axis')]
        timestamp=3224 if n==2 else 3200+n*10;discrete=3 if n==1 else -1 if n==2 else 1
        if len(axes)!=3 or {m[2] for m in axes}!={'axis_source','axis_discrete','axis'}:raise RuntimeError("clipped hit axis count")
        data={m[2]:m[3] for m in axes};axis=data['axis'].split(', ')
        if data['axis_source']!='0' or data['axis_discrete']!=f'0, {discrete}' or len(axis)!=3 or axis[:2]!=[str(timestamp),'0'] or float(axis[2])!=discrete*10:
            raise RuntimeError("clipped hit exact wheel")
        if not events or events[-1][2]!='frame':raise RuntimeError("clipped hit wheel frame")
        nonaxis=[m for m in events if m[2] in ['motion','button']]
        if n!=2:
            if nonaxis or len(events)!=4:raise RuntimeError("clipped hit stationary wheel")
        else:
            if [m[2] for m in nonaxis]!=['motion','button','button','motion'] or len(events)!=12:
                raise RuntimeError("clipped hit exact negative input sequence")
            if nonaxis[1][3].split(', ')[1:]!=['3221','272','1'] or nonaxis[2][3].split(', ')[1:]!=['3222','272','0']:
                raise RuntimeError("clipped hit negative press release")
            for m,time,point in [(nonaxis[0],3220,targets['outside']['point']),(nonaxis[3],3223,list(map(int,sentinel.groups())))]:
                a=m[3].split(', ')
                if len(a)!=3 or a[0]!=str(time) or tuple(float(v)+o for v,o in zip(a[1:],origin))!=tuple(point):
                    raise RuntimeError("clipped hit actual HOST local point")
                control=re.findall(rf"zwlr_virtual_pointer_v1#\d+\.motion_absolute\({time}, (\d+), (\d+), 320, 240\)",log)
                if control!=[tuple(map(str,point))]:raise RuntimeError("clipped hit requested point")
            if nonaxis[-1].end()>=axes[0].start():raise RuntimeError("clipped hit negative buttons before raster sentinel")
            if not(start<targets['outside']['offset']<sentinel.start()<boundaries[n][0].start()):raise RuntimeError("clipped hit negative request order")
    if not(boundaries[3][3].end()<targets['inside']['offset']):raise RuntimeError("clipped hit positive before negative confirmation")
    buttons=re.findall(rf"wl_pointer#{pointer}\.button\(\d+, (\d+), (\d+), ([01])\)",log)
    if buttons!=[('3221','272','1'),('3222','272','0'),('2501','272','1'),('2502','272','0')]:raise RuntimeError("clipped hit complete native button count")
    positive=log[targets['inside']['offset']:]
    presses=list(re.finditer(rf"wl_pointer#{pointer}\.button\(\d+, 2501, 272, 1\)",positive))
    motions=re.findall(rf"wl_pointer#{pointer}\.motion\(2500, ([\d.]+), ([\d.]+)\)",positive[:presses[0].start()] if presses else '')
    if len(motions)!=1 or tuple(float(v)+o for v,o in zip(motions[0],origin))!=tuple(targets['inside']['point']):raise RuntimeError("clipped hit actual positive location")
    releases=list(re.finditer(rf"wl_pointer#{pointer}\.button\(\d+, 2502, 272, 0\)",positive))
    if len(presses)!=1 or len(releases)!=1:raise RuntimeError("clipped hit positive native pair")
    sequence=re.findall(r"wl_pointer#(\d+)\.(enter|leave|motion|button|axis|axis_source|axis_discrete)\(([^)]*)\)",positive[:releases[0].end()])
    if len(sequence)!=3 or [x[1] for x in sequence]!=['motion','button','button'] or any(int(x[0])!=pointer for x in sequence):
        raise RuntimeError("clipped hit positive target superseded")
    requests=re.findall(r"zwlr_virtual_pointer_v1#\d+\.motion_absolute\(2500, (\d+), (\d+), 320, 240\)",positive)
    if requests!=[tuple(map(str,targets['inside']['point']))]:raise RuntimeError("clipped hit requested positive point")
    one(r"^SWAY_SCROLL_SELECTED expected= 3 observed= 3 count=1 hidden=1$")
    one(r"^SWAY_CLIPPED_FINAL attempts=1 effects=1 observed=3$")
    if re.findall(r"^SWAY_ACTIONS count= *(\d+) destroyed= *(\d+) stale_rejected= *(\d+)$",log,re.M)!=[('1','258','0')]:raise RuntimeError("clipped hit final lifecycle")
    native={'surface':surface,'pointer':pointer,'negative_origin':origin,'targets':targets,'cue':list(map(int,cue.groups()))}
    pixels=audit_clipping_pixels(stage,log,native,hit=True)
    return {**native,'pixels':pixels,'shifts':[0,-120,40,-40],'scope':'one top viewport boundary clipped/visible row hit routing'}

def audit_press_cancel(stage, log, *, late=False):
    """Post-retirement native routing, not live-hidden-widget release rejection."""
    lines=log.splitlines()
    def one(pattern):
        found=[(i,re.fullmatch(pattern,line)) for i,line in enumerate(lines) if re.fullmatch(pattern,line)]
        if len(found)!=1:raise RuntimeError("press unique receipt: "+pattern)
        return found[0]
    target,match=one(r"SWAY_PRESS_TARGET cue=(\d+),(\d+),(\d+),(\d+) point=(\d+),(\d+) surface=(\d+)")
    l,t,r,b,x,y,surface=map(int,match.groups())
    if not(0<l<x<r<320 and 0<t<y<b<240):raise RuntimeError("press captured target")
    stages=[]
    for n in range(3 if late else 4):
        sent,_=one(rf"SWAY_PRESS_SENT stage={n} surface={surface}")
        control,_=one(rf"SWAY_PRESS_CONTROL_DONE stage={n}")
        app,app_match=one(rf"SWAY_PRESS_APP_DONE stage={n} enters=(\d+) buttons=0")
        delivered,_=one(rf"SWAY_PRESS_DELIVERED stage={n} surface={surface}")
        if not(sent<control<app<delivered) or int(app_match[1])<1:raise RuntimeError("press delivery fence order")
        if stages and sent<=stages[-1][1]:raise RuntimeError("press stage order")
        stages.append((sent,delivered))
    enters=[(i,int(m[1])) for i,line in enumerate(lines) if (m:=re.fullmatch(r"SWAY_APP_POINTER_ENTER count=(\d+)",line))]
    if not enters or [n for i,n in enters]!=list(range(1,len(enters)+1)) or not(stages[0][0]<enters[0][0]<stages[0][1]):
        raise RuntimeError("press positive owned APP entry")
    baseline,_=one(r"SWAY_PRESS_APP_BASELINE enters=[1-9]\d* buttons=0")
    hover,hm=one(r"SWAY_PRESS_CAPTURE stage=1 yellow=0 ink=(\d+)")
    pressed,pm=one(r"SWAY_PRESS_CAPTURE stage=2 yellow=(\d+) ink=(\d+)")
    dismiss,_=one(r"SWAY_PRESS_DISMISS visible=0 attempts=0 effects=0")
    final,_=one(r"SWAY_PRESS_FINAL app_buttons= 0 attempts= 0 effects= 0")
    if not(stages[0][1]<baseline<target<stages[1][0]<stages[1][1]<hover<stages[2][0]<stages[2][1]<pressed<dismiss<final):
        raise RuntimeError("press processed raster before cancellation")
    if not late:
        retired,_=one(r"SWAY_PRESS_RETIRED role=1 target=1 attempts=0")
        restored,_=one(r"SWAY_PRESS_RESTORED before_release=1 popup_live=0")
        complete,_=one(r"SWAY_PRESS_RELEASE_COMPLETE app_buttons=0")
        if not(dismiss<retired<restored<stages[3][0]<stages[3][1]<complete<final):
            raise RuntimeError("press/cancel/retire/release causal order")
    else:
        quiet,qm=one(r"SWAY_PRESSED_QUIET work= *(\d+) handle= *(\d+) session=0 command=0")
        hold,holdm=one(rf"SWAY_PRESSED_HOLD surface={surface} epoch=(\d+) request=(\d+)")
        barrier,bm=one(r"SWAY_PRESSED_BARRIER pending=1 work= *(\d+)")
        prequeue,pqm=one(r"SWAY_PRESSED_PREQUEUE ready=0 hidden=1 native=1 work= *(\d+)")
        dispatch_begin,_=one(rf"SWAY_PRESSED_DISPATCH_BEGIN surface={surface}")
        dispatch_end,_=one(rf"SWAY_PRESSED_DISPATCH_END surface={surface}")
        admitted,am=one(r"SWAY_PRESSED_ENQUEUED ready=1 hidden=1 native=1 work= *(\d+)")
        consumed,cm=one(r"SWAY_PRESSED_CONSUMED count= *(\d+) ready=0 hidden=1 native=1 attempts=0 effects=0 work= *(\d+)")
        hidden,hdm=one(r"SWAY_PRESSED_DRAIN name=hidden count= *(\d+) ready=0 work= *(\d+)")
        drained,rdm=one(r"SWAY_PRESSED_DRAIN name=release count= *(\d+) ready=0 work= *(\d+)")
        if not(pressed<quiet<hold<barrier<dismiss<hidden<prequeue<dispatch_begin<dispatch_end<admitted<drained<consumed<final):
            raise RuntimeError("held pressed release causal order")
        work=int(qm[1])
        if not work or not int(qm[2]) or not all(int(v)>0 for v in holdm.groups()):
            raise RuntimeError("retained original target identity")
        if [int(bm[1]),int(pqm[1]),int(am[1]),int(cm[2]),int(hdm[2]),int(rdm[2])]!=[work]*6:
            raise RuntimeError("HOST work ran during held release")
        if not(0<=int(hdm[1])<=512 and 1<=int(cm[1])==int(rdm[1])<=512):
            raise RuntimeError("nonvacuous bounded Session delivery")
        works=[(i,int(m[1])) for i,line in enumerate(lines) if (m:=re.fullmatch(r"SWAY_PRESSED_WORK count= *(\d+)",line))]
        quiesces=[(i,int(m[1]),int(m[2])) for i,line in enumerate(lines) if (m:=re.fullmatch(r"SWAY_PRESSED_DRAIN name=quiesce count= *(\d+) ready=0 work= *(\d+)",line))]
        initial,im=one(r"SWAY_PRESSED_DRAIN name=initial count= *(\d+) ready=0 work= *\d+")
        if not 0<=int(im[1])<=512:raise RuntimeError("initial Session drain bound")
        if not(1<=len(works)==len(quiesces)<=64 and pressed<initial<works[0][0] and quiesces[-1][0]<quiet and works[-1][1]==work):
            raise RuntimeError("mandatory pre-request work flush")
        for (wi,wc),(qi,qc,qw) in zip(works,quiesces):
            if not(wi<qi<quiet and wc==qw and 0<=qc<=512):raise RuntimeError("quiescence flush/empty order")
        if "FAIL" in log or re.search(r"Guiyom[^\n]*(?:failed|failure|error)",log,re.I):
            raise RuntimeError("sticky runtime diagnostic in admission proof")
    if int(hm[1])<12 or int(pm[1])<100 or int(pm[2])<12:raise RuntimeError("press positive raster receipt")
    if "SWAY_APP_POINTER_BUTTON" in log:raise RuntimeError("orphan APP button")
    entered=re.findall(rf"wl_pointer#(\d+)\.enter\(\d+, wl_surface#{surface}, ([\d.]+), ([\d.]+)\)","\n".join(lines[stages[1][0]:stages[1][1]]))
    if len(entered)!=1:raise RuntimeError("press actual HOST enter")
    pointer,local_x,local_y=entered[0];origin=[x-float(local_x),y-float(local_y)]
    for line in lines[hover:dismiss]:
        if re.search(rf"wl_pointer#{pointer}\.(enter|leave|motion)\(",line):
            raise RuntimeError("pressed target moved or lost focus")
    premature=re.findall(rf"wl_pointer#{pointer}\.button\(\d+, (\d+), (\d+), ([01])\)","\n".join(lines[hover:dismiss]))
    if premature!=[("3102","272","1")]:raise RuntimeError("pressed interval exact native button")
    before_hover="\n".join(lines[stages[1][0]:hover])
    if re.search(rf"wl_pointer#{pointer}\.(leave|button)\(",before_hover):raise RuntimeError("hover lost live target")
    motion=re.findall(rf"wl_pointer#{pointer}\.motion\((\d+), ([\d.]+), ([\d.]+)\)",before_hover)
    if len(motion)>1 or (motion and (motion[0][0]!="3101" or [float(v) for v in motion[0][1:]]!=[float(local_x),float(local_y)])):
        raise RuntimeError("unexpected hover motion")
    button=re.findall(r"wl_pointer#(\d+)\.button\(\d+, (\d+), (\d+), ([01])\)","\n".join(lines[stages[2][0]:stages[2][1]]))
    if button!=[(pointer,"3102","272","1")]:raise RuntimeError("press native button before raster")
    host_buttons=re.findall(rf"wl_pointer#{pointer}\.button\(\d+, (\d+), (\d+), ([01])\)",log)
    if late:
        if host_buttons!=[("3102","272","1"),("3104","272","0")]:
            raise RuntimeError("original held release must reach HOST exactly once")
    elif host_buttons not in ([("3102","272","1")],[("3102","272","1"),("3103","272","0")]):
        raise RuntimeError("press unexpected HOST button")
    release_time="3104" if late else "3103"
    outgoing=re.findall(r"zwlr_virtual_pointer_v1#\d+\.button\((\d+), (\d+), ([01])\)",log)
    if outgoing!=[("3102","272","1"),(release_time,"272","0")]:raise RuntimeError("press exact native button pair")
    releases=[i for i,line in enumerate(lines) if re.search(r"zwlr_virtual_pointer_v1#\d+\.button\("+release_time+r", 272, 0\)",line)]
    detached=[i for i,line in enumerate(lines) if re.search(rf"wl_surface#{surface}\.attach\(nil, 0, 0\)",line)]
    destroyed=[i for i,line in enumerate(lines) if re.search(rf"wl_surface#{surface}\.destroy\(\)",line)]
    if len(releases)!=1 or len(detached)!=1 or len(destroyed)!=1:raise RuntimeError("one native release and retirement")
    if late:
        if not(hold<releases[0]<barrier and consumed<detached[0]<destroyed[0]<final):
            raise RuntimeError("held release consumed before native retirement")
        callbacks=[]
        for line in lines[dispatch_begin+1:dispatch_end]:
            # Outgoing requests are not incoming callback evidence.
            if "->" in line:continue
            event=re.search(r"(\w+)#(\d+)\.(\w+)\((.*)\)",line)
            if not event:continue
            interface,identity,method,args=event.groups()
            if (interface,method)==("wl_pointer","button"):
                if identity!=pointer or not re.fullmatch(r"\d+, 3104, 272, 0",args):raise RuntimeError("held release callback identity")
                callbacks.append("release")
            elif (interface,method)==("wl_pointer","frame"):
                if identity!=pointer or args:raise RuntimeError("held frame identity")
                callbacks.append("frame")
            elif (interface,method) not in (("wl_buffer","release"),("wl_display","delete_id")):
                raise RuntimeError("unexpected incoming callback during exclusive release")
        if callbacks!=["release","frame"]:raise RuntimeError("exclusive original release/frame callbacks")
        held_interval="\n".join(lines[hold:consumed])
        if re.search(rf"wl_surface#{surface}\.(attach|commit|set_buffer_scale|set_buffer_transform)\(",held_interval) or re.search(r"zwp_input_popup_surface_v2#\d+\.destroy\(",held_interval):
            raise RuntimeError("native target changed during held completion")
        # Stationary retained target survives from processed press through completion.
        if re.search(rf"wl_pointer#{pointer}\.(enter|leave|motion|axis|axis_source|axis_stop|axis_discrete)\(",
                     "\n".join(lines[pressed:consumed])):
            raise RuntimeError("held target changed before completion")
    elif not(restored<releases[0]<stages[3][0] and dismiss<detached[0]<destroyed[0]<retired<releases[0]):
        raise RuntimeError("actual popup detach/destroy must precede native release")
    motions=re.findall(r"zwlr_virtual_pointer_v1#\d+\.motion_absolute\((\d+), (\d+), (\d+), 320, 240\)",log)
    if motions!=[("3100","300","220"),("3101",str(x),str(y))]:raise RuntimeError("press intended pointer route")
    if re.findall(r"^SWAY_ACTIONS count= *(\d+) destroyed= *(\d+) stale_rejected= *(\d+)$",log,re.M)!=[("0","258","0")]:raise RuntimeError("press final Action lifetime")
    def pixels(n):
        p=stage/f"capture-{n}.ppm"
        if p.stat().st_size!=230415:raise RuntimeError("press capture size")
        raw=p.read_bytes()
        if not raw.startswith(b"P6\n320 240\n255\n"):raise RuntimeError("press capture format")
        return raw[15:]
    app,before,down,restore,after=(pixels(n) for n in (0,10,11,2 if late else 12,2))
    if app!=restore or app!=after or before==down:raise RuntimeError("press restoration or appearance")
    def color(data,xx,yy):return data[(yy*320+xx)*3:(yy*320+xx)*3+3]
    changed=[(i%320,i//320) for i in range(320*240) if app[3*i:3*i+3]!=before[3*i:3*i+3]]
    px,py,pr,pb=min(xx for xx,yy in changed),min(yy for xx,yy in changed),max(xx for xx,yy in changed),max(yy for xx,yy in changed)
    if origin!=[px,py] or (pr-px+1,pb-py+1)!=(240,192):raise RuntimeError("press pixel/HOST origin")
    # Pointer press deliberately hides the keyboard focus indicator.
    for data in (before,):
        if any(color(data,xx,yy)!=b"\xff\x00\xff" for yy in range(t,b+1) for xx in range(l,r+1) if xx in (l,r) or yy in (t,b)):
            raise RuntimeError("press closed captured cue")
    region=[(xx,yy) for yy in range(t+3,b-2) for xx in range(l+3,r-2)]
    down_changed=[(i%320,i//320) for i in range(320*240) if app[3*i:3*i+3]!=down[3*i:3*i+3]]
    if not down_changed or (min(xx for xx,yy in down_changed),min(yy for xx,yy in down_changed),
                            max(xx for xx,yy in down_changed),max(yy for xx,yy in down_changed))!=(px,py,pr,pb):
        raise RuntimeError("pressed popup moved")
    # White-to-yellow public background keeps red/green glyph coverage exactly;
    # blue becomes zero. This proves the same retained row, not arbitrary color.
    if any(color(down,xx,yy)!=color(before,xx,yy)[:2]+b"\x00" for xx,yy in region):
        raise RuntimeError("pressed retained row motif changed")
    yellow=sum(color(down,xx,yy)==b"\xff\xff\x00" for xx,yy in region)
    ink=sum(max(color(down,xx,yy))<32 for xx,yy in region)
    before_white=sum(color(before,xx,yy)==b"\xff\xff\xff" for xx,yy in region)
    if before_white<100:raise RuntimeError("hover positive white background")
    before_ink=sum(max(color(before,xx,yy))<32 for xx,yy in region)
    if (int(hm[1]),int(pm[1]),int(pm[2]))!=(before_ink,yellow,ink):raise RuntimeError("press raster counts disagree")
    if any(color(before,xx,yy)==b"\xff\xff\x00" for xx,yy in region) or yellow<100 or ink<12:
        raise RuntimeError("press exclusive positive yellow and ink")
    return {"surface":surface,"pointer":int(pointer),"cue":[l,t,r,b],"hit":[x,y],"yellow":yellow,"ink":ink,"hover_white":before_white,
            "app_buttons":0,"callback_attempts":0,"scope":("source-qualified admitted held release consumed while hidden native target retained" if late else "native virtual release after popup retirement; not B4b live hidden release")}

def phase_deadline(execution_deadline, seconds):
    now = time.monotonic()
    if execution_deadline is not None and execution_deadline <= now:
        raise RuntimeError("owned execution deadline exhausted")
    return min(now + seconds, execution_deadline) if execution_deadline is not None else now + seconds


def metadata_hash(path, deadline):
    phase_deadline(deadline, 5)
    before = path.stat()
    if not stat.S_ISREG(before.st_mode) or not 0 <= before.st_size <= 256 * 1024 * 1024:
        raise RuntimeError("metadata file size/type bound")
    identity = lambda value: (value.st_dev, value.st_ino, value.st_size, value.st_mtime_ns)
    digest = hashlib.sha256()
    size = 0
    with path.open("rb") as stream:
        if identity(os.fstat(stream.fileno())) != identity(before):
            raise RuntimeError("metadata file identity changed")
        while True:
            phase_deadline(deadline, 5)
            data = stream.read(min(1024 * 1024, before.st_size - size + 1))
            if not data:
                break
            size += len(data)
            if size > before.st_size:
                raise RuntimeError("metadata file grew")
            digest.update(data)
        if size != before.st_size or identity(os.fstat(stream.fileno())) != identity(before):
            raise RuntimeError("metadata file changed")
    if identity(path.stat()) != identity(before):
        raise RuntimeError("metadata file identity changed")
    return digest.hexdigest()


def metadata_query(argv, deadline, cwd=None):
    limit = phase_deadline(deadline, 5)
    remaining = limit - time.monotonic()
    if remaining <= 0:
        raise RuntimeError("metadata query deadline")
    try:
        return subprocess.check_output(argv, cwd=cwd, text=True, timeout=remaining).strip()
    except subprocess.TimeoutExpired as error:
        raise RuntimeError("metadata query deadline") from error


def compositor_exit_accepted(mode, result):
    if result.get("sway_exit") == 0:
        return True
    return (mode == "compositor-loss" and result.get("loss_injected") is True
            and result.get("sway_exit") == -int(signal.SIGTERM)
            and result.get("loss_signal") == int(signal.SIGTERM)
            and result.get("loss_pid") == result.get("sway_pid")
            and result.get("loss_pgid") == result.get("sway_pid"))


def main(execution_deadline=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("consumer", type=Path)
    parser.add_argument("--mode", choices=("capture-cancel", "pointer-select", "live-deactivate", "compositor-loss", "late-input", "buffer-retirement", "scroll-select", "scroll-wheel", "scroll-negative", "scroll-clipping", "clipped-hit", "press-cancel", "press-late"), default="capture-cancel")
    parser.add_argument("--item", type=int)
    args = parser.parse_args()
    if args.mode == "scroll-select":
        if args.item not in range(1, 257):
            parser.error("scroll-select requires --item in 1..256")
    elif args.item is not None:
        parser.error("--item is only valid for scroll-select")
    root = Path(__file__).resolve().parents[3]
    temporary = (root / "build/tmp").resolve(strict=True)
    consumer = args.consumer.resolve(strict=True)
    if not consumer.is_relative_to(temporary) or not os.access(consumer, os.X_OK):
        parser.error("consumer must be an executable below this repository build/tmp")
    os.umask(0o077)
    stage = Path(tempfile.mkdtemp(prefix="sway-run-", dir=temporary))
    runtime = stage / "runtime"
    runtime.mkdir(mode=0o700)
    config = stage / "config"
    output_mode = "320x240" if args.mode in ("scroll-select", "scroll-wheel", "scroll-negative", "scroll-clipping", "clipped-hit", "press-cancel", "press-late") else "1280x720"
    config.write_text("xwayland disable\noutput * mode " + output_mode + "\nseat seat0 fallback true\n"
                      "default_border none\ndefault_floating_border none\nfocus_follows_mouse no\n")
    environment = {
        "PATH": "/usr/bin:/bin", "HOME": str(runtime),
        "XDG_RUNTIME_DIR": str(runtime), "XDG_CONFIG_HOME": str(runtime / "config"),
        "TMPDIR": str(stage), "TMP": str(stage), "TEMP": str(stage),
        "WLR_BACKENDS": "headless", "WLR_RENDERER": "pixman", "WLR_HEADLESS_OUTPUTS": "1",
        "LANG": "C.UTF-8", "PYTHONDONTWRITEBYTECODE": "1",
    }
    result = {
        "consumer": str(consumer),
        "stage": str(stage), "environment": environment, "scope": "headless real-Sway " + args.mode, "mode": args.mode,
        "started_monotonic": time.monotonic(),
    }
    sway = client = None
    success = False
    print("SWAY_ARTIFACTS", stage, flush=True)
    try:
        metadata_deadline = phase_deadline(execution_deadline, 10)
        result.update({
            "head": metadata_query(["git", "rev-parse", "HEAD"], metadata_deadline, root),
            "consumer_sha256": metadata_hash(consumer, metadata_deadline),
            "sway_version": metadata_query(["/usr/bin/sway", "--version"], metadata_deadline),
            "source_status": metadata_query(["git", "status", "--porcelain=v1", "--untracked-files=all"],
                                            metadata_deadline, root),
            "harness_sha256": metadata_hash(Path(__file__), metadata_deadline),
            "fixture_hashes": {p.name: metadata_hash(p, metadata_deadline)
                               for p in sorted(Path(__file__).parent.iterdir()) if p.is_file()},
            "sdk_build_receipt_sha256": metadata_hash(consumer.parent.parent / "build-receipt.json",
                                                     metadata_deadline),
        })
        with (stage / "sway.log").open("xb") as compositor_log, (stage / "consumer.log").open("xb") as client_log:
            deadline = phase_deadline(execution_deadline, 12)
            sway = subprocess.Popen(["/usr/bin/sway", "-d", "-c", str(config)], env=environment,
                                    stdin=subprocess.DEVNULL, stdout=compositor_log, stderr=subprocess.STDOUT,
                                    start_new_session=True)
            result["sway_pid"] = sway.pid
            while True:
                sockets = [p for p in runtime.glob("wayland-*") if stat.S_ISSOCK(p.stat().st_mode)]
                if len(sockets) == 1:
                    socket = sockets[0]
                    break
                if sway.poll() is not None or time.monotonic() >= deadline:
                    raise RuntimeError("owned compositor socket was not established")
                time.sleep(0.02)
            if len(str(socket).encode()) >= 104:
                raise RuntimeError("private UNIX socket path too long")
            result["socket"] = str(socket)
            if args.mode in ("buffer-retirement", "scroll-select", "scroll-wheel", "scroll-negative", "scroll-clipping", "clipped-hit", "press-cancel", "press-late"):
                result["source_objects"] = pin_source_objects(sway)
            client_environment = dict(environment, WAYLAND_DEBUG="client")
            result["consumer_environment_delta"] = {"WAYLAND_DEBUG": "client"}
            consumer_command = [str(consumer), str(socket), str(stage), args.mode]
            if args.mode == "scroll-select":
                consumer_command.append(str(args.item))
                result["expected_id"] = args.item
            deadline = phase_deadline(execution_deadline, 90)
            client = subprocess.Popen(consumer_command, env=client_environment,
                                      stdin=subprocess.DEVNULL, stdout=client_log, stderr=subprocess.STDOUT,
                                      start_new_session=True)
            result["consumer_pid"] = client.pid
            while client.poll() is None:
                if args.mode == "compositor-loss" and not result.get("loss_injected") and loss_ready(stage):
                    result.update(inject_owned_loss(sway, stage))
                if sway.poll() is not None and not result.get("loss_injected"):
                    raise RuntimeError("owned compositor exited without authorized loss injection")
                if time.monotonic() >= deadline:
                    raise RuntimeError("bounded consumer deadline")
                if any((stage / name).stat().st_size > 16 * 1024 * 1024 for name in ("sway.log", "consumer.log")):
                    raise RuntimeError("bounded log size exceeded")
                time.sleep(0.02)
            result["consumer_exit"] = client.returncode
            if any((stage / name).stat().st_size > 16 * 1024 * 1024 for name in ("sway.log", "consumer.log")):
                raise RuntimeError("bounded terminal log size exceeded")
            log = (stage / "consumer.log").read_text(errors="replace")
            marker = {
                "capture-cancel": "PASS sway-public-host capture-cancel default",
                "pointer-select": "PASS sway-public-host pointer-select-focus default",
                "live-deactivate": "PASS sway-public-host live-deactivate default",
                "compositor-loss": "PASS sway-public-host compositor-loss default",
                "late-input": "PASS sway-public-host late-input default",
                "buffer-retirement": "PASS sway-public-host buffer-retirement default",
                "scroll-select": "PASS sway-public-host scroll-select default",
                "scroll-wheel": "PASS sway-public-host scroll-wheel default",
                "scroll-negative": "PASS sway-public-host scroll-negative default",
                "scroll-clipping": "PASS sway-public-host scroll-clipping default",
                "clipped-hit": "PASS sway-public-host clipped-hit default",
                "press-cancel": "PASS sway-public-host press-cancel default",
                "press-late": "PASS sway-public-host press-late default",
            }[args.mode]
            success = client.returncode == 0 and marker in log
            if not success:
                failures = [line[:1024] for line in log.splitlines() if line.startswith("FAIL ")]
                result["consumer_failure"] = failures[0] if failures else "missing success marker/nonzero exit"
                raise RuntimeError("consumer failed: " + result["consumer_failure"])
            if args.mode == "compositor-loss":
                result["post_stop_outgoing_requests"] = post_stop_requests(log)
                success = (success and result.get("loss_injected", False) and sway.poll() is not None
                           and result["post_stop_outgoing_requests"] == 0)
            if args.mode == "late-input":
                result["late_input_audit"] = audit_late_input(log)
            if args.mode == "buffer-retirement":
                verify_source_objects(result["source_objects"], sway)
                result["buffer_retirement_audit"] = audit_buffer_retirement(
                    log, (stage / "sway.log").read_text(errors="replace"), result["source_objects"])
            if args.mode in ("press-cancel", "press-late"):
                verify_source_objects(result["source_objects"], sway)
                result["press_cancel_audit"] = audit_press_cancel(stage, log, late=args.mode=="press-late")
            if args.mode == "clipped-hit":
                verify_source_objects(result["source_objects"], sway)
                result["clipped_hit_audit"] = audit_clipped_hit(stage, log)
            if args.mode == "scroll-select":
                verify_source_objects(result["source_objects"], sway)
                result["scroll_selection_audit"] = audit_scroll_selection(log, args.item)
            if args.mode in ("scroll-wheel", "scroll-negative", "scroll-clipping"):
                verify_source_objects(result["source_objects"], sway)
                result["scroll_wheel_audit"] = audit_scroll_wheel(log, negative=args.mode == "scroll-negative", clipping=args.mode == "scroll-clipping")
                if args.mode == "scroll-clipping":
                    result["clipping_audit"] = audit_clipping_pixels(stage, log, result["scroll_wheel_audit"])
                if args.mode == "scroll-negative":
                    result["negative_pixel_audit"] = audit_negative_pixels(stage, result["scroll_wheel_audit"]["negative_targets"])
            if not success:
                raise RuntimeError("consumer failed; inspect preserved log")
    except Exception as error:
        success = False  # A later audit/receipt failure cannot preserve consumer PASS.
        result["error"] = str(error)
    finally:
        for name, process in (("consumer", client), ("sway", sway)):
            try:
                result[name + "_group_settled"] = settle(process)
            except Exception as error:
                result[name + "_group_settled"] = False
                result[name + "_cleanup_error"] = str(error)
            result[name + "_exit"] = None if process is None else process.returncode
        result["elapsed_seconds"] = time.monotonic() - result["started_monotonic"]
        if success and not compositor_exit_accepted(args.mode, result):
            success = False
            result["error"] = "unexpected compositor exit during settlement"
        result["passed"] = success and result["consumer_group_settled"] and result["sway_group_settled"]
        (stage / "result.json").write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps(result, sort_keys=True), flush=True)
    return 0 if result["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
