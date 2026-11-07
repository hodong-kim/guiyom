#!/usr/bin/env python3
"""Bounded actual-Demo native transition witness on an exclusively owned display."""
import sys
sys.dont_write_bytecode = True
import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
import re
import signal
import shutil
import stat
import subprocess
import time

from dd08_native_xcb_scale import XSettingsOwner, launch_xvfb
from dd08_window_capacity import settle_owned_group
import dd08_window_retained as retained

ROOT = Path(__file__).resolve().parents[2]
MAX_SEQUENCE = 6000
MAX_LINE = 64
MAX_LOG = 8 * 1024**2
DPI = (96, 96, 192, 192, 192, 96)


def no_alias(path, root):
    relative = path.relative_to(root)
    if '..' in relative.parts or root.is_symlink():
        raise RuntimeError('IPC path escapes or aliases its owner')
    current = root
    for part in relative.parts:
        current /= part
        if current.is_symlink():
            raise RuntimeError('Symlinked IPC component')


def read_message(path, sequence, dpi):
    if not path.is_file() or path.is_symlink() or path.stat().st_size > MAX_LINE:
        raise RuntimeError('Invalid or oversized IPC message')
    with path.open('rb') as stream:
        data = stream.read(MAX_LINE + 1)
    expected = f'{sequence}|{dpi}\n'.encode('ascii')
    if data != expected:
        raise RuntimeError('Malformed or incorrect IPC message')
    return data


class Handshake:
    """Immutable, sequential request/ack evidence; only this owner writes acks."""
    def __init__(self, directory, owner):
        self.directory = directory
        self.owner = owner
        self.sequence = 0
        self.records = []

    def poll(self):
        no_alias(self.directory, ROOT)
        names = {p.name for p in self.directory.iterdir()}
        expected = {f'{kind}-{n}.txt' for n in range(1, self.sequence + 1)
                    for kind in ('request', 'ack')}
        next_sequence = self.sequence + 1
        request = f'request-{next_sequence}.txt'
        temporary = f'request-{next_sequence}.tmp'
        if not expected <= names or names - expected - {request, temporary}:
            raise RuntimeError('Missing, duplicate, skipped or extraneous IPC sequence')
        for name in names - expected:
            path = self.directory / name
            try:
                info = path.lstat()
            except FileNotFoundError:
                if name == temporary:
                    return False  # Producer atomically renamed its temporary.
                raise
            if not stat.S_ISREG(info.st_mode) or info.st_size > MAX_LINE:
                raise RuntimeError('Invalid IPC entry')
        if request not in names:
            return False
        if (temporary in names and (self.directory / temporary).exists()) or next_sequence > MAX_SEQUENCE:
            raise RuntimeError('Invalid committed IPC sequence')
        dpi = DPI[(next_sequence - 1) % len(DPI)]
        read_message(self.directory / request, next_sequence, dpi)
        ack = self.directory / f'ack-{next_sequence}.txt'
        pending = ack.with_suffix('.tmp')
        if ack.exists() or pending.exists() or ack.is_symlink() or pending.is_symlink():
            raise RuntimeError('Acknowledgement already exists')
        packet = self.owner.publish(1, dpi)
        with pending.open('xb') as stream:
            stream.write(f'{next_sequence}|{dpi}\n'.encode('ascii'))
            stream.flush()
            os.fsync(stream.fileno())
        if ack.exists() or ack.is_symlink():
            raise RuntimeError('Acknowledgement appeared during publication')
        pending.rename(ack)
        self.sequence = next_sequence
        self.records.append(dict(sequence=next_sequence, dpi=dpi, packet_sha256=packet))
        return True

    def verify_final(self):
        no_alias(self.directory, ROOT)
        names = {p.name for p in self.directory.iterdir()}
        expected = {f'{kind}-{n}.txt' for n in range(1, self.sequence + 1)
                    for kind in ('request', 'ack')}
        if names != expected:
            raise RuntimeError('Incomplete IPC transcript')
        for n in range(1, self.sequence + 1):
            for kind in ('request', 'ack'):
                read_message(self.directory / f'{kind}-{n}.txt', n, DPI[(n - 1) % 6])


# This is the fixed current Demo constructor census, not a generic tree validator.
PAGES = ('OVERVIEW_PAGE', 'BASICS_PAGE', 'TEXT_EDITOR_PAGE', 'SELECTION_PAGE',
         'PROGRESS_SCROLL_PAGE', 'LIST_PAGE', 'IMAGES_PAGE', 'LAYOUTS_PAGE',
         'MENUS_DIALOGS_PAGE', 'THEME_PAGE', 'TAB_VIEW_PAGE', 'FRAMEWORK_PAGE')
THEMES = ('LIGHT', 'DARK', 'DARK', 'DARK', 'LIGHT', 'ORIGINAL')


def numbers(values):
    if any(not re.fullmatch(r'[0-9]+', x) or len(x) > 20 for x in values):
        raise RuntimeError('Invalid transition numeric field')
    result = tuple(map(int, values))
    if any(x > 2**64 - 1 for x in result):
        raise RuntimeError('Transition numeric overflow')
    return result


def parse_output(text, records, duration, min_cycles, cost_mode=None):
    """Validate the complete fixed campaign; capacity refusal is never warm success."""
    lines = [line for line in text.splitlines() if line.startswith('DD08_TRANSITION_')]
    if not lines or lines[-1] != 'DD08_TRANSITION_PASS' or text.splitlines()[-1] != lines[-1]:
        raise RuntimeError('Missing terminal cleanup success')
    cursor = 0
    def take(marker, count):
        nonlocal cursor
        if cursor >= len(lines):
            raise RuntimeError('Incomplete transition transcript')
        parts = [x.strip() for x in lines[cursor].split('|')]
        cursor += 1
        if parts[0] != marker or len(parts) != count + 1:
            raise RuntimeError('Unexpected transition marker/order')
        return parts[1:]
    if cost_mode not in (None, 'cpu', 'retained'):
        raise ValueError('Unknown cost observation mode')
    if cost_mode is not None:
        if (duration, min_cycles) != (0, 3):
            raise ValueError('Cost modes require exactly three cycles')
        if take('DD08_TRANSITION_COST', 3) != [cost_mode.upper(), '3', '128']:
            raise RuntimeError('Incorrect cost workload declaration')
    cpu_batches, heap_phases, native_wall = [], [], []
    def cpu_for(seq, page):
        batches = []
        while cursor < len(lines) and lines[cursor].startswith('DD08_TRANSITION_CPU|'):
            fields = take('DD08_TRANSITION_CPU', 7)
            number = numbers(fields[:1])[0]
            calls, cpu, resolution = numbers(fields[4:])
            if (cost_mode != 'cpu' or number != seq or fields[1] != page or
                    fields[2] not in ('POST_LEGACY_PREPARE', 'SETTLE', 'WARM') or
                    fields[3] not in ('ADMITTED', 'REFUSED') or not resolution):
                raise RuntimeError('Invalid CPU batch identity or clock')
            batches.append(dict(sequence=seq, page=page, phase=fields[2],
                                outcome=fields[3], calls=calls, cpu_ns=cpu,
                                resolution_ns=resolution, below_resolution=cpu < resolution))
        return batches
    def validate_cpu(batches, result, settles=None):
        if cost_mode != 'cpu':
            if batches:
                raise RuntimeError('CPU data in non-CPU run')
            return
        admitted = result == 'ADMITTED'
        phases = [row['phase'] for row in batches]
        allowed = (['POST_LEGACY_PREPARE', 'WARM'],
                   ['POST_LEGACY_PREPARE', 'SETTLE', 'WARM']) if admitted else (['POST_LEGACY_PREPARE'],)
        if phases not in allowed:
            raise RuntimeError('Missing, duplicate or forbidden CPU phase')
        if settles is not None and ('SETTLE' in phases) != bool(settles):
            raise RuntimeError('CPU settlement differs from actual page result')
        for row in batches:
            if row['outcome'] != ('ADMITTED' if admitted else 'REFUSED') or row['calls'] != (128 if row['phase'] == 'WARM' else 1):
                raise RuntimeError('Incorrect CPU call count or result')
        cpu_batches.extend(batches)
    def heap_for(phase, cycle, seq, census=None, result=None):
        fields = take('DD08_TRANSITION_HEAP', 7)
        if fields[:3] != [phase, str(cycle), str(seq)]:
            raise RuntimeError('Incorrect heap phase order')
        if phase == 'application-closed':
            if fields[3:] != ['-1', '-1', '-1', 'CLOSED']:
                raise RuntimeError('Closed heap phase must not expose stale census')
        else:
            desc, rows, axes = numbers(fields[3:6])
            if desc != 466 + rows or rows > 256 or axes != 16:
                raise RuntimeError('Invalid heap census')
            if census is not None and (desc, rows, axes) != census:
                raise RuntimeError('Heap endpoint differs from restored census')
            if fields[6] != (result if result else 'NATIVE'):
                raise RuntimeError('Incorrect heap outcome')
        heap_phases.append(dict(phase=phase, cycle=cycle, sequence=seq,
                                fields=fields, snapshot=heap_snapshot_name(phase, cycle)))
    admitted = refused = max_desc = sequence = cycle = elapsed = 0
    original = None
    states = []
    if cost_mode == 'retained':
        heap_for('native-ready', 0, 0)
    while cursor < len(lines) and lines[cursor].startswith('DD08_TRANSITION_REQUEST|'):
        cycle += 1
        if cycle > 1000:
            raise RuntimeError('Campaign cycle limit exceeded')
        for state in range(1, 7):
            sequence += 1
            req = numbers(take('DD08_TRANSITION_REQUEST', 2))
            if req != (sequence, DPI[state - 1]) or sequence > len(records):
                raise RuntimeError('Request transcript mismatch')
            if (records[sequence - 1]['sequence'], records[sequence - 1]['dpi']) != req:
                raise RuntimeError('Acknowledged request mismatch')
            fields = take('DD08_TRANSITION_STATE', 15)
            seq, cyc, st = numbers(fields[:3])
            theme = fields[3]
            dpi, rw, rh, ow, oh, dn, dd, tn, td, fn, fd = numbers(fields[4:])
            if (seq, cyc, st, theme, dpi) != (sequence, cycle, state, THEMES[state - 1], DPI[state - 1]):
                raise RuntimeError('Incorrect state request')
            if not all((rw, rh, ow, oh, dn, dd, tn, td, fn, fd)):
                raise RuntimeError('Invalid observed dimensions/scales')
            if original is None:
                original = (rw, rh)
            desired = (640, 480) if state == 4 else (1200, 900) if state == 5 else original
            if ((rw, rh) != desired or (ow, oh) != desired or dn != dd or
                    tn * 96 != td * dpi or fn * 96 != fd * dpi):
                raise RuntimeError('Native observed state differs from request')
            if cost_mode is not None:
                wall = numbers(take('DD08_TRANSITION_WALL', 2))
                if wall[0] != sequence:
                    raise RuntimeError('Incorrect native readiness wall sequence')
                native_wall.append(dict(sequence=sequence, elapsed_ns=wall[1]))
            page_rows = []
            for page in PAGES:
                batches = cpu_for(sequence, page)
                row = take('DD08_TRANSITION_PAGE', 8)
                pseq = numbers(row[:1])[0]
                desc, pool, axes, settles, warms = numbers(row[3:])
                if pseq != sequence or row[1] != page or desc != 466 + pool or pool > 256 or axes != 16:
                    raise RuntimeError('Incorrect page or actual census')
                if row[2] == 'ADMITTED':
                    if desc > 512 or settles > 1 or warms != (128 if cost_mode else 3):
                        raise RuntimeError('Invalid admitted page')
                    admitted += 1
                elif row[2] == 'CAPACITY_REFUSED':
                    if desc <= 512 or settles != 0 or warms != 0:
                        raise RuntimeError('Unjustified refusal or false warm success')
                    refused += 1
                else:
                    raise RuntimeError('Unknown admission result')
                validate_cpu(batches, row[2], settles)
                max_desc = max(max_desc, desc)
                page_rows.append(row)
            states.append(dict(sequence=sequence, state=state, fields=fields, pages=page_rows))
        restored_batches = cpu_for(sequence, 'OVERVIEW_RESTORED')
        restored = take('DD08_TRANSITION_RESTORED', 6)
        cyc, seq, desc, pool, axes = numbers(restored[:5])
        if (cyc, seq) != (cycle, sequence) or desc != 466 + pool or pool > 256 or axes != 16:
            raise RuntimeError('Invalid restored census')
        if restored[5] != ('CAPACITY_REFUSED' if desc > 512 else 'ADMITTED'):
            raise RuntimeError('Invalid restored admission')
        validate_cpu(restored_batches, restored[5])
        max_desc = max(max_desc, desc)
        axes_rows = []
        for ordinal in range(1, axes + 1):
            axis = numbers(take('DD08_TRANSITION_RESTORED_AXIS', 7))
            if axis[:2] != (cycle, ordinal):
                raise RuntimeError('Missing or reordered restored axis')
            axes_rows.append(axis)
        states[-1]['restored_axes'] = axes_rows
        if cost_mode == 'retained':
            heap_for('restored', cycle, sequence, (desc, pool, axes), restored[5])
        summary = numbers(take('DD08_TRANSITION_CYCLE', 6))
        if summary[:2] != (cycle, sequence) or summary[2] < elapsed or summary[3:] != (admitted, refused, max_desc):
            raise RuntimeError('Incorrect cycle totals')
        elapsed = summary[2]
    done = numbers(take('DD08_TRANSITION_DONE', 6))
    if done != (cycle, sequence, elapsed, admitted, refused, max_desc):
        raise RuntimeError('Incorrect terminal campaign totals')
    if cost_mode == 'retained':
        heap_for('application-closed', cycle, sequence)
    take('DD08_TRANSITION_PASS', 0)
    if cursor != len(lines) or sequence != len(records) or cycle < min_cycles or elapsed < duration * 10**9:
        raise RuntimeError('Incomplete declared campaign')
    if cost_mode is not None and (cycle, sequence) != (3, 18):
        raise RuntimeError('Cost mode must run exactly three complete cycles')
    if cost_mode is None and duration == 0 and cycle != 1:
        raise RuntimeError('Correctness mode must run exactly one cycle')
    return dict(cycles=cycle, transitions=sequence, admitted=admitted, capacity_refused=refused,
                max_descendants=max_desc, active_elapsed_ns=elapsed, states=states,
                native_wall=native_wall, cpu_batches=cpu_batches, heap_phases=heap_phases)


def heap_snapshot_name(phase, cycle):
    return ('restored-' + str(cycle) if phase == 'restored' else phase) + '.massif'


HEAP_SNAPSHOTS = ('native-ready.massif', 'restored-1.massif', 'restored-2.massif',
                  'restored-3.massif', 'application-closed.massif')


def check_heap_budget(output, final=False):
    files = list(output.glob('*.massif'))
    if len(files) > 5 or any(file.name not in HEAP_SNAPSHOTS for file in files):
        raise RuntimeError('Unexpected transition heap snapshot')
    if final and {file.name for file in files} != set(HEAP_SNAPSHOTS):
        raise RuntimeError('Incomplete transition heap snapshots')
    total = 0
    for file in files:
        no_alias(file, ROOT)
        if not file.is_file() or file.is_symlink():
            raise RuntimeError('Invalid transition heap snapshot')
        size = file.stat().st_size
        total += size
        if size > retained.DEMO_SNAPSHOT_BYTES or total > retained.DEMO_SNAPSHOT_TOTAL_BYTES:
            raise RuntimeError('Transition heap snapshot budget exceeded')
    for name, limit in (('lifetime.out', 128 * 1024**2), ('valgrind.log', MAX_LOG)):
        file = output / name
        if file.exists() or file.is_symlink():
            no_alias(file, ROOT)
            if file.is_symlink() or not file.is_file() or file.stat().st_size > limit:
                raise RuntimeError('Invalid or oversized profiler output')
        elif final:
            raise RuntimeError('Missing profiler output')


def bounded_text(path, maximum):
    with path.open('rb') as stream:
        raw = stream.read(maximum + 1)
    if len(raw) > maximum:
        raise RuntimeError('Profiler output grew beyond budget')
    return raw.decode('utf-8', errors='strict')


def collect_heap(output, observations):
    check_heap_budget(output, final=True)
    phases = observations['heap_phases']
    if tuple(row['snapshot'] for row in phases) != HEAP_SNAPSHOTS:
        raise RuntimeError('Heap file order differs from phase protocol')
    evidence = []
    for row in phases:
        path = output / row['snapshot']
        digest = retained.digest(path)
        parsed = retained.parse_massif_snapshot(bounded_text(path, retained.DEMO_SNAPSHOT_BYTES))
        if retained.digest(path) != digest:
            raise RuntimeError('Heap snapshot changed while parsing')
        evidence.append(dict(**row, sha256=digest, massif=parsed))
    restored = evidence[1:4]
    differences = []
    for earlier, later in zip(restored, restored[1:]):
        earlier_state = observations['states'][earlier['sequence'] - 1]
        later_state = observations['states'][later['sequence'] - 1]
        # Ignore axis revision/sequence counters; compare actual restored values.
        state_equal = (earlier['fields'][3:] == later['fields'][3:] and
                       earlier_state['fields'][3:] == later_state['fields'][3:] and
                       [a[1:2] + a[3:] for a in earlier_state['restored_axes']] ==
                       [a[1:2] + a[3:] for a in later_state['restored_axes']])
        differences.append(dict(from_cycle=earlier['cycle'], to_cycle=later['cycle'],
                                same_observed_restored_state=state_equal,
                                requested_live_delta=later['massif']['requested_live_bytes'] - earlier['massif']['requested_live_bytes'],
                                estimated_overhead_delta=later['massif']['estimated_overhead_bytes'] - earlier['massif']['estimated_overhead_bytes']))
    lifetime = output / 'lifetime.out'
    lifetime_hash = retained.digest(lifetime)
    samples = retained.recorded_heap_samples(bounded_text(lifetime, 128 * 1024**2))
    if retained.digest(lifetime) != lifetime_hash:
        raise RuntimeError('Lifetime profile changed while parsing')
    return dict(phases=evidence, restored_differences=differences,
                lifetime=dict(path='lifetime.out', sha256=lifetime_hash, **samples),
                qualification='Whole-process requested-live endpoints and separately estimated overhead; no within-state warm heap delta, exact peak, RSS or leak-freedom claim. Growth may include changed pools and process/runtime caches; no numerical pass threshold.')


def managed_sources():
    result = retained.demo_source_state()
    for name in ('tools/testing/dd08_demo_transition.py', 'tests/test_dd08_demo_transition.py'):
        path = ROOT / name
        no_alias(path, ROOT)
        if not path.is_file():
            raise RuntimeError('Missing transition source input')
        result[name] = retained.digest(path)
    return result


def run(binary, profile, output, duration, min_cycles, cost_mode=None, valgrind="valgrind"):
    if cost_mode not in (None, 'cpu', 'retained'):
        raise ValueError('Unknown cost observation mode')
    if ((cost_mode is None and (duration, min_cycles) not in ((0, 1), (300, 3))) or
            (cost_mode is not None and (duration, min_cycles) != (0, 3))):
        raise ValueError('Only declared functional or fixed three-cycle cost workloads are supported')
    binary = binary.absolute()
    retained.validate_binary(binary, profile, 'demo')
    no_alias(binary, ROOT)
    output = output.absolute()
    if not output.is_relative_to(ROOT / 'build'):
        raise ValueError('Campaign evidence must be under project build/')
    no_alias(output, ROOT)
    output.mkdir(mode=0o700)
    ipc = output / 'ipc'
    ipc.mkdir(mode=0o700)
    path = output / 'receipt.json'
    receipt = dict(passed=False, profile=profile, duration_seconds=duration, min_cycles=min_cycles, cost_mode=cost_mode,
                   runner_pid=os.getpid(), runner_started_utc=datetime.datetime.now(datetime.timezone.utc).isoformat(),
                   cleanup_errors=[], test_exit=None, xvfb_exit=None,
                   dependency_scope='Installed dependency hashes are fenced by the outer qualification supervisor.',
                   metric_scope='Active campaign wall includes native dispatch, control, snapshots and checks; not pure-call CPU or input-to-paint latency.')
    if cost_mode is not None:
        receipt['metric_scope'] = (
            'Native readiness wall spans public requests, IPC, real dispatch and strict readiness proof; not input-to-paint latency. '
            + ('Caller-thread CPU intervals separate post-Legacy invalidated prepare, optional settlement, and warm128 loop/checks; include clock/control overhead, not first native transition cost or pure function time. Snapshots/output excluded. Zero/below-resolution values retained; no speedup claim.'
               if cost_mode == 'cpu' else
               'Instrumented wall is diagnostic only. Five whole-process requested-live endpoints in one Window; no within-state warm heap comparison, exact peak, RSS, leak-freedom or 300-second duration claim.'))
    retained.write_receipt(path, receipt)
    server = child = owner = None
    previous = {}
    handshake = None
    def cancel(signum, _frame):
        receipt['interrupted_signal'] = signum
    def identity():
        return dict(branch=subprocess.check_output(['git', 'branch', '--show-current'], cwd=ROOT, text=True).strip(),
                    head=subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip(),
                    status=subprocess.check_output(['git', 'status', '--porcelain=v1', '--untracked-files=all'], cwd=ROOT, text=True))
    try:
        for sig in (signal.SIGINT, signal.SIGTERM):
            previous[sig] = signal.signal(sig, cancel)
        source = managed_sources()
        binary_hash = retained.digest(binary)
        asset_state = retained.demo_asset_state(binary)
        original_identity = identity()
        profiler = None
        if cost_mode == 'retained':
            executable = shutil.which(valgrind)
            if executable is None:
                raise RuntimeError('Installed Valgrind is required')
            profiler = Path(executable).resolve(strict=True)
            if not profiler.is_file():
                raise RuntimeError('Invalid profiler executable')
            receipt['profiler'] = dict(path=str(profiler), sha256=retained.digest(profiler))
        receipt.update(source_sha256=source, binary_sha256=binary_hash,
                       runtime_assets=asset_state, identity=original_identity)
        env = os.environ.copy()
        for key in tuple(env):
            if key.startswith(('GUIYOM_DD08_', 'GUIYOM_NATIVE_')):
                env.pop(key)
        for key in ('DISPLAY', 'WAYLAND_DISPLAY', 'XAUTHORITY', 'DBUS_SESSION_BUS_ADDRESS',
                    'DBUS_SESSION_BUS_PID', 'SESSION_MANAGER'):
            env.pop(key, None)
        for key, name in (('HOME', 'home'), ('XDG_CONFIG_HOME', 'config'), ('XDG_DATA_HOME', 'data'),
                          ('XDG_CACHE_HOME', 'cache'), ('XDG_RUNTIME_DIR', 'runtime'), ('TMPDIR', 'tmp')):
            directory = output / name
            directory.mkdir(mode=0o700)
            env[key] = str(directory)
        env.update(TMP=env['TMPDIR'], TEMP=env['TMPDIR'], PYTHONDONTWRITEBYTECODE='1',
                   NO_AT_BRIDGE='1', XDG_SESSION_TYPE='x11', GUIYOM_DD08_TRANSITION_DIR=str(ipc))
        with (output / 'xvfb.log').open('xb') as xlog, (output / 'stdout.log').open('xb') as stdout:
            if 'interrupted_signal' in receipt:
                raise RuntimeError('Campaign cancelled before launch')
            server, display = launch_xvfb(xlog)
            receipt.update(xvfb_pid=server.pid, display=display,
                           xvfb_started_utc=datetime.datetime.now(datetime.timezone.utc).isoformat())
            retained.write_receipt(path, receipt)
            owner = XSettingsOwner(display, 1, 96)
            handshake = Handshake(ipc, owner)
            env['DISPLAY'] = display
            if managed_sources() != source or retained.digest(binary) != binary_hash or retained.demo_asset_state(binary) != asset_state:
                raise RuntimeError('Campaign inputs changed before launch')
            if profiler is not None and retained.digest(profiler) != receipt['profiler']['sha256']:
                raise RuntimeError('Profiler changed before launch')
            command = [str(binary), '--dd08-demo-transition-probe' if duration == 0 else '--dd08-demo-transition-campaign']
            if cost_mode is not None:
                command = [str(binary), '--dd08-demo-transition-' + ('cpu' if cost_mode == 'cpu' else 'retained') + '-probe']
                if cost_mode == 'retained':
                    env['GUIYOM_DD08_MASSIF_DIR'] = str(output)
                    command = [str(profiler), '--tool=massif', '--time-unit=B', '--threshold=0.1',
                               '--depth=64', '--stacks=no', '--max-snapshots=100', '--detailed-freq=100',
                               '--vgdb=no', '--massif-out-file=' + str(output / 'lifetime.out'),
                               '--log-file=' + str(output / 'valgrind.log'), *command]
            receipt['command'] = command
            child = subprocess.Popen(command, cwd=ROOT, env=env, stdin=subprocess.DEVNULL,
                                     stdout=stdout, stderr=subprocess.STDOUT, start_new_session=True)
            receipt.update(native_child_pid=child.pid,
                           native_child_started_utc=datetime.datetime.now(datetime.timezone.utc).isoformat())
            retained.write_receipt(path, receipt)
            deadline = time.monotonic() + 900
            while child.poll() is None:
                if 'interrupted_signal' in receipt:
                    raise RuntimeError('Campaign cancelled')
                if time.monotonic() >= deadline:
                    raise RuntimeError('Campaign watchdog exceeded')
                if server.poll() is not None:
                    raise RuntimeError('Owned Xvfb exited')
                for name in ('stdout.log', 'xvfb.log'):
                    if (output / name).stat().st_size > MAX_LOG:
                        raise RuntimeError('Campaign output budget exceeded')
                if cost_mode == 'retained':
                    check_heap_budget(output)
                handshake.poll()
                time.sleep(.05)
            receipt['test_exit'] = child.returncode
        if child.returncode != 0:
            raise RuntimeError('Campaign child failed')
        handshake.verify_final()
        for name in ('stdout.log', 'xvfb.log'):
            log = output / name
            if log.is_symlink() or not log.is_file() or log.stat().st_size > MAX_LOG:
                raise RuntimeError('Invalid final campaign log')
        with (output / 'stdout.log').open('rb') as stream:
            raw = stream.read(MAX_LOG + 1)
        if len(raw) > MAX_LOG:
            raise RuntimeError('Final campaign log budget exceeded')
        text = raw.decode('utf-8', errors='strict')
        if cost_mode is None:
            receipt['observations'] = parse_output(text, handshake.records, duration, min_cycles)
        else:
            receipt['observations'] = parse_output(text, handshake.records, duration, min_cycles, cost_mode)
        if cost_mode == 'retained':
            receipt['heap_evidence'] = collect_heap(output, receipt['observations'])
        elif list(output.glob('*.massif')):
            raise RuntimeError('Unexpected heap evidence in unprofiled run')
        receipt['requests'] = handshake.records
        receipt['passed'] = True
    except BaseException as error:
        receipt['error'] = repr(error)
    finally:
        owned, child = child, None
        if owned is not None:
            try:
                receipt['test_cleanup_exit'] = settle_owned_group(owned)
                if receipt['test_cleanup_exit'] != 0:
                    receipt['cleanup_errors'].append('nonzero child cleanup exit')
            except BaseException as error:
                receipt['cleanup_errors'].append('child: ' + repr(error))
        owned, owner = owner, None
        if owned is not None:
            try:
                owned.close()
            except BaseException as error:
                receipt['cleanup_errors'].append('XSettings: ' + repr(error))
        owned, server = server, None
        if owned is not None:
            try:
                receipt['xvfb_exit'] = settle_owned_group(owned)
                # Xvfb is deliberately terminated after the measured child.
                if receipt['xvfb_exit'] not in (0, -signal.SIGTERM):
                    receipt['cleanup_errors'].append('unexpected Xvfb cleanup exit')
            except BaseException as error:
                receipt['cleanup_errors'].append('Xvfb: ' + repr(error))
        try:
            if 'source_sha256' in receipt:
                receipt['sources_unchanged'] = managed_sources() == receipt['source_sha256']
                receipt['binary_unchanged'] = retained.digest(binary) == receipt['binary_sha256']
                receipt['runtime_assets_unchanged'] = retained.demo_asset_state(binary) == receipt['runtime_assets']
                receipt['identity_unchanged'] = identity() == receipt['identity']
            if 'profiler' in receipt:
                receipt['profiler_unchanged'] = retained.digest(Path(receipt['profiler']['path'])) == receipt['profiler']['sha256']
                if not receipt['profiler_unchanged']:
                    raise RuntimeError('Profiler executable changed')
                if receipt['passed']:
                    final_heap = collect_heap(output, receipt['observations'])
                    if final_heap != receipt['heap_evidence']:
                        raise RuntimeError('Heap evidence changed after cleanup')
            if handshake is not None and receipt['passed']:
                handshake.verify_final()
            receipt['log_sha256'] = {name: retained.digest(output / name) for name in ('stdout.log', 'xvfb.log', 'valgrind.log') if (output / name).is_file()}
        except BaseException as error:
            receipt['cleanup_errors'].append('final input fence: ' + repr(error))
        if receipt['cleanup_errors'] or 'interrupted_signal' in receipt or not all(receipt.get(key, False) for key in
                ('sources_unchanged', 'binary_unchanged', 'runtime_assets_unchanged', 'identity_unchanged')):
            receipt['passed'] = False
        try:
            retained.write_receipt(path, receipt)
            if 'interrupted_signal' in receipt and receipt['passed']:
                receipt['passed'] = False
                retained.write_receipt(path, receipt)
        finally:
            for sig, handler in previous.items():
                signal.signal(sig, handler)
    if not receipt['passed']:
        raise RuntimeError('Transition campaign failed; inspect ' + str(path))
    return receipt


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--binary', type=Path, required=True)
    parser.add_argument('--profile', choices=('debug', 'release'), required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--duration-seconds', type=int, choices=(0, 300), required=True)
    parser.add_argument('--min-cycles', type=int, choices=(1, 3), required=True)
    parser.add_argument('--cost-mode', choices=('cpu', 'retained'))
    parser.add_argument('--valgrind', default='valgrind')
    args = parser.parse_args()
    run(args.binary, args.profile, args.output, args.duration_seconds, args.min_cycles, args.cost_mode, args.valgrind)


if __name__ == '__main__':
    main()
