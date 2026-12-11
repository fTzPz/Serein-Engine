SEREIN ENGINE — РАЗРАБОТКА В VISUAL STUDIO CODE

Название игры: Friday night funkin: Serein engine.
Visual Studio Code — редактор, в котором открываются исходники, выполняются
проверки Haxe и запускаются сборки Windows EXE и Android APK.
Внутриигровые Chart Editor, Chart Generator, Character Editor и Stage Editor
остаются инструментами самого движка.

ОТКРЫТЬ ПРОЕКТ

Откройте файл Serein-Engine.code-workspace либо всю папку с Project.xml:
File → Open Folder… → папка исходников Serein.
При открытии одного .hx-файла задачи и настройки проекта не подключаются.

Файлы рабочего пространства:
  Serein-Engine.code-workspace — переносимый workspace с путём к текущей папке;
  .vscode/settings.json — профили Haxe и исключения для больших кешей;
  .vscode/tasks.json — установка инструментов, проверки и нативная сборка;
  .vscode/extensions.json — рекомендации Haxe, Lime/OpenFL, Python и WSL;
  tools/vscode_task.sh — единая точка запуска задач;
  tools/vscode_build.sh — совместимость с прежними именами команд.

Установите рекомендуемые расширения Haxe (nadako.vshaxe) и Lime
(openfl.lime-vscode-extension) через Extensions → Recommended.
Python удобен для tools/*.py. Компиляторы и Android SDK устанавливаются
отдельно; расширение редактора их не заменяет.

WINDOWS, LINUX И WSL

Готовые задачи выполняются на Linux x86-64. Для Windows используется
MinGW cross compiler, для Android — NDK. Закреплённые Linux-пакеты MinGW
рассчитаны на Ubuntu 24.04 x86-64.

На Windows используйте WSL 2 с Ubuntu 24.04 и расширение Microsoft WSL
(ms-vscode-remote.remote-wsl). Откройте исходники командой code . из WSL
или выполните WSL: Reopen Folder in WSL. Установите Haxe/Lime extensions
в среду WSL. Путь к инструментам в таком окне — Linux-путь, например
/home/your-name/serein-tools. Исходники лучше хранить в файловой системе WSL.

Скрипты проверяют Linux x86-64 перед запуском. Git Bash в обычном окне
Windows не предоставляет эту среду. Для macOS и ARM-хоста готовые задачи
этой поставки не настроены.

ПЕРВАЯ УСТАНОВКА ИНСТРУМЕНТОВ

Для Ubuntu 24.04 нужны Python 3.12+, venv, Git, dpkg-deb и библиотеки MinGW:

  sudo apt-get update
  sudo apt-get install git python3 python3-venv dpkg build-essential libmpc3 libmpfr6 libgmp10 libisl23 zlib1g libzstd1 util-linux

Затем в VS Code откройте Terminal → Run Task… и выберите:

  Serein: Install Windows toolchain (Linux/WSL)
  Serein: Install Android toolchain (Linux/WSL)

Для двух платформ выполните обе задачи последовательно и укажите одну
папку инструментов. По умолчанию это .toolchain рядом с Project.xml.
Установщики используют версии и SHA256 из lock-файлов, создают Python venv
в TOOLCHAIN_ROOT/python и восстанавливают закреплённые Haxe-библиотеки.
Скачивание требует доступа к серверам поставщиков и Git-зависимостям.

Те же действия из терминала в папке Project.xml:

  export SEREIN_TOOLS="$PWD/.toolchain"
  bash tools/vscode_task.sh setup-windows "$SEREIN_TOOLS"
  bash tools/vscode_task.sh setup-android "$SEREIN_TOOLS"

Для существующих инструментов укажите их папку при запуске задачи.
Относительный путь считается от Project.xml. Пробелы допустимы; кавычки
в поле ввода добавлять не нужно. Путь передаётся отдельным аргументом.
SEREIN_VENV позволяет выбрать уже подготовленную Python venv.

После переноса проекта выполните Serein: Restore locked Haxe dependencies.
Это обновляет локальные регистрации .haxelib и подготавливает HXCPP.
Версии библиотек заданы в tools/dependency-lock.json; haxelib update
не входит в этот процесс восстановления.

ПОДСКАЗКИ И ДИАГНОСТИКА HAXE

Чтобы редактор увидел закреплённый Haxe, запустите его из терминала
с подготовленным окружением:

  export SEREIN_TOOLS="$PWD/.toolchain"
  source "$SEREIN_TOOLS/python/bin/activate"
  source tools/env_windows_cross.sh "$SEREIN_TOOLS"
  code Serein-Engine.code-workspace

Если VS Code уже открыт без нужного PATH, закройте это окно и откройте
его из подготовленного терминала. Личный путь к Haxe можно задать
в User Settings; общие файлы проекта не содержат путей к чужому компьютеру.

В Terminal → Run Task… выполните:

  Serein: Check toolchain
  Serein: Generate Windows IDE configuration
  Serein: Generate Android IDE configuration  (если Android tools установлены)

Generate создаёт HXML через Lime update. Затем выполните Haxe: Select
Configuration и выберите Windows x64 или Android ARM64. Профили используют
реальные include paths и defines соответствующей цели. После изменения
Project.xml или зависимостей повторите Generate. Исходный ZIP не содержит
export/, поэтому после распаковки HXML нужно создать заново.

Ctrl+Shift+B запускает Serein: Typecheck Windows x64. Отдельная задача
Serein: Typecheck Android ARM64 проверяет Android. Эти проверки выполняют
Haxe --no-output; готовые EXE/APK создаются задачами Build.
Ошибки и предупреждения Haxe попадают в Problems с разной severity.
Нажатие на запись открывает файл и строку. Для типовых C++ сообщений
подключён стандартный problem matcher GCC.

ТЕСТЫ ИЗ VS CODE

Serein: Test chart generator and song audio — генерация по PCM, чтение
  реального OGG, сохранение песни и проверки путей/режимов вокала.
  Для OGG-fixture нужен ffmpeg с libvorbis: sudo apt-get install ffmpeg.
  При другом расположении ffmpeg задайте SEREIN_FFMPEG.
Serein: Test options — проверки меню настроек.
Serein: Test content — пути песен, контент, офсеты и runtime-нормализация.
Serein: Test 3D — выбор моделей, анимации и интеграция сцены.
Serein: Test shaders (GLSL + GLES) — GLSL-компиляция и программный GLES.
Serein: Replay recorded regression suites — повторяет список suites
  из validation/build<текущий номер>/tests.json. Этот отчёт должен быть
  предварительно сформирован проверкой поставки.

JSON-отчёты Python-наборов записываются в validation/vscode/.
В задаче генератора результат прямого Haxe-теста ChartGeneratorTest
выводится в терминал; generator.json содержит проверки сохранения песни
и аудио. Полный записанный набор, включая связь генератора с игровым
offset и перемотку Chart Editor, запускает Replay recorded regression suites.
Для тестов GLSL/GLES установите glslang-tools, libegl1, libgl1-mesa-dri,
libgles2. Можно задать GLSLANG_VALIDATOR либо использовать инструмент
TOOLCHAIN_ROOT/shader-tools/system/usr/bin/glslangValidator.
Тесты на программном GLES и синтетических аудиоданных проверяют свой
ограниченный набор сценариев; игровую проверку на устройстве проводят отдельно.

СОБРАТЬ WINDOWS EXE И ANDROID APK

После изменения кода сначала выполните обе задачи Typecheck, затем:

  Serein: Build Windows x64 ZIP (Linux/WSL)
  Serein: Build Android universal APK (Linux/WSL)

Они запускают tools/build_windows_cross.sh и tools/build_android.sh.
Windows-задача компилирует C++, линкует EXE, проверяет комплект и упаковывает
его в ZIP. Android-задача компилирует ARM64 и ARMv7 и собирает единый APK.
Выберите 2 потока C++ при ограниченной памяти; по умолчанию предлагается 4.

Не редактируйте source, shared, assets или Project.xml во время сборки:
скрипты сверяют хеши исходников и отклоняют несовпадающий результат.
Задачи workspace используют общий lock, а нативные скрипты — собственные
locks. Последовательно запускайте сборку и восстановление зависимостей;
внешний терминал не должен менять общие HXML во время этой работы.

Выходные файлы после успешной сборки и проверки:
  export/release/windows/bin/SereinEngine.exe — вместе с соседними файлами;
  dist/SereinEngine-Windows-build<номер>.zip — полный пакет Windows;
  export/SereinEngine-android-debug.apk — APK для ARM64 и ARMv7.
Номер берётся из Project.xml. Подробные журналы находятся в validation/.
При ошибке задача сохраняет код ошибки и выводит последние свежие журналы
в терминал. Проверка Haxe сама по себе не подтверждает сборку этих пакетов.

Android-задача выпускает debug-вариант. Для обновления поверх уже
установленной версии нужен тот же ключ подписи. Ключи и пароли хранятся
отдельно от workspace и публичного архива исходников.

ПРОВЕРКА ИМПОРТИРОВАННЫХ РЕСУРСОВ

Упаковка сверяет импортированные ресурсы Codename с контрольными суммами.
Их исходное происхождение сохранено в tools/codename-runtime-imports.json.
Две намеренные правки шейдеров build 20007 описаны отдельно в
tools/codename_resource_manifest.py: там указаны исходные и текущие SHA256,
размеры и причины изменений. Неучтённая правка останавливает упаковку.
При дальнейшей работе над такими ресурсами сначала проверьте изменение,
затем обновите его точную запись в helper; исходный список импорта
сохраняйте как историю происхождения. Проверка этого механизма:
  python3 tools/test_codename_resource_manifest.py

ПРЯМАЯ СБОРКА В WINDOWS С MSVC

INSTALL_HAXE_LIME_MSVC.cmd, BUILD_SEREIN_WINDOWS.cmd и
README_INSTALL_HAXE_LIME_MSVC_RU.md описывают другую схему: Haxe/Lime/HXCPP
работают прямо в Windows с Visual Studio C++ Build Tools и Windows SDK.
При таком способе Visual Studio Code остаётся редактором проекта.

Для MSVC используйте отдельную копию исходников и зависимости,
восстановленные в Windows. Linux-пути .haxelib/.dev и профиль mingw
из этого workspace относятся к задачам Linux/WSL. Выберите Windows/MSVC
в Lime extension для нативного setup. Задачи этой поставки не запускают
установщик MSVC и не считают этот путь проверенным результатом cross-сборки.

СОВМЕСТИМОСТЬ КОМАНД

Старые вызовы tools/vscode_build.sh windows, android, check-windows,
check-android перенаправляются в единый vscode_task.sh. setup-windows
и setup-android тоже поддерживаются. Если прежняя .venv существует,
совместимый wrapper использует её; новые задачи используют TOOLCHAIN_ROOT/python.

СПРАВОЧНЫЕ ИСТОЧНИКИ

VS Code tasks: https://code.visualstudio.com/docs/debugtest/tasks
Workspace: https://code.visualstudio.com/docs/editing/workspaces/workspaces
Переменные и inputs: https://code.visualstudio.com/docs/reference/variables-reference
WSL: https://code.visualstudio.com/docs/remote/wsl
Haxe extension: https://github.com/vshaxe/vshaxe
Lime extension: https://marketplace.visualstudio.com/items?itemName=openfl.lime-vscode-extension
