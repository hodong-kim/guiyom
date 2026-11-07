#!/usr/bin/env python3
"""Actual ordinary Menu_View acceptance on an authenticated owned Xvfb only."""
import ctypes as C
import ctypes.util
import hashlib
import json
import os
import pathlib
import secrets
import struct
import subprocess
import sys
import tempfile
import time
sys.dont_write_bytecode = True
from menu_window_runner import api, Attributes, ManagedWM
from xcb_server_loss_runner import ProbeOutput, await_socket, require, reserve_display, stop_owned

U, I, P = C.c_ulong, C.c_int, C.c_void_p

class AnyEvent(C.Structure):
    _fields_ = [("type", I), ("serial", U), ("send_event", I),
                ("display", P), ("window", U)]
class DestroyEvent(C.Structure):
    _fields_ = [("type", I), ("serial", U), ("send_event", I),
                ("display", P), ("event", U), ("window", U)]
class FocusEvent(C.Structure):
    _fields_ = [("type", I), ("serial", U), ("send_event", I),
                ("display", P), ("window", U), ("mode", I), ("detail", I)]
class KeyEvent(C.Structure):
    _fields_ = [("type", I), ("serial", U), ("send_event", I),
                ("display", P), ("window", U), ("root", U), ("subwindow", U),
                ("time", U), ("x", I), ("y", I), ("x_root", I), ("y_root", I),
                ("state", C.c_uint), ("keycode", C.c_uint), ("same_screen", I)]
class KeyboardState(C.Structure):
    _fields_ = [("key_click_percent", I), ("bell_percent", I),
                ("bell_pitch", C.c_uint), ("bell_duration", C.c_uint),
                ("led_mask", U), ("global_auto_repeat", I),
                ("auto_repeats", C.c_char * 32)]
class Event(C.Union):
    _fields_ = [("any", AnyEvent), ("destroy", DestroyEvent), ("focus", FocusEvent), ("key", KeyEvent), ("pad", C.c_long * 24)]

def main():
    require(len(sys.argv) in (2, 3) and sys.argv[2:] in ([], ["--wm"], ["--loss"], ["--legacy"], ["--sdk-select"], ["--sdk-cancel"]),
            "Expected built native ordinary probe and optional --wm, --loss, --legacy, --sdk-select or --sdk-cancel")
    with_wm = sys.argv[2:] == ["--wm"]
    loss_mode = sys.argv[2:] == ["--loss"]
    legacy_mode = sys.argv[2:] == ["--legacy"]
    sdk_mode = sys.argv[2][6:] if sys.argv[2:] in (["--sdk-select"], ["--sdk-cancel"]) else None
    root = pathlib.Path(__file__).resolve().parents[3]
    executable = pathlib.Path(sys.argv[1]).resolve(strict=True)
    require(executable.is_file() and executable.is_relative_to(root / "build"),
            "Probe must be a Guiyom build artifact")
    names = [ctypes.util.find_library(n) for n in ("X11", "Xtst")]
    require(all(names), "Installed X11/XTEST required")
    x, xt = [C.CDLL(n) for n in names]
    open_display = api(x, "XOpenDisplay", P, C.c_char_p)
    close_display = api(x, "XCloseDisplay", I, P)
    default_root = api(x, "XDefaultRootWindow", U, P)
    sync = api(x, "XSync", I, P, I)
    create = api(x, "XCreateSimpleWindow", U, P, U, I, I, C.c_uint, C.c_uint, C.c_uint, U, U)
    map_window = api(x, "XMapWindow", I, P, U)
    destroy = api(x, "XDestroyWindow", I, P, U)
    select = api(x, "XSelectInput", I, P, U, C.c_long)
    pending = api(x, "XPending", I, P)
    next_event = api(x, "XNextEvent", I, P, C.POINTER(Event))
    set_focus = api(x, "XSetInputFocus", I, P, U, I, U)
    get_focus = api(x, "XGetInputFocus", I, P, C.POINTER(U), C.POINTER(I))
    intern = api(x, "XInternAtom", U, P, C.c_char_p, I)
    change = api(x, "XChangeProperty", I, P, U, U, U, I, I, P, I)
    query_tree = api(x, "XQueryTree", I, P, U, C.POINTER(U), C.POINTER(U),
                     C.POINTER(C.POINTER(U)), C.POINTER(C.c_uint))
    fetch_name = api(x, "XFetchName", I, P, U, C.POINTER(P))
    free = api(x, "XFree", I, P)
    attrs = api(x, "XGetWindowAttributes", I, P, U, C.POINTER(Attributes))
    translate = api(x, "XTranslateCoordinates", I, P, U, U, I, I,
                    C.POINTER(I), C.POINTER(I), C.POINTER(U))
    pointer = api(x, "XQueryPointer", I, P, U, C.POINTER(U), C.POINTER(U),
                  C.POINTER(I), C.POINTER(I), C.POINTER(I), C.POINTER(I),
                  C.POINTER(C.c_uint))
    keycode = api(x, "XKeysymToKeycode", C.c_ubyte, P, U)
    motion = api(xt, "XTestFakeMotionEvent", I, P, I, I, I, U)
    button = api(xt, "XTestFakeButtonEvent", I, P, C.c_uint, I, U)
    key = api(xt, "XTestFakeKeyEvent", I, P, C.c_uint, I, U)
    repeat_rate = api(x,"XkbSetAutoRepeatRate",I,P,C.c_uint,C.c_uint,C.c_uint)
    auto_repeat = api(x,"XAutoRepeatOn",I,P)
    repeat_off = api(x,"XAutoRepeatOff",I,P)
    keyboard_control = api(x,"XGetKeyboardControl",I,P,C.POINTER(KeyboardState))
    grab_keyboard = api(x, "XGrabKeyboard", I, P, U, I, I, I, U)
    ungrab_keyboard = api(x, "XUngrabKeyboard", I, P, U)
    grab_pointer = api(x, "XGrabPointer", I, P, U, I, C.c_uint, I, I, U, U, U)
    ungrab_pointer = api(x, "XUngrabPointer", I, P, U)
    extension = api(xt, "XTestQueryExtension", I, P, C.POINTER(I),
                    C.POINTER(I), C.POINTER(I), C.POINTER(I))
    workspace = pathlib.Path(tempfile.mkdtemp(prefix="ordinary-menu-xtest-", dir=root / "build/tmp"))
    workspace.chmod(0o700)
    number = reserve_display()
    display = f":{number}"
    auth = workspace / "Xauthority"
    def field(v): return struct.pack(">H", len(v)) + v
    auth.write_bytes(struct.pack(">H",65535) + field(b"") + field(str(number).encode()) +
                     field(b"MIT-MAGIC-COOKIE-1") + field(secrets.token_bytes(16)))
    auth.chmod(0o600)
    env = dict(os.environ)
    for name in tuple(n for n in env if n.startswith("DBUS_")) + (
            "DISPLAY","WAYLAND_DISPLAY","XAUTHORITY","SESSION_MANAGER"):
        env.pop(name, None)
    for name in ("HOME","XDG_CONFIG_HOME","XDG_DATA_HOME","XDG_CACHE_HOME","XDG_RUNTIME_DIR","TMPDIR"):
        path = workspace / name.lower(); path.mkdir(mode=0o700); env[name] = str(path)
    env.update(DISPLAY=display, XAUTHORITY=str(auth), NO_AT_BRIDGE="1",
               XDG_CONFIG_DIRS=env["XDG_CONFIG_HOME"])
    previous_auth = os.environ.get("XAUTHORITY")
    os.environ["XAUTHORITY"] = str(auth)
    server = native = connection = output = None
    managed = ManagedWM()
    owner = 0
    watched_xid = 0
    destroyed_seen = False
    focus_events, foreign_keys = [], []
    files = []
    result = {"passed": False, "workspace": str(workspace), "managed": with_wm, "loss": loss_mode, "legacy": legacy_mode, "sdk": sdk_mode,
              "shared_fixture_sha256": hashlib.sha256(pathlib.Path(__file__).with_name("menu_window_runner.py").read_bytes()).hexdigest(),
              "scope": "actual measured ordinary Menu_View selection; outside/Escape/Hide/Destroy release debt; held-key and queued-first content-ready refresh; partial keyboard refusal; native DestroyNotify before release; repeat positive control",
              "binary_sha256": hashlib.sha256(executable.read_bytes()).hexdigest(),
              "driver_sha256": hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest()}
    if sdk_mode:
        result["scope"] = "installed public-only ordinary menu " + sdk_mode + "; native pair, DestroyNotify, grab retirement and explicit owner finalization"
    if loss_mode:
        result["scope"] = "actual old-source Space release FIFO admission; owned Xvfb loss; failed recovery allocation; hidden replacement; explicit new-source selection"
    print(workspace, flush=True)
    def send(line):
        native.stdin.write((line+"\n").encode()); native.stdin.flush()
    def events():
        nonlocal destroyed_seen
        sync(connection,0)
        found = []
        drained = 0
        while pending(connection):
            require(drained < 4096, "Unbounded foreign event backlog")
            e = Event(); next_event(connection,C.byref(e))
            drained += 1
            if e.any.type in (2,3,4,5): found.append(e.any.type)
            if e.any.type in (2,3):
                foreign_keys.append((e.any.type,e.key.keycode,e.any.window,e.any.send_event))
            if e.any.type in (9,10):
                focus_events.append((e.any.type,e.focus.mode,e.any.window,e.any.send_event))
            if e.any.type == 17 and watched_xid and e.destroy.window == watched_xid:
                require(not e.destroy.send_event,"Synthetic DestroyNotify is not native evidence")
                destroyed_seen = True
        return found
    def find_menu(title="Guiyom ordinary native probe", missing_ok=False):
        todo = [screen_root]; visited = 0
        while todo:
            xid = todo.pop(); visited += 1
            require(visited < 512, "Unexpected private native window count")
            name = P()
            if fetch_name(connection,xid,C.byref(name)) and name:
                try:
                    if C.string_at(name).decode() == title: return xid
                finally: free(name)
            r, parent, children, n = U(),U(),C.POINTER(U)(),C.c_uint()
            if query_tree(connection,xid,C.byref(r),C.byref(parent),C.byref(children),C.byref(n)):
                try:
                    require(n.value < 512,"Unexpected private child count")
                    todo.extend(children[i] for i in range(n.value))
                finally:
                    if children: free(children)
        if missing_ok: return 0
        raise RuntimeError("Ordinary native Window not found")
    def physical_row(index):
        lines = [line for line in output.lines if line.startswith("ROW "+str(index)+" ")]
        require(lines, "Missing actual row geometry")
        _,_,rx,ry,w,h = lines[-1].split()
        ox,oy,child = I(),I(),U()
        require(translate(connection,find_menu(),screen_root,0,0,C.byref(ox),C.byref(oy),C.byref(child)),
                "Menu coordinate translation failed")
        return ox.value+int(rx)+int(w)//2, oy.value+int(ry)+int(h)//2
    def mouse(px,py,down):
        require(motion(connection,-1,px,py,0),"XTEST motion failed")
        require(button(connection,1,int(down),0),"XTEST button failed")
        sync(connection,0)
    def start_server(label):
        nonlocal server
        log = (workspace/(label+".log")).open("wb"); files.append(log)
        server = subprocess.Popen(["Xvfb",display,"-screen","0","1280x720x24",
                                   "-auth",str(auth),"-nolisten","tcp","-noreset"],
                                  env=env,stdout=log,stderr=subprocess.STDOUT)
        # Publish ownership before readiness; outer finally owns every child,
        # including one whose socket/readiness observation fails.
        await_socket(server,number)
        return server
    try:
        server = start_server("xvfb")
        connection = open_display(display.encode()); require(connection,"Private XOpenDisplay failed")
        values = [I() for _ in range(4)]
        require(extension(connection,*(C.byref(v) for v in values)),"XTEST unavailable")
        screen_root = default_root(connection)
        if loss_mode:
            repeat_off(connection); sync(connection,0)
            keyboard = KeyboardState()
            require(keyboard_control(connection,C.byref(keyboard)) and keyboard.global_auto_repeat==0,
                    "Loss-mode autorepeat disable was not verified")
            result["loss_autorepeat_disabled"] = True
        else:
            auto_repeat(connection)
            require(repeat_rate(connection,0x100,200,30),"Private repeat configuration failed")
        if with_wm:
            managed.start(workspace, env, x, connection, result, files)
        else:
            cardinal = intern(connection,b"CARDINAL",0)
            for name,values in ((b"_NET_CURRENT_DESKTOP",[0]),(b"_NET_WORKAREA",[0,0,1280,720])):
                data = (U*len(values))(*values)
                change(connection,screen_root,intern(connection,name,0),cardinal,32,0,data,len(values))
        owner = create(connection,screen_root,80,80,600,400,0,0,0xffffff)
        select(connection,owner,1|2|4|8)
        require(owner, "Foreign witness creation failed")
        map_window(connection,owner); sync(connection,0)
        deadline = time.monotonic()+5
        witness = Attributes()
        while True:
            require(attrs(connection,owner,C.byref(witness)), "Foreign witness unavailable")
            if witness.map_state == 2: break
            require(time.monotonic()<deadline, "Foreign witness map timeout")
            time.sleep(0.005)
        set_focus(connection,owner,1,0); sync(connection,0)
        ox,oy,child = I(),I(),U()
        require(translate(connection,owner,screen_root,10,10,C.byref(ox),C.byref(oy),C.byref(child)),
                "Foreign witness translation failed")
        outside = (ox.value,oy.value)
        require(0 <= outside[0] < 1280 and 0 <= outside[1] < 720,
                "Foreign witness outside owned screen")
        result["outside_client_point"] = list(outside)
        transcript = (workspace/"native.stdout").open("wb"); files.append(transcript)
        errors = (workspace/"native.stderr").open("wb"); files.append(errors)
        arguments = [str(executable)] + ([sdk_mode] if sdk_mode else
            ["--isolated-xvfb",str(owner)]+(["--loss"] if loss_mode else ["--legacy"] if legacy_mode else []))
        native = subprocess.Popen(arguments,env=env,stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=errors)
        output = ProbeOutput(native,"ORDINARY",transcript)
        output.wait("BOOT",15)
        if legacy_mode:
            require("LEGACY_CONFIRMED" in output.lines, "Missing actual-client legacy confirmation")
        send("SHOW"); output.wait("READY",15)
        if sdk_mode:
            deadline = time.monotonic()+5
            while True:
                watched_xid = find_menu("Guiyom SDK ordinary probe", missing_ok=True)
                value = Attributes()
                if watched_xid and attrs(connection,watched_xid,C.byref(value)) and value.map_state==2:
                    break
                require(time.monotonic()<deadline,"Installed SDK menu did not map")
                time.sleep(0.005)
            select(connection,watched_xid,1<<17); sync(connection,0); events()
            result["sdk_mapped_xid"] = watched_xid
            if sdk_mode=="select":
                send("ARM"); output.wait("ARMED",15)
                space = keycode(connection,0x20); require(space,"Space key absent")
                key(connection,space,1,0); key(connection,space,0,0); sync(connection,0)
                send("CHECK_SELECT"); output.wait("SELECTED",15)
            else:
                # Prove the designated point lies outside the actual SDK menu,
                # rather than assuming its requested logical coordinates.
                mx,my,child = I(),I(),U()
                require(translate(connection,watched_xid,screen_root,0,0,C.byref(mx),C.byref(my),C.byref(child)),
                        "SDK menu native translation failed")
                require(not(mx.value<=outside[0]<mx.value+value.width and
                            my.value<=outside[1]<my.value+value.height),
                        "SDK outside point intersects menu")
                mouse(*outside,True)
                send("CHECK_CANCEL"); output.wait("CANCELLED",15)
            require(not events(),"SDK menu input escaped to foreign witness")
            send("DESTROY"); output.wait("DESTROY_REQUESTED",15)
            deadline = time.monotonic()+5
            while not destroyed_seen:
                events()
                require(time.monotonic()<deadline,"SDK native DestroyNotify missing")
                time.sleep(0.005)
            result["sdk_destroy_observed_before_release"] = sdk_mode=="cancel"
            if sdk_mode=="cancel": mouse(*outside,False)
            # Public independent retirement observation: both native grabs must
            # be obtainable by this foreign connection, then immediately released.
            deadline = time.monotonic()+5
            while True:
                pointer_status = grab_pointer(connection,owner,0,4|8,1,1,0,0,0)
                keyboard_status = 1
                if pointer_status==0:
                    keyboard_status = grab_keyboard(connection,owner,0,1,1,0)
                    if keyboard_status==0: ungrab_keyboard(connection,0)
                    ungrab_pointer(connection,0)
                sync(connection,0)
                if pointer_status==0 and keyboard_status==0: break
                require(time.monotonic()<deadline,"SDK native grab debt did not retire")
                time.sleep(0.005)
            require(not events(),"SDK delayed release escaped after retirement")
            result["sdk_grabs_retired"] = True
            mouse(*outside,True); mouse(*outside,False)
            require(events()==[4,5],"SDK foreign pair positive control failed")
        elif loss_mode:
            output.wait("LOSS_READY",15)
            space = keycode(connection,0x20); require(space,"Space key absent")
            key(connection,space,1,0); sync(connection,0)
            send("LOSS_PRESS"); output.wait("LOSS_RELEASE_READY",15)
            key(connection,space,0,0); sync(connection,0)
            send("LOSS_RELEASE"); output.wait("LOSS_ARMED",15)
            # Xlib fatal-I/O handlers cannot safely close a dead connection.
            # Close this observer while the owned server still exists.
            close_display(connection); connection = None; owner = 0; watched_xid = 0
            stop_owned(server)
            send("LOSS"); output.wait("LOSS_INVALIDATED",15); output.wait("LOST",15)
            server = start_server("xvfb-restored")
            connection = open_display(display.encode())
            require(connection, "Restored private XOpenDisplay failed")
            screen_root = default_root(connection)
            cardinal = intern(connection,b"CARDINAL",0)
            for name,values in ((b"_NET_CURRENT_DESKTOP",[0]),(b"_NET_WORKAREA",[0,0,1280,720])):
                data = (U*len(values))(*values)
                change(connection,screen_root,intern(connection,name,0),cardinal,32,0,data,len(values))
            owner = create(connection,screen_root,80,80,600,400,0,0,0xffffff)
            require(owner, "Restored foreign witness creation failed")
            select(connection,owner,1|2|4|8)
            map_window(connection,owner); sync(connection,0)
            set_focus(connection,owner,1,0); sync(connection,0)
            send("RESTORED"); output.wait("RESTORED_HIDDEN",20)
            hidden = find_menu(missing_ok=True)
            if hidden:
                value = Attributes()
                require(attrs(connection,hidden,C.byref(value)) and value.map_state!=2,
                        "Recovered ordinary menu mapped without explicit Show")
            result["restored_menu_unmapped_or_absent"] = True
            send("SHOW_RESTORED"); output.wait("RESTORED_READY",15)
            px,py = physical_row(2)
            mouse(px,py,True); mouse(px,py,False)
            send("SELECT_RESTORED"); output.wait("RESTORED_SELECTED",15)
        else:
            events()
            px,py = physical_row(2)
            mouse(px,py,True); mouse(px,py,False)
            send("SELECT"); output.wait("SELECTED",15)
            require(not events(),"Inside selection reached foreign client")
            send("SHOW_OUTSIDE"); output.wait("OUTSIDE_READY",15)
            mouse(*outside,True); send("OUTSIDE_PRESS"); output.wait("HELD_OUTSIDE",15)
            require(not events(),"Outside press leaked to foreign client")
            mouse(*outside,False); send("OUTSIDE_RELEASE"); output.wait("OUTSIDE_RETIRED",15)
            require(not events(),"Outside release leaked to foreign client")
            mouse(*outside,True); mouse(*outside,False)
            require(events()==[4,5],"Foreign positive control did not receive pair after retirement")
            send("SHOW_PRESSURE"); output.wait("PRESSURE_POSITION",15)
            px,py = physical_row(2)
            require(motion(connection,-1,px,py,0), "Pressure positioning failed"); sync(connection,0)
            send("ARM_PRESSURE"); output.wait("PRESSURE_READY",15)
            require(button(connection,1,1,0), "Pressure press failed"); sync(connection,0)
            send("PRESSURE_PRESS"); output.wait("PRESSURE_HIDDEN",15)
            require(not events(), "Pressure held press leaked")
            require(button(connection,1,0,0), "Pressure release failed"); sync(connection,0)
            send("PRESSURE_RELEASE"); output.wait("PRESSURE_RETIRED",15)
            require(not events(), "Pressure release leaked")
            mouse(*outside,True); mouse(*outside,False)
            require(events()==[4,5], "Pressure retirement foreign positive control failed")
            send("SHOW_PRESSURE_OUTSIDE"); output.wait("PRESSURE_OUTSIDE_POSITION",15)
            require(motion(connection,-1,*outside,0), "Outside pressure positioning failed"); sync(connection,0)
            send("ARM_PRESSURE_OUTSIDE"); output.wait("PRESSURE_OUTSIDE_READY",15)
            require(button(connection,1,1,0), "Outside pressure press failed"); sync(connection,0)
            send("PRESSURE_OUTSIDE_PRESS"); output.wait("PRESSURE_OUTSIDE_HIDDEN",15)
            require(not events(), "Full FIFO outside press leaked")
            require(button(connection,1,0,0), "Outside pressure release failed"); sync(connection,0)
            send("PRESSURE_OUTSIDE_RELEASE"); output.wait("PRESSURE_OUTSIDE_RETIRED",15)
            require(not events(), "Full FIFO outside release leaked")
            mouse(*outside,True); mouse(*outside,False)
            require(events()==[4,5], "Full FIFO outside retirement positive control failed")
            send("SHOW_ESCAPE"); output.wait("ESCAPE_READY",15)
            escape = keycode(connection,0xff1b); require(escape,"Escape key absent")
            key(connection,escape,1,0); sync(connection,0)
            send("ESCAPE_PRESS"); output.wait("HELD_ESCAPE",15)
            require(not events(),"Owned Escape press leaked")
            key(connection,escape,0,0); sync(connection,0)
            send("ESCAPE_RELEASE"); output.wait("ESCAPE_RETIRED",15)
            require(not events(),"Owned Escape release leaked")
            space = keycode(connection,0x20); require(space,"Space key absent")
            send("SHOW_HELD"); output.wait("HELD_READY",15)
            key(connection,space,1,0); sync(connection,0)
            send("HIDE_HELD"); output.wait("HELD_HIDDEN",15)
            require(not events(),"Explicit Hide held Space press leaked")
            key(connection,space,0,0); sync(connection,0)
            send("RELEASE_HELD"); output.wait("HELD_RETIRED",15)
            require(not events(),"Explicit Hide held Space release leaked")
            send("SHOW_REFRESH"); output.wait("REFRESH_PRESS_READY",15)
            key(connection,space,1,0); sync(connection,0)
            send("REFRESH_HELD"); output.wait("REFRESH_READY",15)
            time.sleep(1.2)
            send("CHECK_REPEAT"); output.wait("REFRESH_HIDDEN",15)
            if legacy_mode:
                require(any(line.startswith("LEGACY_FILTERED before=") for line in output.lines),
                        "Missing actual-client legacy filtering witness")
            key(connection,space,0,0); sync(connection,0)
            send("RELEASE_REFRESH"); output.wait("REFRESH_RETIRED",15)
            require(not events(),"Refresh held Space pair leaked")
            require(grab_keyboard(connection,screen_root,0,1,1,0)==0,
                    "Foreign keyboard refusal fixture failed to acquire")
            send("SHOW_PARTIAL"); output.wait("PARTIAL_READY",15)
            mouse(*outside,True); send("PARTIAL_PRESS"); output.wait("HELD_PARTIAL",15)
            require(not events(),"Partial acquisition outside press leaked")
            mouse(*outside,False); send("PARTIAL_RELEASE"); output.wait("PARTIAL_RETIRED",15)
            require(not events(),"Partial acquisition outside release leaked")
            ungrab_keyboard(connection,0); sync(connection,0)
            mouse(*outside,True); mouse(*outside,False)
            require(events()==[4,5],"Partial acquisition failed to retire pointer grab")
            send("SHOW_QUEUED"); output.wait("QUEUED_READY",15)
            key(connection,space,1,0); sync(connection,0)
            send("QUEUED_PRESS"); output.wait("QUEUED_OPEN",15)
            time.sleep(0.5)
            send("CHECK_QUEUED_REPEAT"); output.wait("QUEUED_BLOCKED",15)
            key(connection,space,0,0); sync(connection,0)
            # A genuine up interval, not a same-timestamp legacy autorepeat pair.
            time.sleep(0.03)
            key(connection,space,1,0); key(connection,space,0,0); sync(connection,0)
            send("FRESH_PAIR"); output.wait("QUEUED_SELECTED",15)
            require(not events(),"Queued-first or fresh selection key leaked")
            key(connection,space,1,0); sync(connection,0)
            # This prior foreign press is not a promise to preserve its old pair.
            result["preheld_prior_events"] = events()
            send("SHOW_PREHELD"); output.wait("PREHELD_READY",15)
            key(connection,space,0,0); sync(connection,0)
            send("PREHELD_RELEASE"); output.wait("PREHELD_BLOCKED",15)
            events()
            key(connection,space,1,0); key(connection,space,0,0); sync(connection,0)
            send("PREHELD_FRESH"); output.wait("PREHELD_SELECTED",15)
            require(not events(), "Fresh preheld selection key leaked")
            send("CREATE_OWN_WINDOW"); output.wait("OWN_WINDOW_READY",15)
            witness = find_menu("Guiyom own input witness")
            deadline = time.monotonic()+5
            value = Attributes()
            while True:
                require(attrs(connection,witness,C.byref(value)), "Own witness unavailable")
                if value.map_state == 2: break
                require(time.monotonic()<deadline, "Own witness map timeout"); time.sleep(0.005)
            rows = [line.split() for line in output.lines if line.startswith("WITNESS_ROW ")]
            require(rows, "Own witness geometry missing")
            rx,ry,w,h = map(int,rows[-1][1:])
            ox,oy,child = I(),I(),U()
            require(translate(connection,witness,screen_root,rx+3*w//4,ry+h//2,
                              C.byref(ox),C.byref(oy),C.byref(child)), "Own witness translation failed")
            own_point = (ox.value,oy.value)
            result["own_window_point"] = list(own_point)
            result["own_window_native_extent"] = [value.width,value.height]
            require(w>0 and h>0 and rx>=0 and ry>=0 and rx+w<=value.width and ry+h<=value.height,
                    "Own witness row outside native extent")
            require(0<=own_point[0]<1280 and 0<=own_point[1]<720,
                    "Own witness click outside private screen")
            send("SHOW_OWN_WINDOW"); output.wait("OWN_MENU_READY",15)
            menu = find_menu()
            mr = Attributes()
            require(attrs(connection,menu,C.byref(mr)), "Ordinary menu extent unavailable")
            mx,my,child = I(),I(),U()
            require(translate(connection,menu,screen_root,0,0,C.byref(mx),C.byref(my),C.byref(child)),
                    "Ordinary menu translation failed")
            result["own_window_menu_rect"] = [mx.value,my.value,mr.width,mr.height]
            require(not (mx.value<=own_point[0]<mx.value+mr.width and
                         my.value<=own_point[1]<my.value+mr.height),
                    "Own witness click is covered by ordinary menu")
            require(motion(connection,-1,*own_point,0), "Own witness positioning failed")
            sync(connection,0)
            target = screen_root
            ancestry = []
            while target and len(ancestry)<16:
                ancestry.append(target)
                rr,child,mask = U(),U(),C.c_uint()
                xy = [I() for _ in range(4)]
                require(pointer(connection,target,C.byref(rr),C.byref(child),
                                *(C.byref(v) for v in xy),C.byref(mask)),
                        "Own witness pointer query failed")
                target = child.value
            result["own_window_pointer_ancestry"] = ancestry
            require(witness in ancestry and not target, "Pointer does not actually target own witness")
            mouse(*own_point,True); send("OWN_WINDOW_PRESS"); output.wait("OWN_WINDOW_HELD",15)
            mouse(*own_point,False); send("OWN_WINDOW_RELEASE"); output.wait("OWN_WINDOW_RETIRED",15)
            mouse(*own_point,True)
            send("OWN_WINDOW_FRESH_PRESS"); output.wait("OWN_WINDOW_FRESH_PRESSED",15)
            mouse(*own_point,False)
            send("OWN_WINDOW_FRESH_RELEASE"); output.wait("FOREIGN_READY",15)
            select(connection,witness,1<<21)
            set_focus(connection,witness,1,0); sync(connection,0)
            focused, revert = U(), I()
            get_focus(connection,C.byref(focused),C.byref(revert))
            require(focused.value == witness, "Foreign-grab witness lacks actual keyboard focus")
            events()
            send("FOREIGN_FOCUS"); output.wait("FOREIGN_FOCUS_ACK",15)
            alt = keycode(connection,0xffe9)
            sentinel = keycode(connection,0x61)
            require(alt and sentinel, "Alt/a keycodes unavailable")
            result["foreign_grab_reseed"] = []
            for down in (1,0):
                output.wait("FOREIGN_PHASE_READY",15)
                events(); focus_events.clear(); foreign_keys.clear()
                require(grab_keyboard(connection,owner,0,1,1,0)==0,
                        "Foreign reseed keyboard grab refused")
                sync(connection,0); events()
                require((10,1,witness,0) in focus_events,
                        "Missing real witness FocusOut/NotifyGrab")
                send("FOREIGN_GRABBED"); output.wait("FOREIGN_GRAB_ACK",15)
                key(connection,alt,down,0); sync(connection,0); events()
                require(foreign_keys == [(2 if down else 3,alt,owner,0)],
                        "Alt transition was not delivered exclusively to foreign grab owner")
                send("FOREIGN_TRANSITION"); output.wait("FOREIGN_TRANSITION_ACK",15)
                ungrab_keyboard(connection,0); sync(connection,0); events()
                require((9,2,witness,0) in focus_events,
                        "Missing real witness FocusIn/NotifyUngrab")
                send("FOREIGN_RETURNED"); output.wait("FOREIGN_RETURN_ACK",15)
                key(connection,sentinel,1,0); key(connection,sentinel,0,0); sync(connection,0)
                send("FOREIGN_SENTINEL"); output.wait("FOREIGN_SENTINEL_ACK",15)
                result["foreign_grab_reseed"].append({"alt_active":bool(down),
                    "native_focus_events":list(focus_events), "foreign_alt_events":list(foreign_keys)})
            output.wait("OWN_WINDOW_DONE",15)
            # Restore the external witness explicitly for the remaining keyboard
            # positive control; ordinary menus do not promise preserved focus.
            set_focus(connection,owner,1,0); sync(connection,0); events()
            send("SHOW_DESTROY"); output.wait("DESTROY_READY",15)
            watched_xid = find_menu()
            select(connection,watched_xid,1<<17); sync(connection,0)
            mouse(*outside,True); send("DESTROY_PRESS"); output.wait("HELD_DESTROYED",15)
            output.wait("NATIVE_DESTROY_QUEUED",15)
            deadline = time.monotonic()+5
            while not destroyed_seen:
                require(not events(),"Destroyed menu outside press leaked")
                require(time.monotonic()<deadline,"Exact native DestroyNotify missing")
                if not destroyed_seen: time.sleep(0.005)
            result["destroy_acknowledgment"] = {"xid":watched_xid,"native_destroy_seen":True}
            mouse(*outside,False); send("DESTROY_RELEASE"); output.wait("DESTROY_RETIRED",15)
            require(not events(),"Destroyed menu outside release leaked")
            mouse(*outside,True); mouse(*outside,False)
            require(events()==[4,5],"Destroyed owner failed pointer retirement positive control")
            focus, revert = U(), I()
            get_focus(connection,C.byref(focus),C.byref(revert))
            result["repeat_focus"] = {"actual":focus.value,"foreign_owner":owner}
            key(connection,space,1,0); sync(connection,0)
            repeated = []
            deadline = time.monotonic()+5
            while repeated.count(2)<2 and time.monotonic()<deadline:
                repeated.extend(events())
                if repeated.count(2)<2: time.sleep(0.005)
            key(connection,space,0,0); sync(connection,0)
            repeated.extend(events())
            result["repeat_positive_control"] = repeated
            require(repeated.count(2)>=2 and repeated[-1:]==[3],
                    "Private server did not actually generate held Space autorepeat")
        send("QUIT"); output.wait("DONE",15)
        require(native.wait(timeout=10)==0,"Native probe failed")
        require(server.poll() is None and (not with_wm or managed.alive()),
                "Owned support process exited before acceptance")
        result["support_processes_alive_at_acceptance"] = True
        result["passed"] = True
    except BaseException as error:
        result["error"] = repr(error)
        if output: result["native_tail"] = output.diagnostic_tail()
        raise
    finally:
        cleanup = []
        def settle(label, operation):
            try: operation()
            except BaseException as error: cleanup.append(label+": "+repr(error))
        if output: settle("output selector", output.selector.close)
        try: stop_owned(native)
        except BaseException as error: cleanup.append(repr(error))
        if native:
            for pipe in (native.stdin,native.stdout):
                if pipe: settle("native pipe", pipe.close)
        if connection:
            # All input below is confined to this owned server; release held
            # test inputs before terminating it, including failed handshakes.
            try:
                button(connection,1,0,0)
                key(connection,keycode(connection,0xff1b),0,0)
                key(connection,keycode(connection,0x20),0,0)
                key(connection,keycode(connection,0xffe9),0,0)
                if owner: destroy(connection,owner)
                sync(connection,0); close_display(connection)
            except BaseException as error: cleanup.append(repr(error))
        managed.stop(settle)
        try: stop_owned(server)
        except BaseException as error: cleanup.append(repr(error))
        for index, f in enumerate(files):
            settle("log "+str(index), f.close)
        if previous_auth is None: os.environ.pop("XAUTHORITY",None)
        else: os.environ["XAUTHORITY"] = previous_auth
        settle("authority file", lambda: auth.unlink(missing_ok=True))
        result["auth_removed"] = not auth.exists()
        result["processes_settled"] = all(p is None or p.poll() is not None
                                          for p in (native,server)+managed.children())
        if not result["auth_removed"] or not result["processes_settled"]:
            cleanup.append("Owned fixture did not settle")
        result["cleanup"] = cleanup
        if cleanup: result["passed"] = False
        result["logs"] = {p.name:hashlib.sha256(p.read_bytes()).hexdigest()
                          for p in workspace.iterdir() if p.name.endswith((".log",".stdout",".stderr"))}
        (workspace/"result.json").write_text(json.dumps(result,indent=2)+"\n")
    require(result["passed"],"Native acceptance cleanup failed")

if __name__ == "__main__": main()
