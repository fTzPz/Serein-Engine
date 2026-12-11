#!/usr/bin/env python3
"""Assemble the human and machine-readable content repair checkpoint.

Run the content/native-asset audits and content-preservation verification first.
This does not modify source or assets and makes no device-playtest claim.
"""
from __future__ import annotations
from collections import Counter
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(name):
    return json.loads((ROOT / name).read_text())


def verdict(status):
    return 'pass' if status == 'static_pass' else 'error'


def main():
    catalog = read('validation/content-android-catalog.json')
    findings = read('validation/content-android-findings.json')
    summary = catalog['summary']
    preservation = read('validation/content-preservation.json')
    native = read('validation/native-stage-asset-bindings.json')
    repairs = read('validation/native-stage-asset-corrections.json')
    by_path = {x['path']: x for x in catalog['charts']}
    bindings = []
    for item in catalog['menu_chart_bindings']:
        chart = by_path[item['path']]
        bindings.append({
            'chart': item['path'], 'verdict': verdict(item['status']),
            'meaning': 'Static resource/structure/known-handler checks only; gameplay and visuals were not playtested.',
            'menus': item['bindings'], 'stage': chart['stage'], 'audio': chart['audio'],
            'characters': chart['character_definitions'], 'notes': chart['notes'],
            'event_bindings': chart['event_bindings'], 'note_type_bindings': chart['note_type_bindings'],
            'findings': [x for x in findings if x['path'] == item['path'] and x['severity'] != 'info'],
        })
    songs, weeks = [], []
    for week in catalog['weeks']:
        for song in week['songs']:
            songs.append({
                'name': song['name'], 'normalized': song['normalized'], 'week': week['id'],
                'verdict': verdict(song['status']),
                'freeplay_visible': not week['hideFreeplay'], 'story_visible': not week['hideStoryMode'],
                'difficulties': {difficulty: {'status': verdict(value['status']) if value['chart'] else 'not_supplied', 'chart': value['chart']}
                                 for difficulty, value in song['difficulty_status'].items()},
            })
        weeks.append({
            'id': week['id'], 'path': week['path'], 'verdict': verdict(week['status']),
            'freeplay_visible': not week['hideFreeplay'], 'story_visible': not week['hideStoryMode'],
            'declared_difficulties': week['declared_difficulties'],
            'available_story_difficulties': week['available_story_difficulties'],
            'songs': [song['name'] for song in week['songs']],
        })
    unused = []
    for chart in catalog['charts']:
        if chart['menu_bindings']:
            continue
        status = 'animation_data' if chart['classification'] == 'animation_auxiliary' else 'empty_placeholder' if chart['notes'] == 0 else 'missing_original_audio' if not chart['audio']['instrumental'] else 'not_selected'
        unused.append({'path': chart['path'], 'status': status, 'notes': chart['notes'],
                       'speed': chart['speed'], 'audio': chart['audio'], 'menu_referenced': False,
                       'finding_codes': chart['finding_codes']})
    counts = {
        **summary['counts'], 'menu_songs': len(songs),
        'menu_bindings_pass': sum(x['verdict'] == 'pass' for x in bindings),
        'menu_bindings_error': sum(x['verdict'] == 'error' for x in bindings),
        'songs_pass': sum(x['verdict'] == 'pass' for x in songs),
        'songs_error': sum(x['verdict'] == 'error' for x in songs),
        'weeks_pass': sum(x['verdict'] == 'pass' for x in weeks),
        'weeks_error': sum(x['verdict'] == 'error' for x in weeks),
        'non_menu_status': dict(Counter(x['status'] for x in unused)),
    }
    assert len(bindings) == 163 and len(songs) == 43 and len(weeks) == 16, counts
    assert all(x['verdict'] in ['pass', 'error'] for x in bindings)
    remaining = [x for x in findings if x['severity'] != 'info']
    record = {
        'schema_version': 1, 'report_date_utc': '2026-11-06',
        'status': 'remaining_content_findings' if remaining else 'static_content_checks_passed',
        'platform': 'android', 'counts': counts,
        'verdict_definition': {
            'pass': 'Selected files, chart structure, audio, stage/character references and literal event/note handlers passed the implemented static checks. This does not mean a visual/GPU/device playtest passed.',
            'error': 'At least one known unresolved content/behavior finding remains for this selected chart/song/week. Inspect its findings; this does not necessarily prevent the song from starting.',
            'not_supplied': 'This declared difficulty has no original chart and is not offered by the current difficulty selection.',
        },
        'source_inputs': [
            {'name': 'Serein_Engine_1.0.6_Rebuilt_Windows_Android_Source.zip', 'status': 'recovered_and_verified',
             'bytes': 2286319894, 'sha256': 'b432e3eab75fdf203bbce85f1d1dad493c1983f67819bde9abe591d996767b11'},
            {'name': 'P-Slice 3.4.2', 'status': 'native_stage_sources_ported', 'repository': 'https://github.com/Psych-Slice/P-Slice',
             'provenance': 'validation/native-stage-import-provenance.json'},
            {'name': 'Serein-engine-v1-1.0.8-beta1.zip', 'status': 'unavailable',
             'url': 'https://www.mediafire.com/file/aj5x17f2q3up37t/Serein-engine-v1-1.0.8-beta1.zip/file',
             'reason': 'The requested MediaFire page returned a SiteUnavailable HTML page; no actual ZIP bytes were recovered. Contents were not audited or merged.'},
            {'name': 'SereinEngine-android-installation-report.json', 'status': 'unavailable',
             'url': 'https://www.mediafire.com/file/5fdxauqdfy9rbmf/SereinEngine-android-installation-report.json/file',
             'reason': 'The requested MediaFire page returned SiteUnavailable HTML; no installation-report JSON bytes were recovered.'},
        ],
        'resolver': {
            'asset_selection': summary['asset_selection'],
            'packaging_enforcement': 'tools/stage_current_assets.py reapplies first-declared selected files immediately before Android packaging. Its output validation/current-assets-android.json is the independent packaging manifest when available.',
            'songs': 'Paths.formatToSongPath and PSliceSongPaths Erect/Nightmare resolution, without slugifying parentheses or changing supplied names.',
            'external_events': 'data/<normalized SONG.song>/events.json is included alongside chart events.',
            'handlers': 'Native registered classes, instantiated native stage helper dependencies, exact custom-event/note files and literal loaded-script names. A discovered source handler is not proof of visual equivalence.',
            'enabled_external_mods': 'Not assumed or executed; audit covers the bundled selected corpus.',
            'source_sha256': summary['production_source_sha256'],
        },
        'asset_repairs': repairs,
        'behavior_repairs': [
            {'name': 'Ten missing Erect/Pico native stage registrations', 'status': 'implemented',
             'details': 'Nine authentic P-Slice scene classes serve ten IDs; schoolPico shares SchoolErect as in upstream. Authored stage JSON offsets remain intact.',
             'provenance': 'validation/native-stage-import-provenance.json'},
            {'name': 'V-Slice Target Camera / Zoom Camera / Vslice Scroll Speed', 'status': 'implemented',
             'implementation': 'source/states/stages/pslice/scripts/VSliceEvents.hx'},
            {'name': 'cheer note animation', 'status': 'implemented_and_regression_checked',
             'implementation': 'source/backend/PSliceNoteAnimations.hx', 'primary_provenance': 'validation/cheer-primary-provenance.json',
             'regression': 'validation/pslice-cheer-regressions.log'},
            {'name': 'EnableMask event', 'status': 'implemented_and_regression_checked',
             'implementation': 'source/states/stages/pslice/erect/TankErect.hx', 'primary_provenance': 'validation/enablemask-primary-provenance.json',
             'regression': 'validation/pslice-stage-event-regressions.log'},
            {'name': 'SetHealthIcon event and lost supplied payload', 'status': 'implemented_and_regression_checked',
             'implementation': 'source/states/stages/pslice/scripts/VSliceEvents.hx', 'primary_provenance': 'validation/sethealthicon-primary-provenance.json',
             'regression': 'validation/pslice-health-icon-regressions.log',
             'scope': 'Explicit char 0/1 plus icon ID only. Extended V-Slice icon fields are unsupported. Future raw imports still preserve this event as unsupported for manual port.'},
        ],
        'preservation': {k: v for k, v in preservation.items() if k != 'files'},
        'missing_content_recovery': 'validation/missing-content-recovery.json',
        'native_stage_assets': {k: v for k, v in native.items() if k not in ['stages', 'scope']},
        'native_stage_registrations': [{'stage': x['stage'], 'native_class': x['native_class'], 'stage_definition': x['stage_definition']} for x in native['stages']],
        'menu_chart_bindings': bindings, 'songs': songs, 'weeks': weeks, 'not_selected_as_menu_difficulties': unused,
        'remaining_findings': remaining,
        'shader_scope': {'groups': len(catalog['shaders']), 'native_shader_policy': 'Ported shader classes use ErrorHandledShader/RuntimeShader and the shared mobile GLES compile path.', 'gpu_compilation_and_visual_comparison': 'not_run'},
        'limits': summary['unverified'] + ['The content audit is independent of final APK signing/installation and does not establish device compatibility.'],
        'artifacts': ['validation/content-android-catalog.json', 'validation/content-android-findings.json',
                      'validation/native-stage-asset-bindings.json', 'validation/content-preservation.json',
                      'validation/cheer-primary-provenance.json', 'validation/enablemask-primary-provenance.json',
                      'validation/sethealthicon-primary-provenance.json', 'validation/missing-content-recovery.json'],
    }
    (ROOT / 'validation/content-repair-report.json').write_text(json.dumps(record, ensure_ascii=False, indent=2) + '\n')
    lines = [
        '# Serein: проверка и исправления контента', '',
        'Дата: 6 ноября 2026. Основа — восстановленный исходный пакет 1.0.6; native-сцены перенесены из P-Slice 3.4.2.', '',
        f"**{counts['menu_bindings_pass']} из {len(bindings)} доступных привязок песня/сложность прошли статические проверки; {counts['menu_bindings_error']} имеют остающиеся замечания по поведению.** Проверены все {len(songs)} песни и {len(weeks)} описаний недель из текущего меню. Для каждой из 163 привязок в `validation/content-repair-report.json` записан явный `pass` или `error` и конкретные найденные причины.", '',
        'Этот результат проверяет структуру и доступность ресурсов, а также наличие обработчиков. Он не означает, что все песни пройдены на Android, что шейдеры проверены на GPU или что авторские офсеты визуально сопоставлены с эталоном.', '',
        '## Что восстановлено и исправлено', '',
        'У десяти Erect/Pico stage ID были JSON с координатами, но отсутствовал зарегистрированный renderer. Перенесены соответствующие настоящие сцены P-Slice, объекты, пиксельные диалоги, кат-сцены и эффекты. `schoolPico` использует `SchoolErect`, как в исходном P-Slice. Существующие авторские позиции не заменялись приблизительными значениями.', '',
        '| Stage ID | Native-класс |', '|---|---|',
    ]
    lines += [f"| `{x['stage']}` | `{x['native_class']}` |" for x in native['stages']]
    lines += ['', f"Для этих сцен разрешены все {native['literal_bindings']} проверяемых буквальных ссылок на ресурсы; отсутствующих ссылок — {native['unresolved_count']}. Выражения, собирающие имена динамически, и реальные кадры анимаций требуют отдельной runtime-проверки.", '',
              'Добавлен общий native-обработчик `Target Camera`, `Zoom Camera` и `Vslice Scroll Speed`. Он сохраняет формулы исходных camera offsets, длительности в шагах, easing, исходный zoom сцены и правила constant scroll. Встроенные события движка учитываются отдельно.', '',
              '### Точные изменения предоставленных файлов', '',
              '| Файл | Изменение |', '|---|---|']
    for repair in repairs:
        if 'old' in repair:
            change = f"`{repair['old']}` → `{repair['new']}`"
        elif 'old_arguments' in repair:
            change = f"`{repair['event']}` при {repair['strumTime']} ms: восстановлены аргументы `{repair['new_arguments']}` из первичного чарта"
        else:
            change = f"Побайтный alias предоставленного `{repair['source']}`"
        lines.append(f"| `{repair['path']}` | {change} |")
    lines += ['', 'В событиях Thorns и Blammed Erect заменено только имя по одному разу; все остальные байты, времена и аргументы сохранены. Обе Nene-копии побайтно совпадают с уже предоставленным оригинальным атласом. Они нужны из-за чувствительности Android к регистру имени. Аудио Test восстановлено побайтными aliases из предоставленного вложенного Codename layout; оригинальные аудиофайлы сохранены.', '',
              '### Подтверждённая семантика cheer и EnableMask', '',
              '`cheer` — отдельная анимационная пометка. Первичные скрипты FunkinCrew для Pico и Spooky подтверждают сброс `holdTimer`, принудительный запуск `cheer` и отсутствие последующего directional singing. Она не превращена в `Hey!`: у Pico эти анимации различаются. Новый helper работает с фактическим персонажем, учитывает `noAnimation`, opponent mode и GF, а светлые копии персонажей на сцене повторяют эту анимацию. Завершение использует существующий жизненный цикл `Character.specialAnim`, без придуманной фиксированной длительности. Исходные ноты и scoring path сохранены.', '',
              'Для `EnableMask` первичная сцена FunkinCrew задаёт точную последовательность: маска кровавого Tankman загружается, остаётся выключенной до события, затем включается. `TankErect` теперь хранит rim текущего противника, включает маску по событию и сбрасывает её при уничтожении сцены перед retry. При отключённых шейдерах и отсутствующем rim событие безопасно пропускается. Авторские параметры освещения P-Slice не заменялись.', '',
              'У `SetHealthIcon` в предоставленном Stress Pico были потеряны оба аргумента. Первичный `stress-chart-pico.json` содержит при 64500 ms точный payload `char: 1, id: tankman-bloody`; эти два значения восстановлены. Native-обработчик принимает `0` для player iconP1 и `1` для opponent iconP2 и вызывает `changeIcon(id)`. Он не реализует произвольные scale/offsets/flipX/isPixel/shouldBop. Импорт будущих raw V-Slice событий через shared converter по-прежнему помечает SetHealthIcon как unsupported и сохраняет исходный payload для ручного переноса.', '',
              'Контроль происхождения: `validation/cheer-primary-provenance.json`, `validation/enablemask-primary-provenance.json` и `validation/sethealthicon-primary-provenance.json` содержат официальные URL, проверенные Git blob SHA1 и SHA256 скачанных байтов. Источники: [FunkinCrew/funkin.assets](https://github.com/FunkinCrew/funkin.assets), [FunkinCrew/Funkin](https://github.com/FunkinCrew/Funkin) и [Psych-Slice/P-Slice](https://github.com/Psych-Slice/P-Slice). Лицензия P-Slice сохранена в `docs/licenses/P-Slice-Apache-2.0.txt`.', '',
              '## Статус всех песен', '',
              '`PASS` означает прохождение описанных статических проверок. `ERROR` означает остающуюся конкретную неполноту; это не обязательно запрещает запуск песни. Для отсутствующих сложности не создавались новые ноты.', '',
              '| Неделя | Песня | Предоставленные сложности | Итог |', '|---|---|---|---|']
    for song in songs:
        diffs = ', '.join(name for name, item in song['difficulties'].items() if item['chart'])
        lines.append(f"| `{song['week']}` | {song['name']} | {diffs} | {song['verdict'].upper()} |")
    lines += ['', '## Статус всех недель', '',
              'Список Story-сложностей — пересечение предоставленных чартов всех песен недели. В Freeplay сложности разрешаются для конкретной песни. Скрытые в Story Pico-недели остаются отмечены как скрытые; отсутствие Erect/Nightmare у части песен не маскируется выдуманным чартом.', '',
              '| Неделя | Story | Полные сложности недели | Итог |', '|---|---|---|---|']
    for week in weeks:
        lines.append(f"| `{week['id']}` | {'Видна' if week['story_visible'] else 'Скрыта исходным JSON'} | {', '.join(week['available_story_difficulties'])} | {week['verdict'].upper()} |")
    unresolved_events = sorted({x['event'] for x in remaining if x['code'] == 'unresolved_event_handler'})
    lines += ['', '## Остающиеся замечания', '']
    if unresolved_events:
        lines += ['### События без подтверждённого обработчика', '',
                  'В выбранном контенте остаются: ' + ', '.join('`' + x + '`' for x in unresolved_events) + '. Их семантика не подменяется предположением. Точный файл события, затронутые чарты и причины представлены ниже.', '',
                  '| Чарт | Замечание |', '|---|---|']
        for binding in bindings:
            if binding['verdict'] == 'error':
                description = '; '.join((x.get('event') or x.get('note_type') or x['code']) for x in binding['findings'])
                lines.append(f"| `{binding['chart']}` | {description} |")
        lines.append('')
    lines += ['### Не предоставленное аудио', '',
              'Ridge и Smash не входят в текущие недели. Их исходные чарты сохранены, но `Inst.ogg` отсутствует; у Ridge также нет требуемого player/fallback vocals. Соответствующее аудио не найдено ни в Source, ни в Windows, ни в центральном каталоге исходного Android APK из полного восстановленного ZIP. Оно не заменялось искусственными аудиофайлами.', '',
              'Для Test найдено настоящее предоставленное аудио в `assets/songs/test/song/`. Созданы побайтные aliases `assets/songs/test/Inst.ogg` и `Voices.ogg`, которые разрешаются Psych-loader. У Psych и Codename вариантов совпадают BPM 150 и все 484 направления/времена/sustain с точностью 0.01 ms; распределение этих нот по персонажам различается. Оно сохранено без изменений. Сопоставление, каталоги ZIP/APK и хеши записаны в `validation/missing-content-recovery.json`. Test остаётся вне текущего меню.', '',
              '### Пустые и служебные JSON', '',
              f"Обнаружено {counts['non_menu_status'].get('empty_placeholder', 0)} пустых файлов чартов; у 11 из них также отсутствует корректная скорость. Ещё {counts['non_menu_status'].get('animation_data', 0)} файла `picospeaker` являются данными анимации. Ни один из этих файлов не является выбранной сложностью в нынешних Story/Freeplay. Ноты в них не выдумывались, файлы не удалялись.", '',
              'Проверка относится к текущим описаниям недель. Если мод вручную объявит другую сложность, наличие JSON само по себе не гарантирует, что в нём есть игровые ноты.', '',
              '| Файл вне выбора меню | Статус | Нот/меток |', '|---|---|---|']
    for item in unused:
        lines.append(f"| `{item['path']}` | `{item['status']}` | {item['notes']} |")
    lines += ['', '### Прочие данные для ручной проверки', '',
              '- В `assets/shared/stages/mainStageErect.json` сохранена устаревшая preload-ссылка `images/erect/backDark`. Файл отсутствует, но перенесённая native-сцена его не использует; настоящие ссылки сцены прошли отдельную проверку. Исходная отсутствующая картинка не реконструировалась по догадке.',
              '- В `assets/shared/images/freeplay/freeplay-boyfriend/Animation.json` повторяется ключ `ACF` пять раз. Это обнаружено и сохранено для проверки авторского атласа; произвольное объединение ключей могло бы изменить анимацию.',
              '- ZIP 1.0.8 beta1 и installation-report JSON по двум MediaFire-ссылкам недоступны: страницы вернули `SiteUnavailable` HTML. Реальных файлов не получено, поэтому содержимое 1.0.8 не проверено и не включено в этот исходный пакет.', '',
              '## Проверка сохранности оригиналов', '',
              f"Сравнение с исходным ZIP прошло: {preservation['counts']['section_chart']} игровых chart JSON и {preservation['counts']['character_definition']} character JSON побайтно совпадают. Из {preservation['counts']['event_track']} event tracks два имеют ровно одну разрешённую замену имени, а третий — только подтверждённые аргументы SetHealthIcon. У {preservation['counts']['stage_definition']} stage JSON все авторские значения, включая позиции и camera offsets, сохранены; разрешены только три перечисленные замены preload-ключей. Непредусмотренных изменений — {len(preservation['unexpected_changes'])}.", '',
              'Подробные SHA256 каждого файла записаны в `validation/content-preservation.json`; отдельно проверены четыре новых aliases (два Nene и два Test audio) против оригинальных байтов внутри исходного ZIP. Эта проверка доказывает сохранение предоставленных значений; она не доказывает визуальную правильность исходных офсетов.', '',
              '## Resolver, дубликаты и границы проверки', '',
              f"Найдена {summary['counts']['duplicate_destinations']} runtime-позиция с различающимися физическими копиями. Выбор следует порядку `Project.xml`: первая декларация имеет приоритет. В Android это закрепляет `tools/stage_current_assets.py` перед упаковкой; поздний `base_game` не должен затереть текущие shared-файлы. Полный каталог хранит выбранную копию и SHA256 конкурирующих файлов.", '',
              f"Разобраны {summary['counts']['json_files_parsed']} JSON, {summary['counts']['physical_chart_files']} физических chart-файлов, {summary['counts']['charts']} выбранный runtime-чарт, {summary['counts']['characters']} character definitions, {summary['counts']['stages']} stage definitions, {summary['counts']['scripts']} asset-скриптов и {summary['counts']['shaders']} групп shader-исходников. Дополнительная `serein3d-demo` распознаётся как сцена с реальным 3D sidecar/model, а не как отсутствующий 2D renderer.", '',
              'Имена песен нормализуются как `Paths.formatToSongPath`, включая скобки в Pico Mix. Erect/Nightmare разрешаются по `PSliceSongPaths`. Учитываются встроенные события чартов и внешние `events.json`. Обработчик считается доступным только в зарегистрированном stage/global контексте либо как точный custom-event/custom-note файл; Blazin учитывает реально создаваемые делегаты боя.', '',
              'Не выполнены: визуальное прохождение песен, проверка задержки на устройстве, сравнение кадров/префиксов анимаций с эталоном, GPU-компиляция всех шейдеров, выполнение всех Lua/HScript и произвольных динамических путей, проверка сторонних включённых модов. Итог APK/подписи/установки устанавливается отдельной Android-сборкой и не выводится из этого статического отчёта.', '',
              '## Воспроизведение проверок', '',
              'Из корня проекта:', '', '```bash',
              'python3 tools/audit_native_stage_assets.py --platform android',
              'python3 tools/audit_serein_content.py --platform android',
              'python3 tools/verify_content_preservation.py --baseline /path/to/Serein_Engine_1.0.6_Rebuilt_Windows_Android_Source.zip',
              'python3 tools/test_pslice_cheer.py --haxe /path/to/haxe-4.3.7/haxe',
              'python3 tools/test_pslice_stage_events.py --haxe /path/to/haxe-4.3.7/haxe',
              'python3 tools/test_pslice_health_icon.py --haxe /path/to/haxe-4.3.7/haxe',
              'python3 tools/build_content_repair_report.py', '```', '',
              'Cheer regression выполняет 33 проверки настоящего helper и извлечённых без изменений production animation blocks, затем проверяет все пять исходных пометок в трёх чартах. EnableMask regression выполняет 14 проверок настоящих method bodies, последовательности событий, отключённых шейдеров и retry cleanup; отдельно сверяет исходное событие и PNG. SetHealthIcon regression выполняет девять проверок настоящей dispatch-ветки, затем сверяет восстановленный payload и предоставленный icon PNG. Sprite/shader doubles проверяют логику, а не работу GPU.', '']
    (ROOT / 'docs/CONTENT_REPAIRS.md').write_text('\n'.join(lines))
    print(json.dumps({'status': record['status'], 'bindings': len(bindings),
                      'pass': counts['menu_bindings_pass'], 'error': counts['menu_bindings_error'],
                      'songs': len(songs), 'weeks': len(weeks), 'remaining_findings': len(remaining)}, indent=2))


if __name__ == '__main__':
    main()
