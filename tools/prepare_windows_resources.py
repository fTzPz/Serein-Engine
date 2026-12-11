#!/usr/bin/env python3
"""Generate the Windows version resource and icon from the project identity."""
import argparse
import hashlib
import json
import shutil
from pathlib import Path
from windows_config import ROOT, app_config


def quoted(value):
    return str(value).replace('\\', '\\\\').replace('"', '\\"')


def prepare(destination):
    app = app_config()
    version = ','.join(map(str, app['numeric_version']))
    strings = {
        'CompanyName': app['company'],
        'FileDescription': app['title'],
        'FileVersion': '.'.join(map(str, app['numeric_version'])),
        'InternalName': app['file'],
        'OriginalFilename': app['file'] + '.exe',
        'ProductName': app['title'],
        'ProductVersion': app['version'],
    }
    values = '\n'.join('   VALUE "' + key + '", "' + quoted(value) + '\\0"' for key, value in strings.items())
    resource = f'''#pragma code_page(65001)
#include <windows.h>
IDI_ICON1 ICON "ApplicationMain.ico"
1 VERSIONINFO
FILEVERSION {version}
PRODUCTVERSION {version}
FILEFLAGSMASK 0x3fL
FILEFLAGS 0x0L
FILEOS VOS_NT_WINDOWS32
FILETYPE VFT_APP
FILESUBTYPE 0x0L
BEGIN
 BLOCK "StringFileInfo"
 BEGIN
  BLOCK "040904b0"
  BEGIN
{values}
  END
 END
 BLOCK "VarFileInfo"
 BEGIN
  VALUE "Translation", 0x0409, 1200
 END
END
'''
    destination.mkdir(parents=True, exist_ok=True)
    (destination / 'ApplicationMain.rc').write_text(resource, encoding='utf-8')
    shutil.copyfile(ROOT / app['icon'], destination / 'ApplicationMain.ico')
    return {'application': app, 'icon_sha256': hashlib.sha256((ROOT / app['icon']).read_bytes()).hexdigest()}


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('destination', nargs='?', type=Path, default=ROOT / 'tools/windows')
    args = parser.parse_args()
    print(json.dumps(prepare(args.destination), indent=2))
