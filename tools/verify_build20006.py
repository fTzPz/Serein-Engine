#!/usr/bin/env python3
"""Record reproducible regression evidence against one immutable runtime source tree.

Each named suite runs its own documented scope. Passing these checks alone does
not certify native device behavior, a complete song playthrough or artwork.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import time

from android_config import app_config
from record_build_inputs import ROOT, source_inputs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--suite', action='append', required=True)
    parser.add_argument('--output', type=Path, default=ROOT / 'validation/build20006/tests.json')
    args = parser.parse_args()
    output = args.output.resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    before = source_inputs()['sha256']
    suites = []
    for name in args.suite:
        script = (ROOT / 'tools' / name).resolve()
        if script.parent != ROOT / 'tools' or not script.is_file() or script.suffix != '.py':
            raise SystemExit('Expected an existing tools/*.py suite: ' + name)
        log = output.parent / (name + '.log')
        started = time.monotonic()
        with log.open('wb') as stream:
            try:
                result = subprocess.run([sys.executable, str(script)], cwd=ROOT,
                                        stdout=stream, stderr=subprocess.STDOUT, timeout=300)
                code = result.returncode
            except subprocess.TimeoutExpired:
                stream.write(b'\nSuite exceeded 300-second timeout.\n')
                code = 124
        text = log.read_text(errors='replace')
        suites.append({'suite': name, 'exit_code': code,
                       'seconds': round(time.monotonic() - started, 3),
                       'log': log.relative_to(ROOT).as_posix(),
                       'log_sha256': hashlib.sha256(log.read_bytes()).hexdigest(),
                       'summary': [line for line in text.splitlines()
                                   if line.startswith(('RESULT:', 'PASS:', 'FAIL:'))]})
        print(name + ': ' + ('passed' if code == 0 else 'FAILED'), flush=True)
    after = source_inputs()['sha256']
    passed = before == after and all(item['exit_code'] == 0 for item in suites)
    report = {'application': app_config(), 'source_sha256': after,
              'source_unchanged': before == after, 'suites': suites,
              'completed_utc': datetime.now(timezone.utc).isoformat(),
              'status': 'passed' if passed else 'failed',
              'physical_android_device_tested': False,
              'native_windows_execution_tested': False}
    output.write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    raise SystemExit(0 if passed else 1)


if __name__ == '__main__':
    main()
