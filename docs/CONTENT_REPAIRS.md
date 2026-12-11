# Serein: проверка и исправления контента

Дата: 6 ноября 2026. Основа — восстановленный исходный пакет 1.0.6; native-сцены перенесены из P-Slice 3.4.2.

**163 из 163 доступных привязок песня/сложность прошли статические проверки; 0 имеют остающиеся замечания по поведению.** Проверены все 43 песни и 16 описаний недель из текущего меню. Для каждой из 163 привязок в `validation/content-repair-report.json` записан явный `pass` или `error` и конкретные найденные причины.

Этот результат проверяет структуру и доступность ресурсов, а также наличие обработчиков. Он не означает, что все песни пройдены на Android, что шейдеры проверены на GPU или что авторские офсеты визуально сопоставлены с эталоном.

## Что восстановлено и исправлено

У десяти Erect/Pico stage ID были JSON с координатами, но отсутствовал зарегистрированный renderer. Перенесены соответствующие настоящие сцены P-Slice, объекты, пиксельные диалоги, кат-сцены и эффекты. `schoolPico` использует `SchoolErect`, как в исходном P-Slice. Существующие авторские позиции не заменялись приблизительными значениями.

| Stage ID | Native-класс |
|---|---|
| `limoRideErect` | `states.stages.pslice.erect.LimoRideErect` |
| `mainStageErect` | `states.stages.pslice.erect.MainStageErect` |
| `mallXmasErect` | `states.stages.pslice.erect.MallXmasErect` |
| `phillyStreetsErect` | `states.stages.pslice.erect.PhillyStreetsErect` |
| `phillyTrainErect` | `states.stages.pslice.erect.PhillyTrainErect` |
| `schoolErect` | `states.stages.pslice.erect.SchoolErect` |
| `schoolEvilErect` | `states.stages.pslice.erect.SchoolEvilErect` |
| `schoolPico` | `states.stages.pslice.erect.SchoolErect` |
| `spookyMansionErect` | `states.stages.pslice.erect.SpookyMansionErect` |
| `tankmanBattlefieldErect` | `states.stages.pslice.erect.TankErect` |

Для этих сцен разрешены все 258 проверяемых буквальных ссылок на ресурсы; отсутствующих ссылок — 0. Выражения, собирающие имена динамически, и реальные кадры анимаций требуют отдельной runtime-проверки.

Добавлен общий native-обработчик `Target Camera`, `Zoom Camera` и `Vslice Scroll Speed`. Он сохраняет формулы исходных camera offsets, длительности в шагах, easing, исходный zoom сцены и правила constant scroll. Встроенные события движка учитываются отдельно.

### Точные изменения предоставленных файлов

| Файл | Изменение |
|---|---|
| `assets/shared/stages/phillyStreets.json` | `sounds/sounds/fnf_loss_sfx-pico-gutpunch` → `sounds/fnf_loss_sfx-pico-gutpunch` |
| `assets/shared/stages/phillyStreets.json` | `sounds/sounds/fnf_loss_sfx-pico` → `sounds/fnf_loss_sfx-pico` |
| `assets/shared/stages/schoolEvilErect.json` | `images/weeb/erecr/evilSchoolBG` → `images/weeb/erect/evilSchoolBG` |
| `assets/shared/images/NenePixelKnifeToss.png` | Побайтный alias предоставленного `assets/shared/images/characters/nenePixel/nenePixelKnifeToss.png` |
| `assets/shared/images/NenePixelKnifeToss.xml` | Побайтный alias предоставленного `assets/shared/images/characters/nenePixel/nenePixelKnifeToss.xml` |
| `assets/shared/data/thorns/events.json` | `Trgger BG Ghouls` → `Trigger BG Ghouls` |
| `assets/shared/data/blammed-erect/events.json` | `SetCameraBop` → `Set Camera Bopping` |
| `assets/shared/data/stress-(pico-mix)/events.json` | `SetHealthIcon` при 64500 ms: восстановлены аргументы `['1', 'tankman-bloody']` из первичного чарта |
| `assets/songs/test/Inst.ogg` | Побайтный alias предоставленного `assets/songs/test/song/Inst.ogg` |
| `assets/songs/test/Voices.ogg` | Побайтный alias предоставленного `assets/songs/test/song/Voices.ogg` |

В событиях Thorns и Blammed Erect заменено только имя по одному разу; все остальные байты, времена и аргументы сохранены. Обе Nene-копии побайтно совпадают с уже предоставленным оригинальным атласом. Они нужны из-за чувствительности Android к регистру имени. Аудио Test восстановлено побайтными aliases из предоставленного вложенного Codename layout; оригинальные аудиофайлы сохранены.

### Подтверждённая семантика cheer и EnableMask

`cheer` — отдельная анимационная пометка. Первичные скрипты FunkinCrew для Pico и Spooky подтверждают сброс `holdTimer`, принудительный запуск `cheer` и отсутствие последующего directional singing. Она не превращена в `Hey!`: у Pico эти анимации различаются. Новый helper работает с фактическим персонажем, учитывает `noAnimation`, opponent mode и GF, а светлые копии персонажей на сцене повторяют эту анимацию. Завершение использует существующий жизненный цикл `Character.specialAnim`, без придуманной фиксированной длительности. Исходные ноты и scoring path сохранены.

Для `EnableMask` первичная сцена FunkinCrew задаёт точную последовательность: маска кровавого Tankman загружается, остаётся выключенной до события, затем включается. `TankErect` теперь хранит rim текущего противника, включает маску по событию и сбрасывает её при уничтожении сцены перед retry. При отключённых шейдерах и отсутствующем rim событие безопасно пропускается. Авторские параметры освещения P-Slice не заменялись.

У `SetHealthIcon` в предоставленном Stress Pico были потеряны оба аргумента. Первичный `stress-chart-pico.json` содержит при 64500 ms точный payload `char: 1, id: tankman-bloody`; эти два значения восстановлены. Native-обработчик принимает `0` для player iconP1 и `1` для opponent iconP2 и вызывает `changeIcon(id)`. Он не реализует произвольные scale/offsets/flipX/isPixel/shouldBop. Импорт будущих raw V-Slice событий через shared converter по-прежнему помечает SetHealthIcon как unsupported и сохраняет исходный payload для ручного переноса.

Контроль происхождения: `validation/cheer-primary-provenance.json`, `validation/enablemask-primary-provenance.json` и `validation/sethealthicon-primary-provenance.json` содержат официальные URL, проверенные Git blob SHA1 и SHA256 скачанных байтов. Источники: [FunkinCrew/funkin.assets](https://github.com/FunkinCrew/funkin.assets), [FunkinCrew/Funkin](https://github.com/FunkinCrew/Funkin) и [Psych-Slice/P-Slice](https://github.com/Psych-Slice/P-Slice). Лицензия P-Slice сохранена в `docs/licenses/P-Slice-Apache-2.0.txt`.

## Статус всех песен

`PASS` означает прохождение описанных статических проверок. `ERROR` означает остающуюся конкретную неполноту; это не обязательно запрещает запуск песни. Для отсутствующих сложности не создавались новые ноты.

| Неделя | Песня | Предоставленные сложности | Итог |
|---|---|---|---|
| `tutorial` | Tutorial | Easy, Normal, Hard | PASS |
| `week1-pico` | Bopeebo (Pico Mix) | Easy, Normal, Hard | PASS |
| `week1-pico` | Fresh (Pico Mix) | Easy, Normal, Hard | PASS |
| `week1-pico` | Dad Battle (Pico Mix) | Easy, Normal, Hard | PASS |
| `week1` | Bopeebo | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week1` | Fresh | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week1` | Dad Battle | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week2-pico` | Spookeez (Pico Mix) | Easy, Normal, Hard | PASS |
| `week2-pico` | South (Pico Mix) | Easy, Normal, Hard | PASS |
| `week2` | Spookeez | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week2` | South | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week2` | Monster | Easy, Normal, Hard | PASS |
| `week3-pico` | Pico (Pico Mix) | Easy, Normal, Hard | PASS |
| `week3-pico` | Philly Nice (Pico Mix) | Easy, Normal, Hard | PASS |
| `week3-pico` | Blammed (Pico Mix) | Easy, Normal, Hard | PASS |
| `week3` | Pico | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week3` | Philly Nice | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week3` | Blammed | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week4` | Satin Panties | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week4` | High | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week4` | Milf | Easy, Normal, Hard | PASS |
| `week5-pico` | Cocoa (Pico Mix) | Easy, Normal, Hard | PASS |
| `week5-pico` | Eggnog (Pico Mix) | Easy, Normal, Hard | PASS |
| `week5` | Cocoa | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week5` | Eggnog | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week5` | Winter Horrorland | Easy, Normal, Hard | PASS |
| `week6-pico` | Senpai (Pico Mix) | Easy, Normal, Hard | PASS |
| `week6-pico` | Roses (Pico Mix) | Easy, Normal, Hard | PASS |
| `week6` | Senpai | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week6` | Roses | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week6` | Thorns | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week7-pico` | Ugh (Pico Mix) | Easy, Normal, Hard | PASS |
| `week7-pico` | Guns (Pico Mix) | Easy, Normal, Hard | PASS |
| `week7-pico` | Stress (Pico Mix) | Easy, Normal, Hard | PASS |
| `week7` | Ugh | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week7` | Guns | Easy, Normal, Hard | PASS |
| `week7` | Stress | Easy, Normal, Hard | PASS |
| `weekend1-bf` | Darnell (BF Mix) | Easy, Normal, Hard | PASS |
| `weekend1-bf` | Lit Up (BF Mix) | Easy, Normal, Hard | PASS |
| `weekend1` | Darnell | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `weekend1` | Lit Up | Easy, Normal, Hard | PASS |
| `weekend1` | 2Hot | Easy, Normal, Hard | PASS |
| `weekend1` | Blazin' | Easy, Normal, Hard | PASS |

## Статус всех недель

Список Story-сложностей — пересечение предоставленных чартов всех песен недели. В Freeplay сложности разрешаются для конкретной песни. Скрытые в Story Pico-недели остаются отмечены как скрытые; отсутствие Erect/Nightmare у части песен не маскируется выдуманным чартом.

| Неделя | Story | Полные сложности недели | Итог |
|---|---|---|---|
| `tutorial` | Видна | Easy, Normal, Hard | PASS |
| `week1-pico` | Скрыта исходным JSON | Easy, Normal, Hard | PASS |
| `week1` | Видна | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week2-pico` | Скрыта исходным JSON | Easy, Normal, Hard | PASS |
| `week2` | Видна | Easy, Normal, Hard | PASS |
| `week3-pico` | Скрыта исходным JSON | Easy, Normal, Hard | PASS |
| `week3` | Видна | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week4` | Видна | Easy, Normal, Hard | PASS |
| `week5-pico` | Скрыта исходным JSON | Easy, Normal, Hard | PASS |
| `week5` | Видна | Easy, Normal, Hard | PASS |
| `week6-pico` | Скрыта исходным JSON | Easy, Normal, Hard | PASS |
| `week6` | Видна | Easy, Normal, Hard, Erect, Nightmare | PASS |
| `week7-pico` | Скрыта исходным JSON | Easy, Normal, Hard | PASS |
| `week7` | Видна | Easy, Normal, Hard | PASS |
| `weekend1-bf` | Скрыта исходным JSON | Easy, Normal, Hard | PASS |
| `weekend1` | Видна | Easy, Normal, Hard | PASS |

## Остающиеся замечания

### Не предоставленное аудио

Ridge и Smash не входят в текущие недели. Их исходные чарты сохранены, но `Inst.ogg` отсутствует; у Ridge также нет требуемого player/fallback vocals. Соответствующее аудио не найдено ни в Source, ни в Windows, ни в центральном каталоге исходного Android APK из полного восстановленного ZIP. Оно не заменялось искусственными аудиофайлами.

Для Test найдено настоящее предоставленное аудио в `assets/songs/test/song/`. Созданы побайтные aliases `assets/songs/test/Inst.ogg` и `Voices.ogg`, которые разрешаются Psych-loader. У Psych и Codename вариантов совпадают BPM 150 и все 484 направления/времена/sustain с точностью 0.01 ms; распределение этих нот по персонажам различается. Оно сохранено без изменений. Сопоставление, каталоги ZIP/APK и хеши записаны в `validation/missing-content-recovery.json`. Test остаётся вне текущего меню.

### Пустые и служебные JSON

Обнаружено 12 пустых файлов чартов; у 11 из них также отсутствует корректная скорость. Ещё 3 файла `picospeaker` являются данными анимации. Ни один из этих файлов не является выбранной сложностью в нынешних Story/Freeplay. Ноты в них не выдумывались, файлы не удалялись.

Проверка относится к текущим описаниям недель. Если мод вручную объявит другую сложность, наличие JSON само по себе не гарантирует, что в нём есть игровые ноты.

| Файл вне выбора меню | Статус | Нот/меток |
|---|---|---|
| `assets/shared/data/blammed-erect/blammed-erect.json` | `empty_placeholder` | 0 |
| `assets/shared/data/bopeebo-erect/bopeebo-erect.json` | `empty_placeholder` | 0 |
| `assets/shared/data/dad-battle-erect/dad-battle-erect-hard.json` | `empty_placeholder` | 0 |
| `assets/shared/data/darnell-erect/darnell-erect-easy.json` | `empty_placeholder` | 0 |
| `assets/shared/data/darnell-erect/darnell-erect.json` | `empty_placeholder` | 0 |
| `assets/shared/data/fresh-erect/fresh-erect.json` | `empty_placeholder` | 0 |
| `assets/shared/data/high-erect/high-erect.json` | `empty_placeholder` | 0 |
| `assets/shared/data/philly-nice-erect/philly-nice-erect.json` | `empty_placeholder` | 0 |
| `assets/base_game/shared/data/ridge/ridge.json` | `missing_original_audio` | 258 |
| `assets/shared/data/roses-erect/roses-erect.json` | `empty_placeholder` | 0 |
| `assets/shared/data/satin-panties-erect/satin-panties-erect.json` | `empty_placeholder` | 0 |
| `assets/base_game/shared/data/smash/smash.json` | `missing_original_audio` | 331 |
| `assets/shared/data/south-erect/south-erect.json` | `empty_placeholder` | 0 |
| `assets/shared/data/spookeez-erect/spookeez-erect.json` | `empty_placeholder` | 0 |
| `assets/shared/data/stress-(pico-mix)/picospeaker.json` | `animation_data` | 584 |
| `assets/shared/data/stress-(pico-mix)/stress-(pico-mix)-picospeaker.json` | `animation_data` | 584 |
| `assets/shared/data/stress/picospeaker.json` | `animation_data` | 505 |
| `assets/shared/data/test/test.json` | `not_selected` | 484 |

### Прочие данные для ручной проверки

- В `assets/shared/stages/mainStageErect.json` сохранена устаревшая preload-ссылка `images/erect/backDark`. Файл отсутствует, но перенесённая native-сцена его не использует; настоящие ссылки сцены прошли отдельную проверку. Исходная отсутствующая картинка не реконструировалась по догадке.
- В `assets/shared/images/freeplay/freeplay-boyfriend/Animation.json` повторяется ключ `ACF` пять раз. Это обнаружено и сохранено для проверки авторского атласа; произвольное объединение ключей могло бы изменить анимацию.
- ZIP 1.0.8 beta1 и installation-report JSON по двум MediaFire-ссылкам недоступны: страницы вернули `SiteUnavailable` HTML. Реальных файлов не получено, поэтому содержимое 1.0.8 не проверено и не включено в этот исходный пакет.

## Проверка сохранности оригиналов

Сравнение с исходным ZIP прошло: 305 игровых chart JSON и 82 character JSON побайтно совпадают. Из 66 event tracks два имеют ровно одну разрешённую замену имени, а третий — только подтверждённые аргументы SetHealthIcon. У 32 stage JSON все авторские значения, включая позиции и camera offsets, сохранены; разрешены только три перечисленные замены preload-ключей. Непредусмотренных изменений — 0.

Подробные SHA256 каждого файла записаны в `validation/content-preservation.json`; отдельно проверены четыре новых aliases (два Nene и два Test audio) против оригинальных байтов внутри исходного ZIP. Эта проверка доказывает сохранение предоставленных значений; она не доказывает визуальную правильность исходных офсетов.

## Resolver, дубликаты и границы проверки

Найдена 251 runtime-позиция с различающимися физическими копиями. Выбор следует порядку `Project.xml`: первая декларация имеет приоритет. В Android это закрепляет `tools/stage_current_assets.py` перед упаковкой; поздний `base_game` не должен затереть текущие shared-файлы. Полный каталог хранит выбранную копию и SHA256 конкурирующих файлов.

Разобраны 871 JSON, 305 физических chart-файлов, 181 выбранный runtime-чарт, 50 character definitions, 22 stage definitions, 39 asset-скриптов и 34 групп shader-исходников. Дополнительная `serein3d-demo` распознаётся как сцена с реальным 3D sidecar/model, а не как отсутствующий 2D renderer.

Имена песен нормализуются как `Paths.formatToSongPath`, включая скобки в Pico Mix. Erect/Nightmare разрешаются по `PSliceSongPaths`. Учитываются встроенные события чартов и внешние `events.json`. Обработчик считается доступным только в зарегистрированном stage/global контексте либо как точный custom-event/custom-note файл; Blazin учитывает реально создаваемые делегаты боя.

Не выполнены: визуальное прохождение песен, проверка задержки на устройстве, сравнение кадров/префиксов анимаций с эталоном, GPU-компиляция всех шейдеров, выполнение всех Lua/HScript и произвольных динамических путей, проверка сторонних включённых модов. Итог APK/подписи/установки устанавливается отдельной Android-сборкой и не выводится из этого статического отчёта.

## Воспроизведение проверок

Из корня проекта:

```bash
python3 tools/audit_native_stage_assets.py --platform android
python3 tools/audit_serein_content.py --platform android
python3 tools/verify_content_preservation.py --baseline /path/to/Serein_Engine_1.0.6_Rebuilt_Windows_Android_Source.zip
python3 tools/test_pslice_cheer.py --haxe /path/to/haxe-4.3.7/haxe
python3 tools/test_pslice_stage_events.py --haxe /path/to/haxe-4.3.7/haxe
python3 tools/test_pslice_health_icon.py --haxe /path/to/haxe-4.3.7/haxe
python3 tools/build_content_repair_report.py
```

Cheer regression выполняет 33 проверки настоящего helper и извлечённых без изменений production animation blocks, затем проверяет все пять исходных пометок в трёх чартах. EnableMask regression выполняет 14 проверок настоящих method bodies, последовательности событий, отключённых шейдеров и retry cleanup; отдельно сверяет исходное событие и PNG. SetHealthIcon regression выполняет девять проверок настоящей dispatch-ветки, затем сверяет восстановленный payload и предоставленный icon PNG. Sprite/shader doubles проверяют логику, а не работу GPU.
