#!/usr/bin/env python3
"""Run existing engine regressions and record results for this source revision."""
from datetime import datetime, timezone
import json
import subprocess
import sys
from record_build_inputs import ROOT, source_inputs

SUITES = ['test_alphabet_lifecycle', 'test_codename_mod_config', 'test_codename_hotfix', 'test_codename_options', 'test_standard_mod_layout', 'test_codename_supplied', 'test_codename_supplied_scripts', 'test_story_touch', 'test_menu_controls', 'test_jslice_features', 'test_jslice_title', 'test_mobile_menu_layout', 'test_mobile_shader', 'test_mod_file_paths', 'test_editors_menu', 'test_mod_archive', 'test_jslice_gf', 'test_jslice_controls', 'test_mainmenu_mouse', 'test_pslice_desktop',
          'test_pslice_song_paths', 'test_content', 'test_codename', 'test_codename_runtime',
          'test_codename_audio', 'test_codename_architecture', 'test_codename_native_api',
          'test_crash_resources', 'test_lua_initialization', 'test_compat', 'test_startup',
          'test_mainmenu', 'test_codename_platform_and_touch', 'test_mainmenu_bitmap',
          'test_character_shadow', 'test_codename_scripts', 'test_codename_asset_paths',
          'test_codename_window', 'test_codename_sound_calls', 'test_codename_factories',
          'test_codename_structure', 'test_codename_full_layout', 'test_mod_runtime']

def main():
    validation = ROOT / 'validation'
    validation.mkdir(exist_ok=True)
    results = []
    previous = None
    if '--retry-failed' in sys.argv:
        previous = json.loads((validation/'jslice-test-results.json').read_text())
        if previous['source_sha256'] != source_inputs()['sha256'] or [s['name'] for s in previous['suites']] != SUITES:
            raise RuntimeError('Cannot retain results from another source revision or suite list')
    retained = {s['name']:s for s in previous['suites']} if previous else {}
    for name in SUITES:
        if name in retained and retained[name]['status'] == 'passed':
            results.append(retained[name])
            continue
        log = validation / ('jslice-' + name + '-current.log')
        with log.open('w') as output:
            completed = subprocess.run([sys.executable, str(ROOT / 'tools' / (name + '.py'))],
                                       cwd=ROOT, stdout=output, stderr=subprocess.STDOUT)
        lines = log.read_text(errors='replace').splitlines()
        summary = [line.strip() for line in lines if line.startswith('PASS:') or line.startswith('Ran ') or line == 'OK']
        item = {'name': name, 'status': 'passed' if completed.returncode == 0 else 'failed',
                'exit_code': completed.returncode, 'log': log.relative_to(ROOT).as_posix(), 'summary': summary}
        results.append(item)
        print(json.dumps(item), flush=True)
    report = {'source_sha256': source_inputs()['sha256'], 'executed_at': datetime.now(timezone.utc).isoformat(),
              'status': 'passed' if all(item['status'] == 'passed' for item in results) else 'failed', 'suites': results}
    if previous:
        report['retained_passed_results_from'] = previous['executed_at']
    (validation / 'jslice-test-results.json').write_text(json.dumps(report, indent=2) + '\n')
    return 0 if report['status'] == 'passed' else 1

if __name__ == '__main__':
    raise SystemExit(main())
