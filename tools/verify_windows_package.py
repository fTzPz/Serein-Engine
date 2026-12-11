#!/usr/bin/env python3
"""Verify PE metadata and local DLL imports in a built Windows package.

Requires pefile (validation only, not a game or build dependency).
This does not run Windows or verify dynamic decoder/plugin loading.
"""
import argparse
import hashlib
import json
from pathlib import Path
import pefile
import struct
from windows_config import ROOT, app_config
from codename_resource_manifest import load_manifest
from record_build_inputs import source_inputs
from windows_paths import inspect as inspect_paths

SYSTEM = {
    'advapi32.dll', 'avrt.dll', 'bcrypt.dll', 'cabinet.dll', 'cfgmgr32.dll',
    'comctl32.dll', 'comdlg32.dll', 'crypt32.dll', 'd2d1.dll', 'd3d9.dll',
    'd3d11.dll', 'dbghelp.dll', 'dinput8.dll', 'dnsapi.dll', 'dwmapi.dll',
    'dsound.dll', 'dwrite.dll', 'dxgi.dll', 'dxva2.dll', 'gdi32.dll', 'hid.dll', 'imagehlp.dll',
    'imm32.dll', 'iphlpapi.dll', 'kernel32.dll', 'ksuser.dll', 'mf.dll',
    'mfplat.dll', 'mfreadwrite.dll', 'mfuuid.dll', 'mpr.dll', 'msacm32.dll',
    'msimg32.dll', 'msvcrt.dll', 'netapi32.dll', 'ntdll.dll', 'ole32.dll',
    'oleacc.dll', 'oleaut32.dll', 'opengl32.dll', 'powrprof.dll', 'propsys.dll',
    'psapi.dll', 'rpcrt4.dll', 'secur32.dll', 'setupapi.dll', 'shell32.dll',
    'shlwapi.dll', 'strmiids.dll', 'ucrtbase.dll', 'user32.dll', 'userenv.dll',
    'usp10.dll', 'uxtheme.dll', 'version.dll', 'winhttp.dll', 'wininet.dll',
    'winmm.dll', 'winscard.dll', 'winspool.drv', 'wldap32.dll', 'ws2_32.dll', 'wsock32.dll', 'wtsapi32.dll',
    'xinput1_4.dll',
}


def icon_images(icon_path):
    """Return the exact image payloads in an ICO, including each frame's size."""
    data = icon_path.read_bytes()
    reserved, kind, count = struct.unpack_from('<HHH', data)
    if reserved or kind != 1 or not count:
        raise ValueError('Invalid Windows ICO: ' + str(icon_path))
    frames = []
    for index in range(count):
        width, height, colors, reserved, planes, depth, size, offset = struct.unpack_from('<BBBBHHII', data, 6 + 16 * index)
        payload = data[offset:offset + size]
        if len(payload) != size:
            raise ValueError('Truncated Windows ICO frame')
        # Pillow emits planes=0 for PNG icon frames; windres writes planes=1
        # into RT_GROUP_ICON while preserving the complete image payload.
        frames.append((width, height, colors, planes or 1, depth, size, hashlib.sha256(payload).hexdigest()))
    return sorted(frames)


def executable_icons(pe):
    """Read embedded RT_GROUP_ICON/RT_ICON payloads, without executing the PE."""
    resources = getattr(pe, 'DIRECTORY_ENTRY_RESOURCE', None)
    if resources is None:
        return []
    icons, groups = {}, []
    for resource_type in resources.entries:
        if resource_type.id not in (3, 14):
            continue
        for resource in resource_type.directory.entries:
            for language in resource.directory.entries:
                data = language.data.struct
                payload = pe.get_data(data.OffsetToData, data.Size)
                if resource_type.id == 3:
                    icons[resource.id] = payload
                else:
                    groups.append(payload)
    result = []
    for group in groups:
        reserved, kind, count = struct.unpack_from('<HHH', group)
        if reserved or kind != 1:
            raise ValueError('Invalid embedded Windows icon group')
        frames = []
        for index in range(count):
            width, height, colors, reserved, planes, depth, size, resource_id = struct.unpack_from('<BBBBHHIH', group, 6 + 14 * index)
            payload = icons[resource_id]
            if len(payload) != size:
                raise ValueError('Embedded icon length differs from its group entry')
            frames.append((width, height, colors, planes or 1, depth, size, hashlib.sha256(payload).hexdigest()))
        result.append(sorted(frames))
    return result

def verify(folder, excluded_files=()):
    modules = sorted(p for p in folder.rglob('*') if p.suffix.lower() in ('.exe', '.dll', '.ndll') and p.relative_to(folder).as_posix() not in excluded_files)
    parsed = {p: pefile.PE(str(p), fast_load=True) for p in modules}
    directories = [pefile.DIRECTORY_ENTRY[name] for name in
                   ('IMAGE_DIRECTORY_ENTRY_IMPORT', 'IMAGE_DIRECTORY_ENTRY_EXPORT', 'IMAGE_DIRECTORY_ENTRY_DELAY_IMPORT')]
    for pe in parsed.values():
        pe.parse_data_directories(directories=directories)
    exports = {}
    for p, pe in parsed.items():
        exports[p] = set()
        if hasattr(pe, 'DIRECTORY_ENTRY_EXPORT'):
            for s in pe.DIRECTORY_ENTRY_EXPORT.symbols:
                exports[p].add(s.ordinal)
                if s.name:
                    exports[p].add(s.name)
    missing_dlls, missing_symbols, wrong_arch = [], [], []
    primary = {p.name.lower(): p for p in modules if p.parent == folder}
    primary_missing_dlls, primary_missing_symbols = [], []
    for p, pe in parsed.items():
        if pe.FILE_HEADER.Machine != 0x8664:
            wrong_arch.append(str(p.relative_to(folder)))
        entries = list(getattr(pe, 'DIRECTORY_ENTRY_IMPORT', [])) + list(getattr(pe, 'DIRECTORY_ENTRY_DELAY_IMPORT', []))
        for entry in entries:
            dll = entry.dll.decode('ascii').lower()
            if p.parent == folder:
                if dll in primary:
                    for imp in entry.imports:
                        symbol = imp.name if imp.name else imp.ordinal
                        if symbol not in exports[primary[dll]]:
                            primary_missing_symbols.append({'module': p.name, 'dll': dll,
                                'symbol': symbol.decode('ascii') if isinstance(symbol, bytes) else symbol})
                elif dll not in SYSTEM and not dll.startswith(('api-ms-win-', 'ext-ms-win-')):
                    primary_missing_dlls.append({'module': p.name, 'dll': dll})
            # Windows can resolve application-local libraries and a plugin's
            # adjacent dependencies; another arbitrary plugin directory is
            # not evidence that an import is loadable.
            adjacent = {q.name.lower(): q for q in modules if q.parent == p.parent}
            resolved = primary.get(dll) or adjacent.get(dll)
            if resolved is not None:
                for imp in entry.imports:
                    symbol = imp.name if imp.name else imp.ordinal
                    if symbol not in exports[resolved]:
                        missing_symbols.append({'module': str(p.relative_to(folder)), 'dll': dll,
                                                'symbol': symbol.decode('ascii') if isinstance(symbol, bytes) else symbol})
            elif dll not in SYSTEM and not dll.startswith(('api-ms-win-', 'ext-ms-win-')):
                missing_dlls.append({'module': str(p.relative_to(folder)), 'dll': dll})
    app = app_config()
    executable = app['file'] + '.exe'
    exe = folder / executable
    pe = parsed[exe]
    pe.parse_data_directories(directories=[pefile.DIRECTORY_ENTRY['IMAGE_DIRECTORY_ENTRY_RESOURCE']])
    fixed = pe.VS_FIXEDFILEINFO[0]
    version = '.'.join(str(v) for v in (fixed.FileVersionMS >> 16, fixed.FileVersionMS & 0xffff,
                                      fixed.FileVersionLS >> 16, fixed.FileVersionLS & 0xffff))
    strings = {}
    for entries in getattr(pe, 'FileInfo', []):
        for info in entries:
            if info.Key == b'StringFileInfo':
                for table in info.StringTable:
                    strings.update({k.decode(): v.decode() for k, v in table.entries.items()})
    expected_strings = {
        'CompanyName': app['company'], 'FileDescription': app['title'],
        'FileVersion': '.'.join(map(str, app['numeric_version'])),
        'InternalName': app['file'], 'OriginalFilename': executable,
        'ProductName': app['title'], 'ProductVersion': app['version'],
    }
    metadata_mismatches = {key: {'expected': value, 'actual': strings.get(key)}
                           for key, value in expected_strings.items() if strings.get(key) != value}
    expected_icon = icon_images(ROOT / app['icon'])
    icon_matches = expected_icon in executable_icons(pe)
    result = {'checked_pe_modules': len(modules), 'all_x64': not wrong_arch,
              'wrong_architecture': wrong_arch, 'subsystem': pe.OPTIONAL_HEADER.Subsystem,
              'file_version': version, 'version_strings': strings,
              'expected_application': app, 'version_string_mismatches': metadata_mismatches,
              'icon_matches_project': icon_matches, 'icon_frames': len(expected_icon),
              'icon_comparison': 'Exact image bytes, dimensions and bit depth; ICO planes=0 normalized to planes=1 as windres does',
              'icon_source_sha256': hashlib.sha256((ROOT / app['icon']).read_bytes()).hexdigest(),
              'missing_non_system_libraries': missing_dlls, 'missing_imported_local_symbols': missing_symbols,
              'primary_modules': sorted(primary),
              'primary_missing_libraries': primary_missing_dlls,
              'primary_missing_symbols': primary_missing_symbols,
              'exe_sha256': hashlib.sha256(exe.read_bytes()).hexdigest(),
              'modules_sha256': {p.relative_to(folder).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest() for p in modules},
              'windows_execution_tested': False}
    passed = not (wrong_arch or missing_dlls or missing_symbols or primary_missing_dlls or primary_missing_symbols or metadata_mismatches) and version == expected_strings['FileVersion'] and pe.OPTIONAL_HEADER.Subsystem == 2 and icon_matches
    result['status'] = 'passed' if passed else 'failed'
    for pe in parsed.values():
        pe.close()
    return result, passed


def verify_assets(folder):
    staged = json.loads((ROOT / 'validation/current-assets-windows.json').read_text())
    imported = load_manifest()
    expected = dict(staged['files'])
    for name, record in imported['files'].items():
        if name in expected and expected[name]['sha256'] != record['sha256']:
            raise RuntimeError('Conflicting source expectations for a packaged asset: ' + name)
        expected[name] = record
    path_report, index = inspect_paths(folder)
    if path_report['file_collisions'] or path_report['file_directory_conflicts']:
        raise RuntimeError('Packaged Windows paths are ambiguous: ' + json.dumps(path_report))
    missing, changed = [], []
    for name, record in expected.items():
        matches = index.get(name.casefold(), [])
        if not matches:
            missing.append(name)
        elif hashlib.sha256(matches[0].read_bytes()).hexdigest() != record['sha256']:
            changed.append(name)
    return {'checked_files': len(expected), 'missing': missing, 'changed': changed,
            'local_resource_edits': imported.get('local_resource_edits', {}),
            'status': 'passed' if not missing and not changed else 'failed'}

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('folder', type=Path)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    result, passed = verify(args.folder.resolve())
    assets = verify_assets(args.folder.resolve())
    proof = json.loads((ROOT / 'validation/jslice-windows-success.json').read_text())
    source_matches = proof['source_sha256'] == source_inputs()['sha256']
    binary_matches = proof['output_sha256'] == result['exe_sha256']
    result.update({'packaged_assets': assets, 'native_build': proof,
                   'windows_paths': json.loads((ROOT / 'validation/windows-paths.json').read_text()),
                   'current_source_matches_build': source_matches,
                   'executable_matches_native_link': binary_matches})
    passed = passed and assets['status'] == 'passed' and source_matches and binary_matches
    result['status'] = 'passed' if passed else 'failed'
    rendered = json.dumps(result, indent=2) + '\n'
    if args.output:
        args.output.write_text(rendered)
    print(rendered)
    raise SystemExit(0 if passed else 1)
