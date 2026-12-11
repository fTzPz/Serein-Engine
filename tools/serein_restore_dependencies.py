#!/usr/bin/env python3
"""Restore and ISOLATE SScript 24 + hscript 2.7, leaving legacy Tea/Codename APIs unchanged.

This tool doesn't claim that project compilation or gameplay verification succeeded.
Use --install to install published Haxelib versions, or supply already-downloaded source dirs.
Network is needed ONLY when --install is selected; offline mode is supported.
"""
from __future__ import annotations
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

EXPECTED = {
    'legacy': 'tea/SScript.hx',
    'modern': 'hscript/SScript.hx',
    'hscript270': 'hscript/Parser.hx',
    'codename': 'hscript/Interp.hx',
}
CODENAME_EXPECTED = ['hscript/Interp.hx', 'hscript/Property.hx',
                    'hscript/macros/AbstractHandler.hx', 'hscript/macros/ClassExtendMacro.hx']
CODENAME_REPO = 'https://github.com/CodenameCrew/hscript-improved.git'
CODENAME_COMMIT = 'b99627e2bc9425147fd444e174b954b542dd078d'


def run(cmd, **kwargs):
    print('+', ' '.join(map(str, cmd)), flush=True)
    return subprocess.run(cmd, check=True, text=True, **kwargs)


def locate_package_root(path: Path, marker: str) -> Path:
    """Accept Haxelib package root or its src classpath, bounded discovery."""
    path = path.resolve()
    tests = [path, path / 'src', path / 'lib', path / 'lib' / 'src']
    for root in tests:
        if (root / marker).is_file(): return root
    raise ValueError(f'Not a compatible library at {path}: missing {marker}')


def haxelib_path(package: str, version: str) -> Path:
    proc = run(['haxelib', 'path', f'{package}:{version}'], capture_output=True)
    for raw in proc.stdout.splitlines():
        line = raw.strip()
        if line and not line.startswith('-') and Path(line).is_dir(): return Path(line)
    raise RuntimeError(f'No local Haxelib path for {package}:{version}: {proc.stdout}')


def vendor_copy(src: Path, dst: Path):
    if dst.exists():
        raise FileExistsError(f'REFUSING to overwrite existing vendor directory: {dst}')
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(src, dst, ignore=shutil.ignore_patterns('.git', '.DS_Store', '__pycache__'))


def rewrite_packages(data: str, package_map: dict[str, str]) -> str:
    """Rewrite fully qualified packages incl. macro metadata and string class paths.

    Deliberate: only known library source trees, never third-party mod source files.
    The mapping is applied longest-prefix-first, preventing hscriptBase clashes.
    """
    result = data
    for original, rewritten in sorted(package_map.items(), key=lambda x: -len(x[0])):
        result = re.sub(r'(?<![\w.])' + re.escape(original) + r'(?=\.|\b)', rewritten, result)
    return result


def relocate(source: Path, dest: Path, mapping: dict[str, str]):
    if dest.exists(): raise FileExistsError(f'REFUSING to overwrite relocated source {dest}')
    pending = []
    for pkg, newpkg in mapping.items():
        original_pkg_dir = source / pkg
        if not original_pkg_dir.is_dir():
            raise ValueError(f'Missing package directory {original_pkg_dir}')
        for item in sorted(original_pkg_dir.rglob('*.hx')):
            relative = item.relative_to(original_pkg_dir)
            target = dest / newpkg.replace('.', '/') / relative
            raw = item.read_text(encoding='utf-8-sig')
            output = rewrite_packages(raw, mapping)
            if f'package {newpkg}' not in output:
                raise ValueError(f'Unconverted package header in {item}')
            pending.append((target, output))
    # Validate the whole plan before creating files.
    for target, content in pending:
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(content, encoding='utf-8')
    return len(pending)


def restore(args) -> dict:
    base = Path(args.project).resolve()
    if (base / 'Source' / 'Project.xml').is_file(): base /= 'Source'
    if not (base / 'Project.xml').is_file():
        raise RuntimeError('Expected Source/Project.xml at the project location')
    vendor = base / 'vendor'
    legacy = Path(args.legacy) if args.legacy else None
    modern = Path(args.modern) if args.modern else None
    std = Path(args.hscript270) if args.hscript270 else None
    codename = Path(args.codename) if args.codename else None
    if args.install:
        for name, version in [('SScript','7.7.0'),('SScript','24.0.0'),('hscript','2.7.0')]:
            run(['haxelib', 'install', name, version, '--always'])
        legacy = legacy or haxelib_path('SScript','7.7.0')
        modern = modern or haxelib_path('SScript','24.0.0')
        std = std or haxelib_path('hscript','2.7.0')
        if codename is None and not (vendor/'hscript-improved').exists():
            # Upstream revision is recorded; its API is NOT silently assumed compatible.
            codename = base / '.serein-download-codename'
            if not codename.exists():
                run(['git','clone','--no-checkout',CODENAME_REPO,str(codename)])
                run(['git','-C',str(codename),'checkout',CODENAME_COMMIT])

    if legacy is None or modern is None or std is None:
        raise RuntimeError('Supply --legacy, --modern and --hscript270 source folders, or use --install')
    legacy_root = locate_package_root(legacy, EXPECTED['legacy'])
    modern_root = locate_package_root(modern, EXPECTED['modern'])
    std_root = locate_package_root(std, EXPECTED['hscript270'])
    code_root = locate_package_root(codename, EXPECTED['codename']) if codename else None

    # Check absent dirs before writing to ensure re-running is harmless.
    targets = [vendor / 'SScript-7.7.0', vendor / 'SScript-24.0.0', vendor / 'hscript-2.7.0']
    if code_root is not None: targets.append(vendor/'hscript-improved')
    collisions = [str(p) for p in targets if p.exists()]
    if collisions: raise RuntimeError('Existing vendor tree(s): ' + ', '.join(collisions) + '. No overwrite performed.')
    if args.check:
        print('PASS: source directories validated; check-only mode, no project changes')
        return {'status':'CHECK_ONLY','sources':[str(legacy_root),str(modern_root),str(std_root)]}

    # Derive the appropriate Haxelib root (both package-root and src classpath allowed).
    old_dest = vendor / 'SScript-7.7.0'
    old_src_dir = legacy_root if legacy_root.name=='src' else legacy_root
    # src-dir classpath layout is required by the original Project.xml.
    if old_src_dir.name == 'src':
        old_dest.mkdir(parents=True, exist_ok=True)
        shutil.copytree(old_src_dir, old_dest / 'src')
        if (old_src_dir.parent/'LICENSE').is_file(): shutil.copy2(old_src_dir.parent/'LICENSE', old_dest/'LICENSE')
    else: vendor_copy(old_src_dir, old_dest)

    # SScript 24 package sources live under new namespace serein.sscript24*,
    # so they cannot shadow the Codename-owned `hscript` namespace.
    modern_dest = vendor / 'SScript-24.0.0'
    count_modern = relocate(modern_root, modern_dest / 'src', {
        'hscriptBase': 'serein.sscript24base',
        'hscript': 'serein.sscript24',
        'tea': 'serein.sscript24tea',
    })
    pkg_root = modern_root.parent if modern_root.name=='src' else modern_root
    native = pkg_root / 'ssvm'
    # SScript 24 SSVMBuild originally computes the native path relative to its
    # source filename: our additional nesting requires src/serein/ssvm.
    if native.is_dir(): shutil.copytree(native, modern_dest / 'src' / 'serein' / 'ssvm')
    else: print('WARNING: no ssvm native sources found (C++ VM build may fail)')
    if (pkg_root / 'LICENSE').is_file(): shutil.copy2(pkg_root/'LICENSE',modern_dest/'LICENSE')

    std_dest = vendor / 'hscript-2.7.0'
    count_std = relocate(std_root, std_dest / 'src', {
        'hscript': 'serein.hscript270',
    })
    std_pkg = std_root.parent if std_root.name=='src' else std_root
    if (std_pkg/'LICENSE').is_file(): shutil.copy2(std_pkg/'LICENSE', std_dest/'LICENSE')

    if code_root is not None:
        incompat = [s for s in CODENAME_EXPECTED if not (code_root / s).is_file()]
        if incompat:
            print('BLOCKER: supplied Codename interpreter is missing custom APIs; NOT installing incompatible fork:', incompat)
        else:
            vendor_copy(code_root if code_root.name != 'src' else code_root.parent, vendor/'hscript-improved')
    missing_codename = [s for s in CODENAME_EXPECTED if not (vendor/'hscript-improved'/s).is_file()]
    if missing_codename:
        print('BLOCKER: Codename hscript-improved revision missing APIs:', missing_codename)
    report = {
        'status': 'SOURCES_STAGED_NOT_COMPILED',
        'modern_sscript_hx_files': count_modern, 'standard_hscript_hx_files': count_std,
        'legacy_tea_present': (old_dest/'src/tea/SScript.hx').is_file(),
        'missing_codename_api_files': missing_codename,
        'sscript24_native_sources_present': native.is_dir(),
        'note': 'Run static audit and compile on installed Haxe toolchain; no successful game run is implied.',
    }
    (vendor/'serein-dependency-status.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    print(json.dumps(report,ensure_ascii=False,indent=2))
    return report


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--project',default='.',help='Source root or parent')
    ap.add_argument('--legacy',help='Extracted Haxelib SScript 7.7.0 directory')
    ap.add_argument('--modern',help='Extracted Haxelib SScript 24.0.0 directory')
    ap.add_argument('--hscript270',help='Extracted Haxelib hscript 2.7.0 directory')
    ap.add_argument('--codename',help='Matching hscript-improved sources (optional)')
    ap.add_argument('--install',action='store_true',help='Install missing libraries using network and git')
    ap.add_argument('--check',action='store_true',help='Validate source dirs without installing into the project')
    args=ap.parse_args()
    try: restore(args)
    except (ValueError, RuntimeError, FileNotFoundError, subprocess.CalledProcessError, FileExistsError) as e:
        sys.exit('STOP (no success claimed): '+str(e))

if __name__=='__main__': main()
