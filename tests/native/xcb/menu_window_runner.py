#!/usr/bin/env python3
"""Owned-Xvfb/XTEST acceptance; never connects to the caller's display."""
import ctypes as C
import ctypes.util
import json
import html
import hashlib
import zlib
from collections import Counter
import os
import pathlib
import secrets
import shutil
import struct
import subprocess
import sys
import tempfile
import time

# Keep test-generated files out of the source tree.
sys.dont_write_bytecode = True

from xcb_server_loss_runner import (ProbeOutput, await_socket, require,
                                    reserve_display, stop_owned)

U = C.c_ulong
I = C.c_int
P = C.c_void_p

class Attributes(C.Structure):
    _fields_ = [(n, I) for n in ("x", "y", "width", "height", "border", "depth")] + [
        ("visual", P), ("root", U), ("klass", I), ("bit_gravity", I),
        ("win_gravity", I), ("backing_store", I), ("backing_planes", U),
        ("backing_pixel", U), ("save_under", I), ("colormap", U),
        ("map_installed", I), ("map_state", I), ("all_events", C.c_long),
        ("your_events", C.c_long), ("do_not_propagate", C.c_long),
        ("override_redirect", I), ("screen", P)]

def api(lib, name, result, *args):
    fn = getattr(lib, name)
    fn.restype, fn.argtypes = result, list(args)
    return fn

class ManagedWM:
    """Only the owned xfwm4/private-bus lifecycle shared by XCB menu probes."""
    def __init__(self):
        self.wm = self.xfconf = self.bus = None

    def children(self):
        return (self.wm, self.xfconf, self.bus)

    def alive(self):
        return all(p is not None and p.poll() is None for p in self.children())

    def stop(self, settle):
        for label, child in zip(("window manager", "xfconf process", "private bus"),
                                self.children()):
            settle(label, lambda child=child: stop_owned(child))

    def start(self, workspace, env, xlib, connection, result, files):
        require(all(p is None for p in self.children()), "WM fixture already started")
        def installed(name, candidates=()):
            paths = ([shutil.which(name)] if shutil.which(name) else []) + list(candidates)
            for path in paths:
                if pathlib.Path(path).is_file() and os.access(path, os.X_OK):
                    return str(pathlib.Path(path).resolve())
            raise RuntimeError("Installed executable required: " + name)
        display = env["DISPLAY"]
        screen_root = api(xlib, "XDefaultRootWindow", U, P)(connection)
        intern = api(xlib, "XInternAtom", U, P, C.c_char_p, I)
        free = api(xlib, "XFree", I, P)
        workarea = intern(connection, b"_NET_WORKAREA", 0)
        # No activation directories: the bus cannot launch unowned services.
        address = "unix:path=" + str(pathlib.Path(env["XDG_RUNTIME_DIR"]) / "bus")
        config = workspace / "bus.conf"
        config.write_text('<busconfig><type>session</type><listen>' +
            html.escape(address) + '</listen><auth>EXTERNAL</auth>' +
            '<policy user="' + str(os.geteuid()) + '">' +
            '<allow own="*"/><allow send_destination="*"/>' +
            '<allow receive_sender="*"/></policy></busconfig>')
        def launch(name, args):
            log = (workspace / (name + ".log")).open("wb")
            files.append(log)
            return subprocess.Popen(args, env=env, stdout=log, stderr=subprocess.STDOUT)
        self.bus = launch("bus", [installed("dbus-daemon"), "--nofork",
                            "--config-file=" + str(config)])
        deadline = time.monotonic() + 5
        while not (pathlib.Path(env["XDG_RUNTIME_DIR"]) / "bus").exists():
            require(self.bus.poll() is None and time.monotonic() < deadline,
                    "Private bus startup failed")
            time.sleep(0.005)
        env["DBUS_SESSION_BUS_ADDRESS"] = address
        self.xfconf = launch("xfconf", [installed("xfconfd", (
            "/usr/local/lib/xfce4/xfconf/xfconfd",
            "/usr/lib/x86_64-linux-gnu/xfce4/xfconf/xfconfd",
            "/usr/lib/xfce4/xfconf/xfconfd", "/usr/libexec/xfconfd"))])
        self.wm = launch("wm", [installed("xfwm4"), "--compositor=off",
                           "--sm-client-disable", "--display=" + display])
        selection = api(xlib, "XGetSelectionOwner", U, P, U)
        manager = intern(connection, b"WM_S0", 0)
        deadline = time.monotonic() + 8
        while not selection(connection, manager):
            require(self.wm.poll() is None and self.xfconf.poll() is None and
                    self.bus.poll() is None and time.monotonic() < deadline,
                    "Private window manager startup failed")
            time.sleep(0.005)
        get_property = api(xlib, "XGetWindowProperty", I, P, U, U,
            C.c_long, C.c_long, I, U, C.POINTER(U), C.POINTER(I),
            C.POINTER(U), C.POINTER(U), C.POINTER(P))
        def property32(window, atom, expected_type):
            actual, fmt, count, after, data = U(), I(), U(), U(), P()
            try:
                require(get_property(connection, window, atom, 0, 64, 0,
                    expected_type, C.byref(actual), C.byref(fmt), C.byref(count),
                    C.byref(after), C.byref(data)) == 0, "WM property read failed")
                if not actual.value: return []
                require(actual.value == expected_type and fmt.value == 32 and
                        count.value <= 64 and after.value == 0,
                        "Malformed or oversized WM property")
                return [C.cast(data, C.POINTER(U))[i] for i in range(count.value)]
            finally:
                if data.value: free(data)
        support = intern(connection, b"_NET_SUPPORTING_WM_CHECK", 0)
        deadline = time.monotonic() + 8
        while True:
            check = property32(screen_root, support, 33)
            area = property32(screen_root, workarea, 6)
            if len(check) == 1 and property32(check[0], support, 33) == check and len(area) >= 4:
                require(area[2] > 0 and area[3] > 0, "Empty WM workarea")
                break
            require(all(p.poll() is None for p in self.children()) and
                    time.monotonic() < deadline, "WM metadata readiness failed")
            time.sleep(0.005)
        result["wm_selection_owner"] = int(selection(connection, manager))
        result["wm_support_window"] = check[0]
        result["wm_workarea"] = area


def save_pixel_png(path, pixels, width, height):
    def chunk(kind, data):
        return (struct.pack(">I", len(data)) + kind + data +
                struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff))
    rows = []
    for y in range(height):
        rows.append(bytes([0]) + bytes(v for pixel in pixels[y * width:(y + 1) * width]
                                      for v in ((pixel >> 16) & 255,
                                                (pixel >> 8) & 255, pixel & 255)))
    path.write_bytes(bytes([137, 80, 78, 71, 13, 10, 26, 10]) +
                     chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)) +
                     chunk(b"IDAT", zlib.compress(b"".join(rows))) + chunk(b"IEND", b""))

def main():
    glyph_modes = {"--glyph-scroll-1", "--glyph-scroll-2",
                   "--glyph-reference-1", "--glyph-reference-2"}
    options = sys.argv[2:]
    reference_options = [v for v in options if v.startswith("--reference-width=")]
    require(len(sys.argv) >= 2 and len(set(options)) == len(options) and
            all(v in {"--fail-after-press", "--wm", "--fail-wm-after-ready",
                      "--hierarchy", "--measured", "--scroll", "--compact", "--compact-2"} | glyph_modes or
                v.startswith("--reference-width=") for v in options),
            "Invalid native menu probe options")
    selected_glyph_modes = [v for v in options if v in glyph_modes]
    require(len(selected_glyph_modes) <= 1 and len(reference_options) <= 1,
            "Glyph mode/reference width must be unique")
    glyph_mode = selected_glyph_modes[0] if selected_glyph_modes else None
    glyphs = glyph_mode is not None
    glyph_reference = glyphs and "reference" in glyph_mode
    glyph_scale = int(glyph_mode[-1]) if glyphs else None
    require(bool(reference_options) == bool(glyph_reference),
            "Reference width required only for glyph reference")
    reference_width = int(reference_options[0].split("=")[1]) if reference_options else None
    require(reference_width is None or 20 <= reference_width <= 600,
            "Reference width exceeds bound")
    require(not glyphs or set(options) <= {glyph_mode} | set(reference_options),
            "Glyph sampling is separate from interactive/failure modes")
    hierarchical = "--hierarchy" in sys.argv[2:]
    measured = "--measured" in sys.argv[2:]
    compact_options = [v for v in options if v in {"--compact", "--compact-2"}]
    require(len(compact_options)<=1, "Compact scale mode must be unique")
    compact = bool(compact_options)
    compact_scale = 2 if "--compact-2" in options else 1
    scrolling = "--scroll" in sys.argv[2:] or (glyphs and not glyph_reference)
    require(sum((hierarchical, measured, scrolling, compact)) <= 1, "Menu probe modes are exclusive")
    scrolling = scrolling or compact
    fail_after_press = "--fail-after-press" in sys.argv[2:]
    with_wm = "--wm" in sys.argv[2:]
    fail_wm = "--fail-wm-after-ready" in sys.argv[2:]
    require(not fail_wm or (with_wm and not fail_after_press), "Invalid WM failure mode")
    executable = pathlib.Path(sys.argv[1]).resolve(strict=True)
    root = pathlib.Path(__file__).resolve().parents[3]
    require(executable.is_file() and executable.is_relative_to(root / "build"),
            "Probe must be an existing Guiyom build artifact")
    xlib_name, xtst_name = ctypes.util.find_library("X11"), ctypes.util.find_library("Xtst")
    require(xlib_name and xtst_name, "Installed X11 and XTEST libraries required")
    xlib, xtst = C.CDLL(xlib_name), C.CDLL(xtst_name)
    open_display = api(xlib, "XOpenDisplay", P, C.c_char_p)
    close_display = api(xlib, "XCloseDisplay", I, P)
    default_root = api(xlib, "XDefaultRootWindow", U, P)
    sync = api(xlib, "XSync", I, P, I)
    create = api(xlib, "XCreateSimpleWindow", U, P, U, I, I, C.c_uint,
                 C.c_uint, C.c_uint, U, U)
    map_window = api(xlib, "XMapWindow", I, P, U)
    destroy = api(xlib, "XDestroyWindow", I, P, U)
    set_focus = api(xlib, "XSetInputFocus", I, P, U, I, U)
    get_focus = api(xlib, "XGetInputFocus", I, P, C.POINTER(U), C.POINTER(I))
    query_tree = api(xlib, "XQueryTree", I, P, U, C.POINTER(U), C.POINTER(U),
                     C.POINTER(C.POINTER(U)), C.POINTER(C.c_uint))
    fetch_name = api(xlib, "XFetchName", I, P, U, C.POINTER(P))
    free = api(xlib, "XFree", I, P)
    intern = api(xlib, "XInternAtom", U, P, C.c_char_p, I)
    properties = api(xlib, "XListProperties", C.POINTER(U), P, U, C.POINTER(I))
    change = api(xlib, "XChangeProperty", I, P, U, U, U, I, I, P, I)
    attrs = api(xlib, "XGetWindowAttributes", I, P, U, C.POINTER(Attributes))
    translate = api(xlib, "XTranslateCoordinates", I, P, U, U, I, I,
                    C.POINTER(I), C.POINTER(I), C.POINTER(U))
    pointer = api(xlib, "XQueryPointer", I, P, U, C.POINTER(U), C.POINTER(U),
                  C.POINTER(I), C.POINTER(I), C.POINTER(I), C.POINTER(I),
                  C.POINTER(C.c_uint))
    extension = api(xtst, "XTestQueryExtension", I, P, C.POINTER(I), C.POINTER(I),
                    C.POINTER(I), C.POINTER(I))
    motion = api(xtst, "XTestFakeMotionEvent", I, P, I, I, I, U)
    button = api(xtst, "XTestFakeButtonEvent", I, P, C.c_uint, I, U)
    get_image = api(xlib, "XGetImage", P, P, U, I, I, C.c_uint, C.c_uint, U, I) if scrolling or glyphs else None
    get_pixel = api(xlib, "XGetPixel", U, P, I, I) if scrolling or glyphs else None
    destroy_image = api(xlib, "XDestroyImage", I, P) if scrolling or glyphs else None

    workspace = pathlib.Path(tempfile.mkdtemp(prefix="menu-xtest-", dir=root / "build/tmp"))
    workspace.chmod(0o700)
    number = reserve_display()
    display = f":{number}"
    auth = workspace / "Xauthority"
    def field(value):
        return struct.pack(">H", len(value)) + value
    auth.write_bytes(struct.pack(">H", 65535) + field(b"") + field(str(number).encode()) +
                     field(b"MIT-MAGIC-COOKIE-1") + field(secrets.token_bytes(16)))
    auth.chmod(0o600)
    env = os.environ.copy()
    for key in tuple(k for k in env if k.startswith("DBUS_")) + ("DISPLAY", "WAYLAND_DISPLAY", "XAUTHORITY",
                "DBUS_SESSION_BUS_ADDRESS", "DBUS_STARTER_ADDRESS",
                "DBUS_STARTER_BUS_TYPE", "SESSION_MANAGER"):
        env.pop(key, None)
    for key, name in (("HOME", "home"), ("XDG_CONFIG_HOME", "config"),
                      ("XDG_DATA_HOME", "data"), ("XDG_CACHE_HOME", "cache"),
                      ("XDG_RUNTIME_DIR", "runtime"), ("TMPDIR", "tmp")):
        (workspace / name).mkdir(mode=0o700)
        env[key] = str(workspace / name)
    env.update(DISPLAY=display, XAUTHORITY=str(auth),
               XDG_CONFIG_DIRS=str(workspace / "config"), NO_AT_BRIDGE="1")
    previous_auth = os.environ.get("XAUTHORITY")
    os.environ["XAUTHORITY"] = str(auth)
    server = native = None
    managed = ManagedWM()
    connection = None
    owner = 0
    output = None
    files = []
    result = {"status": "failed", "display": display, "workspace": str(workspace),
              "compact": compact, "compact_scale": compact_scale if compact else None, "hierarchical": hierarchical, "measured": measured, "scrolling": scrolling, "row_count": 32 if scrolling else 2,
              "glyphs": glyphs, "glyph_scale": glyph_scale, "glyph_reference": glyph_reference,
              "x11_library": xlib_name, "xtest_library": xtst_name,
              "scope": "private Xvfb with xfwm4 (compositor off)" if with_wm else
                       "private Xvfb without window manager"}
    print(workspace, flush=True)
    try:
        log = (workspace / "xvfb.log").open("wb"); files.append(log)
        server = subprocess.Popen(["Xvfb", display, "-screen", "0", "1280x720x24",
                                   "-auth", str(auth), "-nolisten", "tcp", "-noreset"],
                                  env=env, stdout=log, stderr=subprocess.STDOUT)
        await_socket(server, number)
        connection = open_display(display.encode())
        require(connection, "Authenticated connection to private Xvfb failed")
        values = [I() for _ in range(4)]
        require(extension(connection, *(C.byref(v) for v in values)), "XTEST unavailable")
        screen_root = default_root(connection)
        # Only this newly created server is owned by the runner. Refuse an
        # unexpected pre-existing WM property instead of overwriting it.
        desktop = intern(connection, b"_NET_CURRENT_DESKTOP", 0)
        workarea = intern(connection, b"_NET_WORKAREA", 0)
        nprops = I()
        listed = properties(connection, screen_root, C.byref(nprops))
        try:
            require(0 <= nprops.value <= 64, "Unexpected root property population")
            existing = {listed[i] for i in range(nprops.value)}
            require(desktop not in existing and workarea not in existing,
                    "Private workarea properties unexpectedly already exist")
        finally:
            if listed: free(listed)
        if with_wm:
            managed.start(workspace, env, xlib, connection, result, files)

        else:
            one = (U * 1)(0)
            area = (U * 4)(0, 0, 1280, 720)
            change(connection, screen_root, desktop, 6, 32, 0, C.cast(one, P), 1)
            change(connection, screen_root, workarea, 6, 32, 0, C.cast(area, P), 4)
        sync(connection, 0)
        owner = create(connection, screen_root, 5, 5, 80, 40, 0, 0, 0)
        require(owner, "Owned focus witness Window creation failed")
        map_window(connection, owner)
        sync(connection, 0)
        deadline = time.monotonic() + 5
        witness = Attributes()
        while True:
            require(attrs(connection, owner, C.byref(witness)), "Focus witness unavailable")
            if witness.map_state == 2: break
            require(time.monotonic() < deadline, "Focus witness map timeout")
            time.sleep(0.005)
        set_focus(connection, owner, 2, 0)
        sync(connection, 0)
        def check_focus():
            current, revert = U(), I()
            get_focus(connection, C.byref(current), C.byref(revert))
            require(current.value == owner, "Auxiliary menu stole native focus")
        check_focus()
        err = (workspace / "native.stderr").open("wb"); files.append(err)
        transcript = (workspace / "native.log").open("wb"); files.append(transcript)
        native = subprocess.Popen([str(executable), "--isolated-xvfb", str(screen_root)] +
                                  ([glyph_mode] + ([str(reference_width)] if glyph_reference else []) if glyphs else
                                   compact_options if compact else ["--hierarchy"] if hierarchical else ["--measured"] if measured else
                                   ["--scroll"] if scrolling else []),
                                  env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  stderr=err, bufsize=0)
        output = ProbeOutput(native, "MENU", transcript)
        def send(command):
            require(native.poll() is None, "Probe exited before command")
            native.stdin.write((command + "\n").encode())
            native.stdin.flush()
        def locate(missing_ok=False):
            matches, todo, visited = [], [screen_root], set()
            while todo:
                node = todo.pop()
                require(node not in visited and len(visited) < 64,
                        "Unexpected private server Window population")
                visited.add(node)
                name = P()
                try:
                    if fetch_name(connection, node, C.byref(name)) and name.value:
                        if C.string_at(name.value) == b"Guiyom menu physical probe":
                            matches.append(node)
                finally:
                    if name.value: free(name)
                rr, parent, children, count = U(), U(), C.POINTER(U)(), C.c_uint()
                require(query_tree(connection, node, C.byref(rr), C.byref(parent),
                                   C.byref(children), C.byref(count)), "XQueryTree failed")
                try:
                    require(count.value <= 64 - len(visited) - len(todo), "Window tree exceeds bound")
                    todo.extend(children[i] for i in range(count.value))
                finally:
                    if children: free(children)
            if missing_ok and not matches:
                return None
            require(len(matches) == 1, "Expected exactly one standalone native menu")
            return matches[0]
        def observe(window, mapped):
            deadline = time.monotonic() + 5
            value = Attributes()
            while time.monotonic() < deadline:
                require(server.poll() is None and native.poll() is None and
                        (not with_wm or managed.alive()),
                        "Owned process exited before map acceptance")
                require(attrs(connection, window, C.byref(value)), "Native Window query failed")
                if value.map_state == (2 if mapped else 0):
                    check_focus()
                    return value
                time.sleep(0.005)
            raise RuntimeError("Native map state did not reach expected value")
        def rendered_row(window, row, x, y, width, height):
            # Bounded actual client pixels, not a map-state/layout-only oracle.
            # Ignore the outer two pixels so the row's border alone cannot pass.
            require(4 < width <= 1280 and 4 < height <= 720 and width * height <= 65536,
                    "Rendered row sample exceeds bound")
            deadline = time.monotonic() + 5
            colors = set()
            while time.monotonic() < deadline:
                image = get_image(connection, window, x + 2, y + 2,
                                  width - 4, height - 4, U(-1).value, 2)  # ZPixmap
                require(image, "Native row image unavailable")
                try:
                    colors = {int(get_pixel(image, xx, yy))
                              for yy in range(height - 4) for xx in range(width - 4)}
                finally:
                    destroy_image(image)
                if len(colors) >= 2:
                    result.setdefault("rendered_rows", []).append(
                        {"row": row, "interior_colors": len(colors)})
                    return
                require(native.poll() is None and server.poll() is None,
                        "Owned process exited before rendered row")
                time.sleep(0.005)
            raise RuntimeError("Mapped row has no rendered interior variation")

        def capture_glyph_row(window, row):
            value = observe(window, True)
            data = [line.split() for line in output.lines if line.startswith(f"ROW {row} ")]
            require(data, "Missing glyph row geometry")
            x, y, width, height = map(int, data[-1][2:])
            guard = 2
            require(x >= guard and y >= guard and
                    x + width + guard <= value.width and
                    y + height + guard <= value.height and
                    0 < width <= 1200 and 0 < height <= 200,
                    "Glyph row and guard band exceed native client/sample bound")
            sample_width, sample_height = width + 2 * guard, height + 2 * guard
            deadline = time.monotonic() + 5
            while time.monotonic() < deadline:
                image = get_image(connection, window, x - guard, y - guard,
                                  sample_width, sample_height, U(-1).value, 2)
                require(image, "Glyph sample unavailable")
                try:
                    pixels = [int(get_pixel(image, xx, yy)) & 0xffffff
                              for yy in range(sample_height) for xx in range(sample_width)]
                finally:
                    destroy_image(image)
                focus_pixels = sum(pixel == 0xff00ff for pixel in pixels)
                dark_pixels = sum(all(((pixel >> shift) & 255) < 64
                                      for shift in (16, 8, 0)) for pixel in pixels)
                if focus_pixels > 4 and dark_pixels > 4:
                    raw = b"".join(struct.pack("<I", pixel) for pixel in pixels)
                    path = workspace / f"glyph-row-{row}.rgb"
                    path.write_bytes(raw)
                    ppm = workspace / f"glyph-row-{row}.ppm"
                    ppm.write_bytes(f"P6\n{sample_width} {sample_height}\n255\n".encode() +
                                    bytes(v for pixel in pixels for v in
                                          ((pixel >> 16) & 255, (pixel >> 8) & 255, pixel & 255)))
                    result.setdefault("glyph_samples", []).append(
                        {"row": row, "row_extent": [width, height], "guard": guard,
                         "sample_extent": [sample_width, sample_height],
                         "raw_path": str(path), "ppm_path": str(ppm),
                         "sha256": hashlib.sha256(raw).hexdigest(),
                         "focus_pixels": focus_pixels, "dark_pixels": dark_pixels})
                    return
                require(native.poll() is None and server.poll() is None,
                        "Owned process exited before focused glyph rendering")
                # Keep the actual host Session moving while awaiting its paint.
                # This is ordinary dispatch, not a forced visual/layout hook.
                send("GLYPH_PUMP")
                output.wait("GLYPH_PUMPED", max(0.001, deadline - time.monotonic()))
            raw_path = workspace / f"glyph-timeout-row-{row}.rgb"
            raw_path.write_bytes(b"".join(struct.pack("<I", pixel) for pixel in pixels))
            png_path = workspace / f"glyph-timeout-row-{row}.png"
            save_pixel_png(png_path, pixels, sample_width, sample_height)
            result["glyph_timeout"] = {
                "row": row, "row_rect": [x, y, width, height], "guard": guard,
                "focus_pixels": focus_pixels, "dark_pixels": dark_pixels,
                "magenta_like_pixels": sum(((p >> 16) & 255) > 128 and
                                           (p & 255) > 128 and
                                           ((p >> 8) & 255) < 128 for p in pixels),
                "top_colors": Counter(pixels).most_common(8),
                "raw_path": str(raw_path), "png_path": str(png_path)}
            raise RuntimeError("Glyph sample never rendered focus ring and dark text")


        def compact_pixels(stage, child, previous_viewport=None):
            value = observe(menu, True)
            expected, forbidden = ((0x00ff01, 0xff0001) if child else
                                   (0xff0001, 0x00ff01))
            deadline = time.monotonic() + 5
            while time.monotonic() < deadline:
                image = get_image(connection, menu, 0, 0, value.width, value.height,
                                  U(-1).value, 2)
                require(image, "Compact client capture unavailable")
                try:
                    pixels = [int(get_pixel(image, x, y)) & 0xffffff
                              for y in range(value.height) for x in range(value.width)]
                finally:
                    destroy_image(image)
                viewport_hash = None
                varied = True
                if child:
                    data = [line.split() for line in output.lines
                            if line.startswith("VIEWPORT ")]
                    require(data, "Compact viewport receipt missing")
                    x, y, w, h = map(int, data[-1][1:])
                    require(w > 4 and h > 4 and x >= 0 and y >= 0 and
                            x+w <= value.width and y+h <= value.height,
                            "Compact viewport sample outside client")
                    interior = [pixels[yy*value.width+xx]
                                for yy in range(y+2,y+h-2) for xx in range(x+2,x+w-2)]
                    varied = len(set(interior)) > 1
                    viewport_hash = hashlib.sha256(b"".join(
                        struct.pack("<I", p) for p in interior)).hexdigest()
                if (pixels.count(expected) > 8 and forbidden not in pixels and varied and
                        (previous_viewport is None or viewport_hash != previous_viewport)):
                    path = workspace / f"compact-{stage}.png"
                    save_pixel_png(path, pixels, value.width, value.height)
                    result.setdefault("compact_frames", []).append(
                        {"stage": stage, "current_marker_pixels": pixels.count(expected),
                         "previous_marker_pixels": pixels.count(forbidden),
                         "viewport_sha256": viewport_hash, "png_path": str(path),
                         "scope": "visible pane replacement, not absence of hidden overdraw"})
                    check_focus()
                    return viewport_hash
                send("COMPACT_PUMP")
                output.wait("COMPACT_PUMPED", max(0.001,deadline-time.monotonic()))
            save_pixel_png(workspace / f"compact-timeout-{stage}.png",
                           pixels, value.width, value.height)
            raise RuntimeError("Compact visible pane/page pixel settlement timeout: " + stage)

        def wheel_down(window):
            observe(window, True)
            row_data = [line.split() for line in output.lines if line.startswith("ROW 1 ")]
            require(row_data, "Missing initial row geometry for wheel")
            x, y, width, height = map(int, row_data[-1][2:])
            require(width > 0 and height > 0 and x >= 0 and y >= 0,
                    "Invalid initial row wheel target")
            rx, ry, child = I(), I(), U()
            require(translate(connection, window, screen_root, 0, 0,
                              C.byref(rx), C.byref(ry), C.byref(child)),
                    "Wheel coordinate translation failed")
            require(motion(connection, -1, rx.value + x + width // 2,
                           ry.value + y + height // 2, 0), "XTEST wheel motion failed")
            for _ in range(3):
                require(button(connection, 5, 1, 0), "XTEST wheel press failed")
                require(button(connection, 5, 0, 0), "XTEST wheel release failed")
            sync(connection, 0)
            result["native_wheel_steps"] = 3

        def click(window, row):
            value = observe(window, True)
            row_data = [line.split() for line in output.lines if line.startswith(f"ROW {row} ")]
            clients = [line.split() for line in output.lines if line.startswith("CLIENT ")]
            require(row_data and clients, "Missing actual Widget geometry")
            x, y, w, h = map(int, row_data[-1][2:])
            width, height = map(int, clients[-1][1:])
            require((value.width, value.height) == (width, height), "Native/layout size mismatch")
            require(w > 0 and h > 0 and x >= 0 and y >= 0 and
                    x + w <= width and y + h <= height, "Row outside native client extent")
            if scrolling: rendered_row(window, row, x, y, w, h)
            rx, ry, child = I(), I(), U()
            require(translate(connection, window, screen_root, 0, 0,
                              C.byref(rx), C.byref(ry), C.byref(child)), "Coordinate translation failed")
            require((rx.value, ry.value) == (148, 140), "Physical anchor placement mismatch")
            px, py = rx.value + x + w // 2, ry.value + y + h // 2
            require(0 <= px < 1280 and 0 <= py < 720, "Click outside private screen")
            require(motion(connection, -1, px, py, 0), "XTEST motion failed")
            sync(connection, 0)
            require(button(connection, 1, 1, 0), "XTEST press failed")
            if fail_after_press:
                sync(connection, 0)
                raise RuntimeError("injected failure after owned XTEST press")
            require(button(connection, 1, 0, 0), "XTEST release failed")
            sync(connection, 0)
            result.setdefault("clicks", []).append({"row": row, "root": [px, py]})

        if hierarchical or measured or scrolling:
            output.wait("PRELAYOUT", 15)
            deadline = time.monotonic() + 5
            menu = locate(missing_ok=True)
            while menu is None and time.monotonic() < deadline:
                require(native.poll() is None, "Probe exited before hidden realization")
                time.sleep(0.005)
                menu = locate(missing_ok=True)
            require(menu is not None, "Strict menu native resource was not realized")
            observe(menu, False)
            result["strict_prelayout_unmapped"] = True
            send("LAYOUT")
        output.wait("READY", 15)
        menu = locate()
        if fail_wm:
            stop_owned(managed.wm)
            result["wm_failure_injected"] = True
        if glyphs:
            output.wait("GLYPH_FIRST", 8)
            scales = [line.split() for line in output.lines if line.startswith("GLYPH_SCALE ")]
            widths = [line.split() for line in output.lines if line.startswith("REFERENCE_WIDTH ")]
            require(scales and int(scales[-1][1]) == glyph_scale and widths,
                    "Glyph scale/reference extent receipt missing")
            result["reference_width"] = int(widths[-1][1])
            capture_glyph_row(menu, 1)
            send("GLYPH_LAST")
            output.wait("GLYPH_LAST", 8)
            capture_glyph_row(menu, 2)
            send("QUIT")
            output.wait("DONE", 8)
        else:
            if compact:
                output.wait(f"COMPACT_SCALE {compact_scale}", 8)
                compact_pixels("root", False)
                click(menu, 1); send("OPEN_COMPACT")
                output.wait("COMPACT_CHILD", 8)
                compact_pixels("child-before-back", True)
                click(menu, 3); send("BACK")
                output.wait("COMPACT_ROOT", 8)
                compact_pixels("root-after-back", False)
                click(menu, 1); send("OPEN_COMPACT")
                output.wait("COMPACT_CHILD", 8)
                last_frame = compact_pixels("child-before-pages", True)
                chrome = [line for line in output.lines if line.startswith("ROW 3 ")][-1]
                send("PAGES")
                for page in range(1,5):
                    output.wait(f"COMPACT_PAGE {page}", 8)
                    require([line for line in output.lines if line.startswith("ROW 3 ")][-1]
                            == chrome, "Physical Back chrome moved during paging")
                    last_frame = compact_pixels(f"page-{page}", True, last_frame)
                    send("NEXT_PAGE")
                output.wait("LAST_READY", 8)
                compact_pixels("last", True)
                result["compact_page_directions"] = ["right", "left", "down", "up"]
                result["navigation_targets"] = [32,1]
                result["back_action_delta"] = 0
            elif scrolling:
                wheel_down(menu)
                send("WHEEL_DOWN")
                output.wait("WHEEL_READY", 8)
                observe(menu, True)
                send("NAVIGATE_LAST")
                output.wait("LAST_READY", 8)
                result["navigation_targets"] = [32, 1]
            if hierarchical:
                click(menu, 1)
                send("OPEN_CHILD")
                output.wait("CHILD_READY", 8)
            click(menu, 2)
            send("CLICK_SECOND")
            output.wait("FIRST_ACTION", 8)
            observe(menu, False)
            send("REOPEN")
            output.wait("REOPEN_READY", 8)
            if compact:
                compact_pixels("root-reopened", False)
                click(menu, 1); send("OPEN_COMPACT")
                output.wait("FIRST_READY", 8)
                compact_pixels("first-reopened", True)
            elif scrolling:
                send("NAVIGATE_FIRST")
                output.wait("FIRST_READY", 8)
            if hierarchical:
                click(menu, 1)
                send("OPEN_CHILD")
                output.wait("REOPEN_CHILD_READY", 8)
            click(menu, 1)
            send("CLICK_FIRST")
            output.wait("REOPEN_ACTION", 8)
            observe(menu, True)
            send("DISMISS")
            output.wait("DISMISSED", 8)
            observe(menu, False)
            send("QUIT")
            output.wait("DONE", 8)
        require(native.wait(timeout=5) == 0, "Native probe failed")
        require(server.poll() is None and
                (not with_wm or managed.alive()),
                "Owned support process exited before acceptance")
        result["support_processes_alive_at_acceptance"] = True
        result.update(status="passed", hierarchical=hierarchical, scrolling=scrolling,
                      actions=[0, 0] if glyphs else [1, 1], focus_preserved=True,
                      physical_anchor=[148, 140], dismiss_action_delta=0)
    except BaseException as error:
        result["error"] = f"{type(error).__name__}: {error}"
        raise
    finally:
        cleanup_errors = []
        def settle(label, operation):
            try:
                operation()
            except BaseException as error:
                cleanup_errors.append(f"{label}: {type(error).__name__}: {error}")
        def release_button():
            if connection and server is not None and server.poll() is None:
                require(button(connection, 1, 0, 0), "Cleanup XTEST release failed")
                if scrolling:
                    require(button(connection, 5, 0, 0), "Cleanup XTEST wheel release failed")
                sync(connection, 0)
                rr, child, mask = U(), U(), C.c_uint()
                xy = [I() for _ in range(4)]
                require(pointer(connection, screen_root, C.byref(rr), C.byref(child),
                                *(C.byref(v) for v in xy), C.byref(mask)),
                        "Cleanup pointer observation failed")
                require(not mask.value & (256 | (4096 if scrolling else 0)),
                        "Owned button remains pressed")
                result["button_released"] = True
        settle("button release", release_button)
        settle("native process", lambda: stop_owned(native))
        if connection and server is not None and server.poll() is None:
            if owner: settle("focus Window", lambda: destroy(connection, owner))
            settle("X connection", lambda: close_display(connection))
        if output is not None: settle("output selector", output.selector.close)
        if native is not None:
            settle("native stdin", native.stdin.close)
            settle("native stdout", native.stdout.close)
        managed.stop(settle)
        settle("Xvfb process", lambda: stop_owned(server))
        for index, file in enumerate(files):
            settle(f"log {index}", file.close)
        settle("authority file", lambda: auth.unlink(missing_ok=True))
        if previous_auth is None: os.environ.pop("XAUTHORITY", None)
        else: os.environ["XAUTHORITY"] = previous_auth
        result["processes_settled"] = all(
            child is None or child.poll() is not None for child in (native, server) + managed.children())
        result["auth_removed"] = not auth.exists()
        result["cleanup_errors"] = cleanup_errors
        if cleanup_errors or not result["processes_settled"] or not result["auth_removed"]:
            result["status"] = "failed"
        settle("receipt", lambda: (workspace / "result.json").write_text(
            json.dumps(result, indent=2) + "\n"))
        print(json.dumps(result), flush=True)
        if cleanup_errors and sys.exc_info()[0] is None:
            raise RuntimeError("Native fixture cleanup failed")

if __name__ == "__main__":
    main()
