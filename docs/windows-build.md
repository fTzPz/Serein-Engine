# Windows x64: сборка Serein Engine

Этот кандидат сохраняет фактически восстановленную версию **1.0.6**, build **20004**, с названием **Friday night funkin: Serein engine**. Его Windows EXE собирается из тех же исправленных игровых исходников, что и Android APK. В Windows используются определения `windows` и `desktop`; определения `mobile` и `android` отсутствуют. Создание сенсорного управления и пункты Android-настроек ограничены мобильной веткой исходников.

## Закреплённый инструментарий

Путь сборки — Linux x86_64 / Ubuntu 24.04, Python 3.12+, Haxe 4.3.7, Neko 2.4.1 и MinGW-w64 GCC из Ubuntu-пакета `13.2.0-6ubuntu1+26.1` (компилятор сообщает `13-posix`). Binutils: `2.41.90.20240122-1ubuntu1+11.4`; заголовки/runtime MinGW-w64: `11.0.1-3build1`.

`tools/windows-cross-toolchain-lock.json` содержит URL, размеры и SHA256 всех семи MinGW-пакетов, а также архивов Haxe и Neko. При подготовке пакеты MinGW были сверены с индексами Ubuntu, хеши которых проверены по подписанному `InRelease`; подпись проверена штатным ключом Ubuntu Archive. Bootstrap скачивает и распаковывает эти `.deb` локально через `dpkg-deb -x`, не меняя системную установку пакетов. Для Haxe/Neko зафиксированы SHA256 полученных официальных релизных архивов; отдельные опубликованные upstream checksums в использованных метаданных отсутствовали.

19 исходных Haxe-зависимостей закреплены коммитами в `tools/dependency-lock.json`. Для Windows используются готовые x64 Lime/VLC библиотеки и MinGW-архив LuaJIT из этих зафиксированных зависимостей. Discord RPC компилируется из исходников.

## Воспроизведение

Команды выполняются из корня распакованного проекта. На хосте нужны Python 3.12 с `venv`, Git, `dpkg-deb`, `flock` и обычные runtime-библиотеки Ubuntu 24.04 для GCC. Путь в `--toolchain` можно заменить собственным абсолютным каталогом; он должен совпадать в последующих командах.

```bash
python3 tools/setup_windows_cross.py --toolchain "$PWD/.toolchain"
python3 -m venv .venv
.venv/bin/python -m pip install -r tools/requirements-windows.txt

source tools/env_windows_cross.sh "$PWD/.toolchain"
.venv/bin/python tools/setup_deps.py
export SEREIN_PYTHON="$PWD/.venv/bin/python"
bash tools/build_windows_cross.sh "$PWD/.toolchain"
```

Виртуальное окружение Python обязательно для этого примера: глобальная установка `pip` и обход PEP 668 не нужны. `tools/build_cross.sh` сохранён как совместимый вход в ту же команду сборки.

Готовая игра находится в `export/release/windows/bin/`. Запускаемый файл — `SereinEngine.exe`; вместе с ним нужны DLL, `lime.ndll`, `assets/`, `mods/` и `plugins/` из этого каталога. Передавать один EXE без этих файлов недостаточно.

Скрипт также создаёт полный `dist/SereinEngine-Windows-build20004.zip` с игрой и лицензиями. После записи ZIP каждое содержимое перечитывается и сверяется по размеру и SHA256; рядом сохраняется SHA256 самого архива. `tools/package_windows.py` можно отдельно применить к уже успешно проверенному runtime.

GitHub Actions workflow `.github/workflows/serein-native-windows.yml` воспроизводит этот путь на Ubuntu 24.04 и загружает весь Windows runtime только после успешной компиляции, линковки и проверок. Само наличие workflow не означает, что он уже выполнялся в GitHub.

## Что делает Windows-подготовка

`tools/prepare_cross.py` применяет небольшие идемпотентные изменения к закреплённым Lime/hxcpp: разрешает Windows C++ target при явном `-mingw` на Linux вместо Neko, исправляет написание `__declspec` и задаёт MinGW resource compiler/linker flags. Эти изменения воспроизводятся из скрипта; локальные каталоги `.haxelib` не являются частью исходного ZIP.

Скрипт сборки требует отдельные проектные копии Lime/hxcpp и отказывается изменять внешние shared registrations. На время Lime/Haxe/native-прохода удерживается lock одного Windows target. Перед новым проходом старый success marker удаляется; источник проверяется до и после генерации и после линковки. Кэш чужих native objects не используется.

`tools/prepare_windows_resources.py` читает имя, версию и build-number из `Project.xml`, а иконку — из `art/serein/icon.ico`. Он создаёт VERSIONINFO и ICO для resource compiler без отдельного старого названия или ручного номера версии.

## Проверяемый результат

Основные отчёты лежат в `validation/`:

- `windows-cross-toolchain.json`: реальные версии, проверенные SHA256 семи пакетов, компиляция и линковка небольшого PE fixture. Это проверка инструментария, не игровой EXE.
- `windows-dependency-inputs.json`: реальные коммиты зависимостей, SHA256 cross-изменений и native library inputs.
- `windows-haxe-generation.log` и `windows-native-build.log`: настоящие Haxe/C++ команды и диагностика.
- `jslice-windows-success.json`: fingerprint текущих игровых входов и SHA256 успешно слинкованного игрового EXE.
- `windows-verification.json`: x64 архитектура каждого PE-модуля, библиотечные импорты и локальные экспортируемые символы, GUI subsystem, точные VERSIONINFO строки, встроенные кадры ICO, исходный fingerprint и побайтная сверка упакованных ресурсов.
- `current-assets-windows.json` и `windows-plugins.json`: выбранные по Project.xml игровые ресурсы и поставленные VLC plugins.
- `windows-paths.json`: отсутствие конфликтов Windows casefold и точные изменения только в Windows staging.
- `windows-package-zip.json` и `windows-package-files.json`: SHA256 полного ZIP и всех его проверенных файлов.

В исходном шаблоне модов найдены два разных текста `README.txt`/`readme.txt`, которые конфликтуют на Windows. При упаковке только короткий 48-байтный `mods/README.txt` с заранее проверенным SHA256 переносится в `mods/README-Optional-Mods.txt`; существующий другой файл не заменяется. Оба текста сохраняются, исходники не меняются. Любой другой конфликт с разными байтами останавливает сборку; одинаковые по байтам case aliases можно дедуплицировать с записью в отчёте.

Windows VLC проверяется по фактически выбранному набору: закреплённый hxvlc плюс три объявленных в Project.xml P-Slice text renderers (`libfreetype_plugin.dll`, `libsapi_plugin.dll`, `libtdummy_plugin.dll`). Старый `verify_pslice_plugins.py` сравнивал runtime со всеми 361 историческими vendor-файлами, хотя Project выбирает лишь этот overlay; для текущей сборки применяется `tools/windows_plugins.py`. Сохранность всех 361 исходных vendor-файлов проверяется отдельно. Staging восстанавливает выбранный overlay после Lime, который иначе перезаписывал два его файла stock-версиями.

После замены DLL из Windows runtime исключается только сгенерированный stock `plugins/plugins.dat`. Его размер и SHA256 записаны в отчёте. В закреплённом `hxvlc/impl/Instance.hx`, `defaultArgs()`, наличие этого файла включает `--no-plugins-scan`, а отсутствие — `--reset-plugins-cache`; поэтому первый запуск обнаружит фактически поставленный набор модулей. Импорты всех трёх overlay DLL сверяются с экспортами поставленного libvlccore. Проверка импорта не объявляется проверкой исполнения декодеров.

Проверка ICO сравнивает полные байты каждого встроенного изображения, размеры и глубину цвета. Единственная нормализация метаданных — `planes=0` в PNG-кадрах исходной ICO к `planes=1`, который записывает GNU windres; изображения не перекодируются.

Компиляция и проверка PE не заменяют запуск на Windows. В отчётах `windows_execution_tested` остаётся `false`, пока отдельно не проверены запуск, графика, звук и управление на настоящем Windows runtime. Прохождение всех песен и GPU-шейдеров из статической проверки не следует.
