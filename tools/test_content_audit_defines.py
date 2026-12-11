#!/usr/bin/env python3
"""Verify feature inventory from Project.xml before a generated HXML exists."""
from pathlib import Path
import tempfile
from audit_serein_content import haxe_defines

ROOT = Path(__file__).resolve().parents[1]


def main():
    checks = 0
    with tempfile.TemporaryDirectory(prefix="serein-audit-defines-") as temporary:
        root = Path(temporary)
        (root / "Project.xml").write_text("""<project>
            <define name="SEREIN_3D" if="desktop || android" />
            <haxedef name="ANDROID_ONLY" if="android" unless="desktop" />
            <section if="desktop"><define name="PC_ONLY" /></section>
            <section unless="mobile"><define name="DESKTOP_EXTRA" /></section>
            <define name="DEPENDENT" if="SEREIN_3D" />
        </project>""")
        android, windows = haxe_defines(root, "android"), haxe_defines(root, "windows")
        assert {"SEREIN_3D", "ANDROID_ONLY", "DEPENDENT"} <= android
        assert not {"PC_ONLY", "DESKTOP_EXTRA"} & android
        assert {"SEREIN_3D", "PC_ONLY", "DESKTOP_EXTRA", "DEPENDENT"} <= windows
        assert "ANDROID_ONLY" not in windows
        checks += 4
    for platform in ("android", "windows"):
        assert "SEREIN_3D" in haxe_defines(ROOT, platform)
        checks += 1
    print(f"PASS: {checks} clean-source platform define checks")


if __name__ == "__main__":
    main()
