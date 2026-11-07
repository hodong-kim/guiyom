import unittest
import hashlib
import json
import os
from pathlib import Path
import signal
import subprocess
import tempfile
import time
from soak import Evidence, PATHS

def valid():
    lines=[]
    for iteration in range(1, 4):
        lines += ["PASS native-facade " + path for path in PATHS]
        lines.append(f"FACADE_RESOURCE ITERATIONS {iteration} CASES {iteration*4} ELAPSED_US {iteration*1000000} FD 3 RSS 100 VSIZE 300 PEAK_RSS 150 USER_US {iteration*10} SYSTEM_US {iteration}")
    lines.append("PASS native-facade-repeat 3 CASES 12 FD 3-> 3")
    return lines

def accept(lines, **options):
    defaults=dict(iterations=3, progress=2, warmup=2, rss=200, growth=20, minimum=3)
    defaults.update(options)
    evidence=Evidence(**defaults)
    for line in lines:
        evidence.line(line)
    evidence.finish()
    return evidence

class Parser(unittest.TestCase):
    def test_aged_owner_scopes(self):
        lines=[]
        for n in range(1,4):
            lines.append(f"FACADE_AGED_LEDGER CYCLE {n} REQUEST {n} INSTANCE {n+1} OBJECTS {n*2} SEQUENCE {n*2} EPOCH 1 HOST 1 ROLE 3 SURFACE 2")
            lines.append("PASS native-facade-aged " + ("select" if n%2==0 else "cancel") + " selected")
            lines.append(f"FACADE_AGED_RESOURCE ITERATIONS {n} CASES {n} ELAPSED_US {n*1000000} FD 9 RSS 100 VSIZE 300 PEAK_RSS 150 USER_US {n*10} SYSTEM_US {n}")
        lines.append("PASS native-facade-aged-repeat 3 CASES 3 ACTIVE_FD 9 FD 3-> 3")
        self.assertEqual(accept(lines,aged=True).cases,3)
        mutations=[lines[:-1],lines+[lines[-1]],lines[1:],
                   [lines[-1]],lines[:-1]+[lines[-1].replace("ACTIVE_FD 9","ACTIVE_FD 3")],
                   lines[:-1]+[lines[-1].replace("3-> 3","3-> 9")],
                   lines[:1]+[lines[1].replace("cancel","select")]+lines[2:],
                   lines[:2]+lines[3:],
                   [lines[0],lines[0]]+lines[1:],
                   lines[:2]+[lines[3],lines[2]]+lines[4:],
                   lines[:3]+[lines[3].replace("REQUEST 2","REQUEST 1")]+lines[4:],
                   [x.replace("FACADE_AGED_RESOURCE","FACADE_RESOURCE") for x in lines]]
        for n,changed in enumerate(mutations):
            with self.subTest(n=n),self.assertRaises(ValueError):accept(changed,aged=True)
        with self.assertRaises(ValueError):accept(lines,aged=True,minimum=4)
        with self.assertRaises(ValueError):accept([],aged=True,iterations=1,progress=1,warmup=1)

    def test_positive_nonmultiple_final(self):
        self.assertEqual(accept(valid()).cases,12)

    def test_independent_os_accounting(self):
        lines=[line.replace("PEAK_RSS 150","PEAK_RSS 96") for line in valid()]
        self.assertEqual(accept(lines).samples[-1]["peak_rss"],96)

    def test_default_single_checkpoint(self):
        lines=valid()[:5]+["PASS native-facade-repeat 1 CASES 4 FD 3-> 3"]
        self.assertEqual(accept(lines,iterations=1,progress=1,warmup=1,minimum=1).cases,4)

    def test_rejections(self):
        original=valid()
        mutations=[]
        mutations.append(original[:4]+original[5:])
        mutations.append(original[:5]+[original[4]]+original[5:])
        mutations.append([original[1],original[0]]+original[2:])
        mutations.append(original[:-1])
        mutations.append(original+[original[-1]])
        mutations.append(original+["PASS native-facade cancel default"])
        mutations.append(original[:-1]+["PASS native-facade-repeat 3 CASES 16 FD 3-> 3"])
        mutations.append(original[:-1]+["PASS native-facade-repeat 3 CASES 12 FD 3-> 4"])
        mutations.append(["FAIL explicit"]+original)
        mutations.append(["PASS unexpected"]+original)
        for old,new in [
            ("RSS 100","RSS 201"), ("PEAK_RSS 150","PEAK_RSS 201"),
            ("VSIZE 300","VSIZE 50"), ("FD 3","FD 4"),
            ("CASES 12","CASES 8"), ("ITERATIONS 3","ITERATIONS 2"),
            ("ELAPSED_US 3000000","ELAPSED_US 1000000"),
            ("USER_US 30","USER_US 1"), ("SYSTEM_US 3","SYSTEM_US 0"),
            ("RSS 100","RSS 121"), ("RSS 100","RSS 0")]:
            changed=original.copy()
            changed[14]=changed[14].replace(old,new)
            mutations.append(changed)
        for index,lines in enumerate(mutations):
            with self.subTest(index=index):
                with self.assertRaises(ValueError):
                    accept(lines)

    def test_duration_and_invalid_plan(self):
        with self.assertRaises(ValueError):
            accept(valid(),minimum=4)
        for options in [dict(iterations=50001),dict(progress=0),
                        dict(warmup=3),dict(rss=0),dict(growth=-1)]:
            with self.subTest(options=options), self.assertRaises(ValueError):
                accept(valid(),**options)

class Ownership(unittest.TestCase):
    def run_cancel(self, mode):
        root=Path(__file__).resolve().parents[3]
        with tempfile.TemporaryDirectory(prefix="soak-unit-",dir=root/"build/tmp") as directory:
            base=Path(directory)
            stage=base/"stage"
            (stage/"bin").mkdir(parents=True)
            executable=stage/"bin/consumer"
            executable.write_text(
                "#!/bin/sh\necho $$ > group.pid\nsleep 30 &\necho $! > child.pid\nexit 0\n"
                if mode=="orphan" else
                "#!/bin/sh\necho $$ > group.pid\necho $$ > child.pid\nexec sleep 30\n")
            executable.chmod(0o700)
            digest=hashlib.sha256(executable.read_bytes()).hexdigest()
            (stage/"build-receipt.json").write_text(json.dumps({
                "status":"built_not_executed","executable_sha256":digest,
                "artifacts":{"bin/consumer":digest}}))
            output=base/"output"
            command=["python3",str(Path(__file__).with_name("soak.py")),
                     str(stage),str(output),"--iterations","100","--progress","100",
                     "--warmup","100","--rss-limit","536870912",
                     "--growth-limit","268435456","--min-seconds","0",
                     "--timeout","1" if mode in ("timeout","orphan") else "10"]
            process=subprocess.Popen(command,stdout=subprocess.PIPE,stderr=subprocess.PIPE)
            try:
                deadline=time.monotonic()+5
                while not (stage/"child.pid").exists() and process.poll() is None and time.monotonic()<deadline:
                    time.sleep(.02)
                self.assertTrue((stage/"child.pid").exists())
                child=int((stage/"child.pid").read_text())
                if mode=="assertion":
                    self.fail("deliberate cancellation-test assertion")
                if mode not in ("timeout","orphan"):
                    process.send_signal(signal.SIGTERM if mode=="term" else signal.SIGINT)
                stdout,stderr=process.communicate(timeout=15)
                self.assertEqual(process.returncode,1,(stdout,stderr))
                result=json.loads((output/"result.json").read_text())
                self.assertEqual(result["status"],"incomplete_failed")
                self.assertFalse(result["samples"])
                with self.assertRaises(ProcessLookupError):
                    os.kill(child,0)
            finally:
                # An assertion/timeout must not abandon the supervisor that owns
                # the consumer's separate process group. Allow its 5s ps call
                # and 10s group settlement before the last-resort reap.
                if process.poll() is None:
                    process.terminate()
                try:
                    process.communicate(timeout=20)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.communicate(timeout=5)
                group_file=stage/"group.pid"
                if group_file.exists():
                    group=int(group_file.read_text())
                    def exists():
                        try:
                            os.killpg(group,0)
                            return True
                        except ProcessLookupError:
                            return False
                    for stop in (signal.SIGTERM,signal.SIGKILL):
                        if not exists():
                            break
                        try:
                            os.killpg(group,stop)
                        except ProcessLookupError:
                            pass
                        deadline=time.monotonic()+5
                        while exists() and time.monotonic()<deadline:
                            time.sleep(.02)
                    self.assertFalse(exists(),"owned fake consumer group survived cleanup")

    def test_assertion_cleanup(self):
        with self.assertRaisesRegex(AssertionError,"deliberate cancellation-test assertion"):
            self.run_cancel("assertion")

    def test_owned_cancellation(self):
        for mode in ("term","interrupt","timeout","orphan"):
            with self.subTest(mode=mode):
                self.run_cancel(mode)

if __name__=="__main__":
    unittest.main()
