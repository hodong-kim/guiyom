"""Pure tests of bounded transition protocol and acceptance, without X11."""
import sys
sys.dont_write_bytecode = True
from pathlib import Path
import tempfile
import contextlib
import json
import struct
import hashlib
import unittest
from unittest.mock import Mock, patch
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools/testing'))
import dd08_demo_transition as runner


def transcript(cycles=1, elapsed=0, refused=False):
    lines = []
    records = []
    admitted = refusals = sequence = 0
    desc = 513 if refused else 481
    rows = desc - 466
    for cycle in range(1, cycles + 1):
        for state in range(1, 7):
            sequence += 1
            dpi = runner.DPI[state - 1]
            lines.append(f'DD08_TRANSITION_REQUEST|{sequence}|{dpi}')
            records.append(dict(sequence=sequence, dpi=dpi))
            width, height = (640, 480) if state == 4 else (1200, 900) if state == 5 else (800, 600)
            scale = dpi // 96
            lines.append(f'DD08_TRANSITION_STATE|{sequence}|{cycle}|{state}|{runner.THEMES[state-1]}|{dpi}|{width}|{height}|{width}|{height}|1|1|{scale}|1|{scale}|1')
            for page in runner.PAGES:
                status = 'CAPACITY_REFUSED' if refused else 'ADMITTED'
                lines.append(f'DD08_TRANSITION_PAGE|{sequence}|{page}|{status}|{desc}|{rows}|16|0|{0 if refused else 3}')
                if refused:
                    refusals += 1
                else:
                    admitted += 1
        lines.append(f'DD08_TRANSITION_RESTORED|{cycle}|{sequence}|{desc}|{rows}|16|{status}')
        for ordinal in range(1,17):
            lines.append(f'DD08_TRANSITION_RESTORED_AXIS|{cycle}|{ordinal}|1|0|100|200|1')
        lines.append(f'DD08_TRANSITION_CYCLE|{cycle}|{sequence}|{elapsed}|{admitted}|{refusals}|{desc}')
    lines.append(f'DD08_TRANSITION_DONE|{cycles}|{sequence}|{elapsed}|{admitted}|{refusals}|{desc}')
    lines.append('DD08_TRANSITION_PASS')
    return '\n'.join(lines) + '\n', records


class XSettingsPacketTests(unittest.TestCase):
    def test_each_setting_tracks_its_last_value_change_serial(self):
        packets = []
        synchronizations = []

        class FakeXlib:
            def XChangeProperty(self, display, window, prop, kind, fmt, mode, data, count):
                packets.append(bytes(data[:count]))

            def XSync(self, display, discard):
                synchronizations.append((display, discard))

        # Bypass native ownership construction only in this pure packet test.
        owner = runner.XSettingsOwner.__new__(runner.XSettingsOwner)
        owner.xlib = FakeXlib()
        owner.display = 10
        owner.window = 20
        owner.settings_type = 30
        owner.serial = 0
        owner.setting_changes = {}
        digests = [owner.publish(1, 96), owner.publish(1, 192), owner.publish(1, 192)]
        self.assertEqual(owner.serial, 3)
        self.assertEqual(synchronizations, [(10, 0), (10, 0), (10, 0)])
        self.assertEqual(len(packets), 3)
        for serial, (packet, dpi, digest) in enumerate(zip(packets, (96, 192, 192), digests), 1):
            self.assertEqual(struct.unpack_from('<BxxxII', packet), (0, serial, 2))
            offset = 12
            settings = []
            for _ in range(2):
                kind, padding, length = struct.unpack_from('<BBH', packet, offset)
                self.assertEqual((kind, padding), (0, 0))
                offset += 4
                name = packet[offset:offset + length].decode('ascii')
                offset += length
                alignment = -length % 4
                self.assertEqual(packet[offset:offset + alignment], b'\0' * alignment)
                offset += alignment
                changed, value = struct.unpack_from('<Ii', packet, offset)
                offset += 8
                settings.append((name, changed, value))
            self.assertEqual(offset, len(packet))
            self.assertEqual(settings, [
                ('Gdk/WindowScalingFactor', 1, 1),
                ('Gdk/UnscaledDPI', min(serial, 2), dpi * 1024),
            ])
            self.assertEqual(digest, hashlib.sha256(packet).hexdigest())


class ParserTests(unittest.TestCase):
    def test_one_cycle(self):
        text, records = transcript()
        result = runner.parse_output(text, records, 0, 1)
        self.assertEqual((result['cycles'], result['admitted']), (1, 72))

    def test_duration_and_minimum_cycles(self):
        for cycles, elapsed, accepted in ((3, 300*10**9, True), (2, 300*10**9, False), (3, 299*10**9, False)):
            text, records = transcript(cycles, elapsed)
            if accepted:
                self.assertEqual(runner.parse_output(text, records, 300, 3)['transitions'], 18)
            else:
                with self.assertRaises(RuntimeError):
                    runner.parse_output(text, records, 300, 3)

    def test_narrow_state_respects_actual_demo_minimum(self):
        text, records = transcript()
        # The actual Demo installs a 640x480 client minimum. A requested or
        # observed 480x360 state must not qualify as this campaign's narrow lane.
        marker = '|640|480|640|480|'
        self.assertEqual(text.count(marker), 1)
        for replacement in ('|480|360|480|360|', '|640|480|480|360|'):
            with self.subTest(replacement=replacement), self.assertRaises(RuntimeError):
                runner.parse_output(text.replace(marker, replacement, 1), records, 0, 1)

    def test_capacity_is_not_warm(self):
        text, records = transcript(refused=True)
        result = runner.parse_output(text, records, 0, 1)
        self.assertEqual((result['capacity_refused'], result['admitted']), (72, 0))
        for bad in (text.replace('|16|0|0', '|16|0|3', 1), text.replace('|513|47|', '|512|46|', 1)):
            with self.assertRaises(RuntimeError):
                runner.parse_output(bad, records, 0, 1)

    def test_protocol_and_observation_failures(self):
        text, records = transcript()
        changes = [text.replace('REQUEST|1|96', 'REQUEST|2|96', 1),
                   text.replace('STATE|1|1|1|LIGHT', 'STATE|1|1|1|DARK', 1),
                   text.replace('|800|600|800|600|', '|800|600|799|600|', 1),
                   text.replace('|1|1|2|1|2|1', '|1|1|1|1|2|1', 1),
                   text.replace('|1|1|2|1|2|1', '|1|1|2|1|1|1', 1),
                   text.replace('OVERVIEW_PAGE|ADMITTED', 'BASICS_PAGE|ADMITTED', 1),
                   text.replace('|481|15|16|0|3', '|481|15|16|2|3', 1),
                   text.replace('DD08_TRANSITION_PASS', ''),
                   text + 'DD08_TRANSITION_PASS\n', text + 'late error\n',
                   text.replace('|72|0|481', '|71|0|481', 1),
                   text.replace('RESTORED_AXIS|1|1|', 'RESTORED_AXIS|1|2|', 1)]
        for bad in changes:
            with self.subTest(bad=bad[:80]), self.assertRaises(RuntimeError):
                runner.parse_output(bad, records, 0, 1)


class HandshakeTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.ipc = self.root / 'ipc'
        self.ipc.mkdir(mode=0o700)
        self.owner = Mock()
        self.owner.publish.return_value = 'packet'
        self.h = runner.Handshake(self.ipc, self.owner)
        p = patch.object(runner, 'ROOT', self.root)
        p.start(); self.addCleanup(p.stop)

    def request(self, sequence=1, data=b'1|96\n'):
        p = self.ipc / f'request-{sequence}.txt'
        p.write_bytes(data)
        return p

    def test_exact_exchange_and_final(self):
        self.assertFalse(self.h.poll())
        self.request()
        self.assertTrue(self.h.poll())
        self.owner.publish.assert_called_once_with(1, 96)
        self.assertEqual((self.ipc/'ack-1.txt').read_bytes(), b'1|96\n')
        self.assertFalse(self.h.poll())
        self.h.verify_final()

    def test_rename_interleaving(self):
        self.request()
        real = Path.iterdir
        def stale_names(path):
            if path == self.ipc:
                return iter([self.ipc/'request-1.tmp', self.ipc/'request-1.txt'])
            return real(path)
        with patch.object(Path,'iterdir',stale_names):
            self.assertFalse(self.h.poll())  # Missing old temporary is retried, not failed.
        self.assertTrue(self.h.poll())
        self.h.verify_final()

    def test_rename_after_temporary_stat(self):
        self.request()
        temporary=self.ipc/'request-1.tmp';temporary.write_bytes(b'1|96\n')
        info=temporary.lstat();temporary.unlink()
        original_lstat=Path.lstat;original_iter=Path.iterdir
        def old_stat(path):
            return info if path==temporary else original_lstat(path)
        def old_names(path):
            return iter([temporary,self.ipc/'request-1.txt']) if path==self.ipc else original_iter(path)
        with patch.object(Path,'lstat',old_stat),patch.object(Path,'iterdir',old_names):
            self.assertTrue(self.h.poll())
        self.h.verify_final()

    def test_partial_is_not_ready(self):
        p = self.ipc/'request-1.tmp'; p.write_bytes(b'1|')
        self.assertFalse(self.h.poll())
        self.owner.publish.assert_not_called()
        with self.assertRaises(RuntimeError): self.h.verify_final()

    def test_bad_sequences_and_files(self):
        for name, data in [('request-2.txt', b'2|96\n'), ('ack-1.txt', b'1|96\n'),
                           ('request-01.txt', b'1|96\n'), ('request-1.txt', b'1|192\n'),
                           ('request-1.txt', b'1|96\nextra'), ('request-1.txt', b'x'*65)]:
            with self.subTest(name=name, data=data):
                p=self.ipc/name; p.write_bytes(data)
                with self.assertRaises(RuntimeError): self.h.poll()
                p.unlink()
        self.owner.publish.assert_not_called()

    def test_symlink_and_mutated_evidence(self):
        target=self.root/'target'; target.write_bytes(b'1|96\n')
        p=self.ipc/'request-1.txt'; p.symlink_to(target)
        with self.assertRaises(RuntimeError): self.h.poll()
        p.unlink(); self.request(); self.h.poll()
        (self.ipc/'ack-1.txt').write_bytes(b'1|192\n')
        with self.assertRaises(RuntimeError): self.h.verify_final()

    def test_parent_alias(self):
        original=self.root/'original';self.ipc.rename(original);self.ipc.symlink_to(original,target_is_directory=True)
        with self.assertRaises(RuntimeError):self.h.poll()

    def test_publish_failure_no_ack(self):
        self.request();self.owner.publish.side_effect=RuntimeError('injected')
        with self.assertRaises(RuntimeError):self.h.poll()
        self.assertFalse((self.ipc/'ack-1.txt').exists())
        self.assertEqual(self.h.sequence,0)


def cost_transcript(mode='cpu', refused=False):
    text, records = transcript(cycles=3, elapsed=0, refused=refused)
    lines = [f'DD08_TRANSITION_COST|{mode.upper()}|3|128']
    desc, rows = (513, 47) if refused else (481, 15)
    result = 'CAPACITY_REFUSED' if refused else 'ADMITTED'
    if mode == 'retained':
        lines.append('DD08_TRANSITION_HEAP|native-ready|0|0|481|15|16|NATIVE')
    def batches(sequence, page):
        outcome = 'REFUSED' if refused else 'ADMITTED'
        lines.append(f'DD08_TRANSITION_CPU|{sequence}|{page}|POST_LEGACY_PREPARE|{outcome}|1|0|1')
        if not refused:
            lines.append(f'DD08_TRANSITION_CPU|{sequence}|{page}|WARM|ADMITTED|128|500|1')
    for line in text.splitlines():
        fields = line.split('|')
        if fields[0] == 'DD08_TRANSITION_PAGE':
            if mode == 'cpu':
                batches(fields[1], fields[2])
            if not refused:
                fields[-1] = '128'
            line = '|'.join(fields)
        if fields[0] == 'DD08_TRANSITION_RESTORED' and mode == 'cpu':
            batches(fields[2], 'OVERVIEW_RESTORED')
        if fields[0] == 'DD08_TRANSITION_PASS' and mode == 'retained':
            lines.append('DD08_TRANSITION_HEAP|application-closed|3|18|-1|-1|-1|CLOSED')
        lines.append(line)
        if fields[0] == 'DD08_TRANSITION_STATE':
            lines.append(f'DD08_TRANSITION_WALL|{fields[1]}|1234')
        if fields[0] == 'DD08_TRANSITION_RESTORED_AXIS' and fields[2] == '16' and mode == 'retained':
            cycle = int(fields[1])
            lines.append(f'DD08_TRANSITION_HEAP|restored|{cycle}|{cycle*6}|{desc}|{rows}|16|{result}')
    return '\n'.join(lines) + '\n', records


class CostParserTests(unittest.TestCase):
    def test_cpu_complete_and_zero_resolution_diagnostic(self):
        text, records = cost_transcript()
        observed = runner.parse_output(text, records, 0, 3, 'cpu')
        self.assertEqual((observed['cycles'], observed['transitions']), (3, 18))
        self.assertEqual(len(observed['native_wall']), 18)
        self.assertEqual(len(observed['cpu_batches']), 438)
        self.assertTrue(observed['cpu_batches'][0]['below_resolution'])
        self.assertEqual(observed['cpu_batches'][0]['cpu_ns'], 0)

    def test_refused_attempt_is_measured_not_warm(self):
        text, records = cost_transcript(refused=True)
        observed = runner.parse_output(text, records, 0, 3, 'cpu')
        self.assertEqual(len(observed['cpu_batches']), 219)
        self.assertTrue(all(row['phase'] == 'POST_LEGACY_PREPARE' and row['calls'] == 1
                            and row['outcome'] == 'REFUSED' for row in observed['cpu_batches']))
        bad = text.replace('|POST_LEGACY_PREPARE|REFUSED|1|0|1', '|WARM|REFUSED|128|0|1', 1)
        with self.assertRaises(RuntimeError):runner.parse_output(bad, records, 0, 3, 'cpu')

    def test_optional_settle_matches_page_counter(self):
        text, records = cost_transcript()
        old = 'DD08_TRANSITION_CPU|1|OVERVIEW_PAGE|WARM'
        added = 'DD08_TRANSITION_CPU|1|OVERVIEW_PAGE|SETTLE|ADMITTED|1|8|1\n'
        text = text.replace(old, added + old, 1).replace('OVERVIEW_PAGE|ADMITTED|481|15|16|0|128', 'OVERVIEW_PAGE|ADMITTED|481|15|16|1|128', 1)
        self.assertEqual(len(runner.parse_output(text, records, 0, 3, 'cpu')['cpu_batches']), 439)
        with self.assertRaises(RuntimeError):
            runner.parse_output(text.replace('|16|1|128', '|16|0|128', 1), records, 0, 3, 'cpu')

    def test_strict_cpu_contract(self):
        text, records = cost_transcript()
        for old, new in (
                ('|3|128', '|3|3'), ('|WARM|ADMITTED|128|500|1', '|WARM|ADMITTED|127|500|1'),
                ('|POST_LEGACY_PREPARE|ADMITTED|1|0|1', '|POST_LEGACY_PREPARE|ADMITTED|1|0|0'),
                ('|POST_LEGACY_PREPARE|ADMITTED|1|0|1', '|POST_LEGACY_PREPARE|ADMITTED|1|-1|1'),
                ('WALL|1|1234', 'WALL|2|1234'), ('CPU|1|OVERVIEW_PAGE', 'CPU|1|BASICS_PAGE'),
                ('|POST_LEGACY_PREPARE|ADMITTED|1|0|1', '|POST_LEGACY_PREPARE|REFUSED|1|0|1')):
            with self.subTest(old=old), self.assertRaises(RuntimeError):
                runner.parse_output(text.replace(old, new, 1), records, 0, 3, 'cpu')
        with self.assertRaises(RuntimeError):runner.parse_output(text, records, 0, 3, 'retained')
        with self.assertRaises(RuntimeError):runner.parse_output(text, records, 0, 1)
        with self.assertRaises(ValueError):runner.parse_output(text, records, 300, 3, 'cpu')

    def test_retained_exact_five_endpoints(self):
        for refused in (False, True):
            text, records = cost_transcript('retained', refused)
            observed = runner.parse_output(text, records, 0, 3, 'retained')
            self.assertEqual(tuple(row['snapshot'] for row in observed['heap_phases']), runner.HEAP_SNAPSHOTS)
            self.assertEqual(observed['cpu_batches'], [])
        for old, new in (
                ('|application-closed|3|18|-1|-1|-1|CLOSED', '|application-closed|3|18|481|15|16|CLOSED'),
                ('|restored|1|6|513|47|16|CAPACITY_REFUSED', '|restored|1|6|481|15|16|ADMITTED'),
                ('|native-ready|0|0', '|native-ready|1|0')):
            with self.assertRaises(RuntimeError):
                runner.parse_output(text.replace(old, new, 1), records, 0, 3, 'retained')


class HeapEvidenceTests(unittest.TestCase):
    @staticmethod
    def snapshot(requested=100):
        return f'snapshot=0\ntime=0\nmem_heap_B={requested}\nmem_heap_extra_B=8\nmem_stacks_B=0\nheap_tree=detailed\nn0: {requested} root\n'

    def test_exact_partition_and_endpoint_comparability(self):
        text, records = cost_transcript('retained')
        observations = runner.parse_output(text, records, 0, 3, 'retained')
        with tempfile.TemporaryDirectory() as directory, patch.object(runner, 'ROOT', Path(directory)):
            root = Path(directory)
            for index, name in enumerate(runner.HEAP_SNAPSHOTS):
                (root/name).write_text(self.snapshot(100 + index))
            (root/'lifetime.out').write_text(self.snapshot(999))
            (root/'valgrind.log').write_text('')
            result = runner.collect_heap(root, observations)
            self.assertEqual([row['requested_live_delta'] for row in result['restored_differences']], [1, 1])
            self.assertTrue(all(row['same_observed_restored_state'] for row in result['restored_differences']))
            self.assertEqual(result['lifetime']['maximum_recorded_requested_live_bytes'], 999)
            observations['states'][11]['restored_axes'][0] = (2, 1, 99, 1, 100, 200, 1)
            self.assertFalse(runner.collect_heap(root, observations)['restored_differences'][0]['same_observed_restored_state'])
            (root/'unexpected.massif').write_text(self.snapshot())
            with self.assertRaises(RuntimeError):runner.check_heap_budget(root)

    def test_missing_alias_and_budget_fail_closed(self):
        with tempfile.TemporaryDirectory() as directory, patch.object(runner, 'ROOT', Path(directory)):
            root = Path(directory)
            with self.assertRaises(RuntimeError):runner.check_heap_budget(root, final=True)
            (root/'native-ready.massif').symlink_to(root/'missing')
            with self.assertRaises(RuntimeError):runner.check_heap_budget(root)
            (root/'native-ready.massif').unlink()
            (root/'native-ready.massif').write_text('123')
            with patch.object(runner.retained, 'DEMO_SNAPSHOT_BYTES', 2), self.assertRaises(RuntimeError):
                runner.check_heap_budget(root)


class LifecycleTests(unittest.TestCase):
    def exercise(self, failure=None, cost_mode=None):
        with tempfile.TemporaryDirectory() as temporary, contextlib.ExitStack() as stack:
            root=Path(temporary)
            binary=root/'build/bin/native/debug/guiyom-demo'
            binary.parent.mkdir(parents=True);binary.write_bytes(b'binary')
            for name in ('tools/testing/dd08_demo_transition.py','tests/test_dd08_demo_transition.py'):
                path=root/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(b'fixed source')
            output=root/'build/result'
            profiler=root/'valgrind';profiler.write_bytes(b'profiler')
            child=Mock(returncode=0,pid=111);child.poll.return_value=0
            server=Mock(pid=222);server.poll.return_value=None
            owner=Mock();settled=[];launched=[]
            manifest={'logo': 'sha'}
            def make_owner(*args):
                if failure=='profiler-change':profiler.write_bytes(b'changed profiler')
                return owner
            def assets(_):
                if failure=='missing-asset':raise RuntimeError('missing asset')
                if failure=='cleanup-asset' and child in settled:return {'logo':'changed'}
                return manifest
            real_write=runner.retained.write_receipt
            launch_write_failed=False
            writes=[]
            def write_receipt(path,record):
                nonlocal launch_write_failed
                writes.append(dict(record))
                if failure=='launch-record' and 'native_child_pid' in record and not launch_write_failed:
                    launch_write_failed=True
                    raise OSError('injected launch record failure')
                real_write(path,record)
            def poll_child():
                record=json.loads((output/'receipt.json').read_text())
                self.assertEqual(record['native_child_pid'],111)
                self.assertEqual(record['xvfb_pid'],222)
                self.assertTrue(record['runner_started_utc'])
                self.assertTrue(record['native_child_started_utc'])
                return child.returncode
            child.poll.side_effect=poll_child
            def spawn(*args,**kwargs):
                launched.append(args)
                kwargs['stdout'].write(b'DD08_TRANSITION_PASS\n')
                kwargs['stdout'].flush()
                if failure=='child':child.returncode=1
                if failure=='driver-change':(root/'tools/testing/dd08_demo_transition.py').write_bytes(b'changed source')
                if failure=='cancel':runner.signal.getsignal(runner.signal.SIGTERM)(runner.signal.SIGTERM,None)
                return child
            def settle(obj):
                settled.append(obj)
                if failure=='cleanup' and obj is child:raise RuntimeError('uncertain cleanup')
                return obj.returncode if obj is child else 0
            def git_output(args,**kwargs):
                if failure=='branch-change' and child in settled and args[1]=='branch':return 'different'
                return 'same'
            for obj,name,value in ((runner,'ROOT',root),(runner.retained,'ROOT',root),
                    (runner.retained,'demo_source_state',lambda:{'input':'sha'}),
                    (runner.retained,'demo_asset_state',assets),
                    (runner.retained,'write_receipt',write_receipt),
                    (runner,'launch_xvfb',lambda _: (server,':fixture')),
                    (runner,'XSettingsOwner',make_owner),
                    (runner,'settle_owned_group',settle),
                    (runner,'parse_output',lambda *args:{'cycles':3 if cost_mode else 1}),
                    (runner,'collect_heap',lambda *args:{'fixed':'five'}),
                    (runner.shutil,'which',lambda _:str(profiler)),
                    (runner.retained,'run_count',Mock(side_effect=AssertionError('nested collector forbidden'))),
                    (runner.subprocess,'Popen',spawn),
                    (runner.subprocess,'check_output',git_output)):
                stack.enter_context(patch.object(obj,name,value))
            if failure:
                with self.assertRaises(RuntimeError):runner.run(binary,'debug',output,0,3 if cost_mode else 1,cost_mode)
            else:
                self.assertTrue(runner.run(binary,'debug',output,0,3 if cost_mode else 1,cost_mode)['passed'])
            self.assertIn('runner_pid',writes[0])
            receipt=json.loads((output/'receipt.json').read_text())
            self.assertEqual(receipt['passed'], failure is None)
            if failure=='missing-asset':
                self.assertEqual(launched,[]);self.assertEqual(settled,[])
            elif failure=='profiler-change':
                self.assertEqual(launched,[]);self.assertEqual(settled,[server])
                owner.close.assert_called_once()
            else:
                self.assertEqual(settled,[child,server])
                owner.close.assert_called_once()
                self.assertEqual(len(launched),1)
                command=launched[0][0]
                if cost_mode=='retained':
                    self.assertEqual(command[0],str(profiler))
                    self.assertIn('--tool=massif',command)
                    self.assertIn('--threshold=0.1',command)
                    self.assertEqual(command[-1],'--dd08-demo-transition-retained-probe')
                elif cost_mode=='cpu':
                    self.assertEqual(command,[str(binary),'--dd08-demo-transition-cpu-probe'])
            if failure=='cleanup-asset':self.assertFalse(receipt['runtime_assets_unchanged'])
            if failure=='cleanup':self.assertTrue(receipt['cleanup_errors'])

    def test_success(self):self.exercise()
    def test_cpu_single_owner(self):self.exercise(cost_mode='cpu')
    def test_retained_single_owner(self):self.exercise(cost_mode='retained')
    def test_profiler_change_before_launch(self):self.exercise('profiler-change',cost_mode='retained')
    def test_retained_cleanup_failure(self):self.exercise('cleanup',cost_mode='retained')
    def test_retained_cancellation(self):self.exercise('cancel',cost_mode='retained')
    def test_launch_record_failure_cleans_owned_processes(self):self.exercise('launch-record')
    def test_own_driver_mutation(self):self.exercise('driver-change')
    def test_same_head_branch_change(self):self.exercise('branch-change')
    def test_no_launch_on_invalid_asset(self):self.exercise('missing-asset')
    def test_child_failure_and_once_only_cleanup(self):self.exercise('child')
    def test_cleanup_failure(self):self.exercise('cleanup')
    def test_cancellation_fails_after_cleanup(self):self.exercise('cancel')
    def test_postcleanup_asset_fence(self):self.exercise('cleanup-asset')


if __name__ == '__main__':
    unittest.main()
