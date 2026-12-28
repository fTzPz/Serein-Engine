"""Offline executable tests. They never invoke Haxe, a native compiler or CI."""
import hashlib
import json
from pathlib import Path
import tempfile
import unittest

if __package__:
    from .release_readiness import GATES, ARTIFACT_GATES, ROOT, check_identity, verify_evidence, check_artifact
else:
    from release_readiness import GATES, ARTIFACT_GATES, ROOT, check_identity, verify_evidence, check_artifact

REVISION = "a" * 40
IDENTITY = {"version": "2.0.4", "build": 20014, "package": "org.serein.engine", "channel": "candidate"}


def record(**extra):
    return {"status": "pass", "reference": "validation fixture", "environment": "test fixture", "result": "expected result", **extra}


def evidence(checks=None):
    return {"schema": 1, "revision": REVISION, "version": IDENTITY["version"], "build": IDENTITY["build"],
            "checks": {} if checks is None else checks}


class ReadinessTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.directory = Path(self.temp.name)

    def test_project_identity(self):
        identity, errors = check_identity(ROOT)
        self.assertEqual(errors, [])
        self.assertEqual(identity, IDENTITY)

    def test_missing_evidence(self):
        gates, errors = verify_evidence(IDENTITY, REVISION, None, None)
        self.assertFalse(errors)
        self.assertEqual(len(gates), len(GATES))
        self.assertTrue(all(g["status"] == "not_run" for g in gates.values()))

    def test_stale_evidence_rejected(self):
        data = evidence({"windows_smoke": record()})
        data["revision"] = "b" * 40
        gates, errors = verify_evidence(IDENTITY, REVISION, data, None)
        self.assertTrue(errors)
        self.assertEqual(gates["windows_smoke"]["status"], "not_run")

    def test_wrong_version_rejected(self):
        data = evidence({"windows_smoke": record()})
        data["build"] = 20013
        gates, errors = verify_evidence(IDENTITY, REVISION, data, None)
        self.assertTrue(errors)
        self.assertEqual(gates["windows_smoke"]["status"], "not_run")

    def test_pass_requires_details(self):
        data = evidence({"windows_smoke": {"status": "pass"}})
        gates, errors = verify_evidence(IDENTITY, REVISION, data, None)
        self.assertEqual(gates["windows_smoke"]["status"], "invalid")
        self.assertTrue(errors)

    def test_explicit_fail_and_blocked(self):
        data = evidence({"windows_smoke": {"status": "fail"}, "android_smoke": {"status": "blocked"}})
        gates, errors = verify_evidence(IDENTITY, REVISION, data, None)
        self.assertEqual(gates["windows_smoke"]["status"], "fail")
        self.assertEqual(gates["android_smoke"]["status"], "blocked")
        self.assertEqual(errors, [])

    def make_artifact(self, name, payload):
        path = self.directory / name
        path.write_bytes(payload)
        return {"file": name, "sha256": hashlib.sha256(payload).hexdigest()}

    def test_artifact_required(self):
        gates, errors = verify_evidence(IDENTITY, REVISION, evidence({"windows_x64": record()}), self.directory)
        self.assertTrue(errors)
        self.assertEqual(gates["windows_x64"]["status"], "invalid")

    def test_artifact_integrity(self):
        artifact = self.make_artifact("build.zip", b"fixture")
        data = evidence({"windows_x64": record(artifact=artifact)})
        gates, errors = verify_evidence(IDENTITY, REVISION, data, self.directory)
        self.assertFalse(errors)
        self.assertEqual(gates["windows_x64"]["status"], "pass")
        (self.directory / "build.zip").write_bytes(b"modified")
        gates, errors = verify_evidence(IDENTITY, REVISION, data, self.directory)
        self.assertEqual(gates["windows_x64"]["status"], "invalid")
        self.assertTrue(errors)

    def test_escaped_path_rejected(self):
        for name in ("../escape.apk", "/tmp/file.apk", "a\\b.apk", "./file.apk", "C:/file.apk"):
            error, _ = check_artifact(record(artifact={"file":name,"sha256":"0"*64}), ".apk", self.directory)
            self.assertTrue(error)

    def test_symlink_escape_rejected(self):
        with tempfile.TemporaryDirectory() as external:
            path = Path(external) / "outside.apk"
            path.write_bytes(b"external")
            try:
                (self.directory / "link.apk").symlink_to(path)
            except OSError:
                self.skipTest("symlinks not available")
            item = record(artifact={"file":"link.apk", "sha256":hashlib.sha256(b"external").hexdigest()})
            error, _ = check_artifact(item, ".apk", self.directory)
            self.assertTrue(error)

    def test_duplicate_abi_artifact_rejected(self):
        artifact = self.make_artifact("same.apk", b"one APK")
        data = evidence({"android_arm64": record(artifact=artifact), "android_armv7": record(artifact=artifact)})
        gates, errors = verify_evidence(IDENTITY, REVISION, data, self.directory)
        self.assertTrue(errors)
        self.assertEqual(gates["android_arm64"]["status"], "pass")
        self.assertEqual(gates["android_armv7"]["status"], "invalid")

    def test_complete_records_use_distinct_artifacts(self):
        checks = {key: record() for key in GATES}
        for key, extension in ARTIFACT_GATES.items():
            checks[key]["artifact"] = self.make_artifact(key+extension, key.encode())
        gates, errors = verify_evidence(IDENTITY, REVISION, evidence(checks), self.directory)
        self.assertEqual(errors, [])
        self.assertTrue(all(g["status"] == "pass" for g in gates.values()))

    def test_unknown_gate_rejected(self):
        gates, errors = verify_evidence(IDENTITY, REVISION, evidence({"invented": record()}), None)
        self.assertTrue(errors)
        self.assertNotIn("invented", gates)

    def test_identity_mismatch(self):
        paths = ["Project.xml", "source/backend/EngineInfo.hx",
                 "Serein_Dual_Platform_Installer/VERSIONS.json", "docs/release-candidate.json",
                 "docs/release-version.txt"]
        for relative in paths:
            dest = self.directory / relative
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes((ROOT / relative).read_bytes())
        engine = self.directory / "source/backend/EngineInfo.hx"
        engine.write_text(engine.read_text().replace("BUILD_NUMBER:Int = 20014", "BUILD_NUMBER:Int = 20013"))
        _, errors = check_identity(self.directory)
        self.assertTrue(any("EngineInfo" in error for error in errors))
        meta = self.directory / "docs/release-candidate.json"
        data = json.loads(meta.read_text())
        data["published"] = True
        meta.write_text(json.dumps(data))
        _, errors = check_identity(self.directory)
        self.assertTrue(any("published" in error for error in errors))


if __name__ == "__main__":
    unittest.main()
