#!/usr/bin/env python3
"""Verify a submitted witness against the frozen 39-round theorem.
No search, no submitted Lean code, no external theorem prover.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent
TRUSTED = (
    "lean-toolchain", "lakefile.toml", "Challenge.lean",
    "Challenge/Spec.lean", "Challenge/Goal.lean", "tests/SpecTests.lean",
    "verify.py", "Makefile",
)

def frozen_sources():
    lines = (ROOT / "SHA256SUMS").read_text(encoding="ascii").splitlines()
    manifest = {}
    for line in lines:
        digest, name = line.split("  ", 1)
        if name in manifest or not re.fullmatch(r"[0-9a-f]{64}", digest):
            raise ValueError("Malformed trusted manifest")
        manifest[name] = digest
    if set(manifest) != set(TRUSTED):
        raise ValueError("Unexpected trusted manifest entries")
    data = {}
    for name in TRUSTED:
        content = (ROOT / name).read_bytes()
        if hashlib.sha256(content).hexdigest() != manifest[name]:
            raise ValueError(f"Trusted file modified: {name}")
        data[name] = content
    return data

def read_witness(path):
    obj = json.loads(path.read_text(encoding="utf-8"))
    if type(obj) is not dict or set(obj) != {"message1_hex", "message2_hex"}:
        raise ValueError("Expected exactly message1_hex and message2_hex")
    out = []
    for key in ("message1_hex", "message2_hex"):
        v = obj[key]
        if type(v) is not str or not re.fullmatch(r"(?:[0-9A-Fa-f]{2})*", v):
            raise ValueError(f"{key} must be an even-length hexadecimal byte string")
        b = bytes.fromhex(v)
        if len(b) >= 2**61:
            raise ValueError("Message exceeds FIPS bit-length bound")
        out.append(b)
    if out[0] == out[1]:
        raise ValueError("The messages are identical")
    return out

def literal(b):
    return "[" + ", ".join(map(str, b)) + "]"

def run(args, cwd, env, timeout):
    p = subprocess.run(args, cwd=cwd, env=env, text=True,
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                       timeout=timeout, check=False)
    if p.stdout:
        print(p.stdout, end="", flush=True)
    if p.returncode:
        raise RuntimeError(f"Command exited with {p.returncode}")
    return p.stdout

def verify(witness_path, timeout, self_test, certificate=None):
    data = frozen_sources()
    witnesses = None if self_test else read_witness(witness_path)
    env = os.environ.copy()
    for name in ("LEAN_PATH", "LEAN_SRC_PATH", "LEAN_SYSROOT", "ELAN_TOOLCHAIN"):
        env.pop(name, None)
    env["PATH"] = str(Path.home() / ".elan" / "bin") + os.pathsep + env.get("PATH", "")
    lake = shutil.which("lake", path=env["PATH"])
    if not lake:
        raise RuntimeError("Lean/Lake missing; install pinned toolchain via elan")
    with tempfile.TemporaryDirectory(prefix="sha39-verify-") as temp:
        root = Path(temp)
        for name, content in data.items():
            p = root / name
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_bytes(content)
        version = run([lake, "env", "lean", "--version"], root, env, timeout)
        if not re.search(r"Lean \(version 4\.19\.0,", version):
            raise RuntimeError("Wrong Lean version")
        run([lake, "build"], root, env, timeout)
        run([lake, "env", "lean", "tests/SpecTests.lean"], root, env, timeout)
        if self_test:
            print("SELF-TEST PASS (not a research breakthrough)")
            return
        a, b = witnesses
        # Only byte literals from parsed JSON enter this source.
        # The statement, tactic, imported module and options are trusted and fixed.
        source = (
            "import Challenge.Goal\n"
            "namespace Challenge\n"
            "set_option maxRecDepth 100000\n"
            "set_option maxHeartbeats 0\n"
            f"def submittedMessage1 : Message := {literal(a)}\n"
            f"def submittedMessage2 : Message := {literal(b)}\n"
            "theorem submittedBreakthrough :\n"
            "    Breakthrough submittedMessage1 submittedMessage2 := by decide\n"
            "#print axioms submittedBreakthrough\n"
            "end Challenge\n"
        )
        (root / "Certificate.lean").write_text(source, encoding="utf-8")
        result = run([lake, "env", "lean", "Certificate.lean"], root, env, timeout)
        # Kernel decide should require at most standard logical axioms.
        match = re.search(
            r"'Challenge\.submittedBreakthrough' depends on axioms: \[([^\]]*)\]",
            result)
        if match:
            axioms = {s.strip() for s in match.group(1).split(",") if s.strip()}
            if not axioms <= {"propext", "Quot.sound", "Classical.choice"}:
                raise RuntimeError(f"Unexpected axioms: {sorted(axioms)}")
        elif "'Challenge.submittedBreakthrough' does not depend on any axioms" not in result:
            raise RuntimeError("Missing expected axiom audit")
        if "sorry" in result.lower():
            raise RuntimeError("Unexpected sorry in certificate output")
        # Retain the exact proof source if requested.
        if certificate is not None:
            certificate.write_text(source, encoding="utf-8")
        print("BREAKTHROUGH VERIFIED: standard-IV, 39-round, full 256-bit collision")
        print(f"message1_hex={a.hex()}")
        print(f"message2_hex={b.hex()}")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("witness", nargs="?", type=Path,
                        default=ROOT / "submission/messages.json")
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--timeout", type=int, default=300,
                        help="timeout per subprocess in seconds")
    parser.add_argument("--certificate", type=Path,
                        help="write the exact Lean proof after successful verification")
    args = parser.parse_args()
    try:
        verify(args.witness, args.timeout, args.self_test, args.certificate)
    except (OSError, ValueError, RuntimeError, subprocess.TimeoutExpired) as e:
        print(f"VERIFICATION FAILED: {e}", file=sys.stderr)
        sys.exit(1)
