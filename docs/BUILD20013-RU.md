# Serein Engine 2.0.1 · сборка 20013

Исходники для компиляции зафиксированы в [a9d1979](https://github.com/fTzPz/Serein-Engine/commit/a9d19792a9975b4fc696713313324714377c65ed). В той же [рабочей ветке](https://github.com/fTzPz/Serein-Engine/tree/work/serein-preview5-20261217) находятся дополнительные проверки и этот документ. Сборка предназначена для тестирования. Полное совпадение с Feature Preview #5 не подтверждено.

## Установка

Для каждого пакета нужны оба тома одного архива. Сохраните их в одной папке с исходными окончаниями `.7z.001` и `.7z.002`. В архиваторе с поддержкой многотомных 7z выберите первый том и команду извлечения. Второй том будет прочитан автоматически. Устанавливается извлечённый APK. Пользователям Windows нужно дополнительно распаковать полученный ZIP.

**Realme Neo 8.** Используйте вариант arm64-v8a. Universal подходит для обеих поддерживаемых архитектур ARM. Отдельная версия armeabi-v7a предназначена для устройств, на которых доступен 32-битный режим. Выберите один APK. Пакеты имеют одинаковый идентификатор `org.serein.engine` и код версии 20013. Минимальный уровень Android API 23, целевой 36.

**Сохранения.** Сборка подписана тестовым ключом, отличным от ключа 20012. До установки скопируйте данные и моды в отдельное место. При конфликте подписей оставьте старую установку до переноса данных либо соберите новую версию с исходным ключом. Удаление прежнего приложения может удалить его локальные данные. Ключи и пароли владельца в поставку не входят.

**Windows x64.** Запускайте `SereinEngine.exe` из распакованной папки с DLL, `lime.ndll`, `plugins` и `assets`. Отдельный EXE требует тех же файлов. Цифровая подпись издателя для Windows не добавлялась.

## Что входит в версию

- Основой послужила `work/serein-foundation-20261214` с 15 коммитами поверх `develop`. Выборочно перенесены исправления из `feat/vslice-packs` для конвертеров, скриптов, анимаций, недель и рекордов. История основной ветки сохранена.
- Freeplay читает локальные пары chart и metadata V-Slice. Сменить доступный микс можно клавишами Q и E, щелчком или касанием имени микса. Вариация требует собственного чарта. Рекорды разделены по пакету, песне, вариации, сложности и стороне. Сохранение импортированного чарта из редактора требует выбора нового файла.
- В настройке Gameplay Profile доступны Auto, V-Slice, Psych Legacy, Psych Modern и Serein Native. Выбор действует при следующем запуске песни. В режиме Auto загрузчик V-Slice включает свой профиль. Для Psych можно задать поле `psychEngineVersion` со значением `0.6.3`, `0.7.3` или `1.0.6` в `pack.json`, либо указать точное имя профиля в `sereinProfile`. При неопределённом формате сохраняется поведение Serein.
- Для V-Slice добавлены расчёт очков PBOT1, границы оценок, изменение здоровья, расчёт ранга, очки за время удержания и штраф за раннее отпускание. На Android отдельная очередь обрабатывает касания, которые начались и закончились между двумя кадрами.
- Регуляторы Instrumental, Player Vocals, Opponent Vocals и Backing Vocals действуют вместе с прежними настройками звука. Поддержаны дополнительные дорожки ролей в доступных раскладках.
- В Codename учитываются именованные позиции персонажей на одной линии и индивидуальные параметры сцены, включая нулевую непрозрачность. Проверка файлов Shucks ограничена структурой данных и синтаксисом.
- Сохранены два последующих коммита с освещением Backstage Erect и событием `Serein Backstage Light` в редакторе чартов. Допустимые значения первой строки — `dad`, `bf`, `gf`, `all`, `dim`, `ambient`. Во второй строке задаётся длительность перехода от 0,06 до 3 секунд.
- Для Android добавлена сборка отдельных ABI через свойство Gradle `sereinAbi`. Автоматическая проверка сопоставляет подписи и нативные библиотеки одиночных и универсального APK с результатами компиляции.

## Как загрузить локальную песню

Разместите мод в `mods/<пакет>/`, включите его в менеджере модов и заново откройте Freeplay. Поддерживаются пути `gameplay/songs/<id>/` и `songs/<id>/` внутри пакета. Для раздельной раскладки используйте `data/songs/<id>/` для JSON и `songs/<id>/` для аудио. Выберите один вариант расположения для каждой вариации.

Например, для локальной песни с идентификатором `pulse` нужны `pulse-metadata.json`, `pulse-chart.json` и `Inst.ogg`. Для вариации `alt` нужны `pulse-metadata-alt.json` и `pulse-chart-alt.json`. Инструментал выбирается по `playData.characters.instrumental`. Если поле равно `alt`, загрузчик ищет `Inst-alt.ogg`. Голоса разрешаются по именам ролей и вариации. Список сложностей берётся из `playData.difficulties`. Событие CustomEvent передаётся обработчику `onVSliceEvent(name, json, time)`. Для воспроизведения авторского эффекта нужен соответствующий сценарий.

Новые официальные графические и музыкальные ресурсы Preview #5 и тестовые моды не включены. В пакетах остались материалы исходного проекта Serein. Перед распространением проверьте лицензии на каждый набор ресурсов. Устанавливайте только доверенные моды, поскольку они могут содержать исполняемые скрипты.

## Сборка из исходников

Использовался Linux x86_64. Установите Git, Python 3.12 с модулем venv, bash, util-linux с flock, unzip и стандартные средства сборки C++. Выделите свободное место для Android SDK, обоих наборов объектов hxcpp и архивов. Запускайте команды в чистом каталоге. Версии библиотек зафиксированы в `tools/dependency-lock.json`. Нужны Haxe 4.3.7, JDK 17, SDK 36, Build Tools 36.0.0, NDK 27.3.13750724 и Gradle 8.11.1. Установщики ниже загружают закреплённые версии в локальные папки.

```bash
git clone --branch work/serein-preview5-20261217 --single-branch https://github.com/fTzPz/Serein-Engine.git
cd Serein-Engine
python3 -m venv .venv
source .venv/bin/activate
python3 -m pip install -r tools/requirements-windows.txt -r tools/requirements-android.txt
python3 tools/setup_deps.py
```

Для установки из архива библиотек замените последнюю строку на `python3 tools/restore_dependency_kit.py /path/to/SereinEngine-20012-Libraries.zip`. У сборок 20012 и 20013 идентичный файл зависимостей. Утилита проверяет идентификаторы коммитов и применяет закреплённые патчи. Она рассчитана на чистый каталог без заполненной .haxelib. Пакеты SScript 7.7.0 и HScript Improved находятся в vendor исходного проекта. Для SDK, JDK, NDK, MinGW и первого запуска Gradle нужен доступ к поставщикам инструментов.

### Windows x64 через MinGW

```bash
python3 tools/setup_windows_cross.py --toolchain "$PWD/.toolchain-win"
HXCPP_COMPILE_THREADS=4 bash tools/build_windows_cross.sh "$PWD/.toolchain-win"
```

Архив с EXE и DLL появится в dist. Проверка сверяет хеш сборки, архитектуру PE, импорты DLL, плагины и ресурсы.

### Android

```bash
python3 tools/bootstrap_android.py --build-only --root "$PWD/.toolchain-android"
source tools/env_android.sh "$PWD/.toolchain-android"
export ANDROID_HOME="$ANDROID_SDK_ROOT"
export HXCPP_COMPILE_THREADS=3
bash tools/build_android.sh debug
python3 tools/build_apk_variants.py --variant debug --output-dir dist
```

Первая команда сборки компилирует ARM64 и ARMv7, создаёт и проверяет единый APK в export. Последняя команда переиспользует готовые нативные библиотеки и выпускает три APK в dist. Для продолжения после прерванной упаковки можно добавить флаг `--resume`. Каждый найденный APK проходит повторную проверку.

Для собственной релизной подписи передайте через защищённое окружение SEREIN_KEYSTORE, SEREIN_KEY_ALIAS, SEREIN_KEYSTORE_PASSWORD и SEREIN_KEY_PASSWORD и укажите `release` вместо `debug` в обеих командах сборки. Не добавляйте ключи в Git или общие архивы.

### Проверка всего комплекта

```bash
python3 tools/verify_build_matrix.py --windows-zip dist/SereinEngine-Windows-build20013.zip --apk-dir dist
python3 tools/test_apk_variants.py
python3 tools/test_preview5.py
python3 tools/test_song_audio.py
python3 tools/test_lane_touch_tracker.py
python3 tools/test_codename_runtime.py
python3 tools/test_mod_archive.py
EGL_PLATFORM=surfaceless python3 tools/test_backstage.py
haxe -cp shared -cp tests/converter -lib moonchart --run ConverterTests
```

Для программного теста GLES нужны доступные локальные библиотеки EGL и GLES 2. С отдельной копией ресурсов можно запустить `haxe -cp shared -cp tests -lib moonchart --run CorpusCheck /path/to/assets`. Корневая папка должна содержать gameplay/songs. Для проверки собственного пакета Codename с папками songs и data выполните `python3 tools/test_codename_pack.py /path/to/mod`. Этот тест разбирает скрипты без запуска.

## Границы проверки

Компиляция и статическая проверка пакетов не подтверждают запуск, FPS, расход памяти, восстановление сохранений и синхронизацию звука на реальных устройствах. Профили очков не обеспечивают реализацию всех API старых движков. Перенос всего контента и поведения Feature Preview #5, рендерер BGFX, MiniAudio, новые DSP, вся система кат-сцен, полная совместимость модов и единый комплекс редакторов Serein Studio остаются незавершёнными.
