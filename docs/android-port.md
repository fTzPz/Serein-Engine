# Serein: собственный Android target

Android-приложение получает идентификатор **`org.serein.engine`**. Оно использует
восстановленные исходники Serein и выбранные нативные компоненты P-Slice 3.4.2.
Это адаптация платформенного слоя, а не полная замена движка исходниками P-Slice.
Игровой код, существующие сенсорные кнопки и интерфейсы Lua/HScript остаются
частью Serein; отдельные изменения gameplay описаны в документации проекта.

## Что адаптировано

Исходная точка P-Slice — тег `3.4.2`, commit
`500e3ef25c44737ae85cb1e6e2184c5edb24bcc7`:
[официальный репозиторий](https://github.com/Psych-Slice/P-Slice/tree/3.4.2).
`mobile.backend.JNIUtil` использует его кэш JNI-ссылок; AndroidBridge и вибрация
обращаются через этот кэш к собственному Java package. Нативный `ScreenUtil`
адаптирован из P-Slice, дополнен снимком геометрии на UI-потоке и обновлением
при изменении layout/возврате фокуса. `AndroidScreen` переводит отступы выреза
и видимых системных панелей из координат SurfaceView в игровые координаты,
учитывая масштаб и чёрные полосы. Существующий `MobileScaleMode` предоставляет
эту область меню и gameplay через прежние методы safe-area.

Происхождение файлов и хеши исходных версий перечислены в
`android-platform-provenance.json`; лицензия сохранена в
`licenses/P-Slice-3.4.2-Apache-2.0.txt`. Настройки Firebase, авторские ключи
подписи и идентификатор приложения P-Slice не используются.

## Версии сборки

| Компонент | Зафиксированная версия |
|---|---|
| Haxe / Neko | 4.3.7 / 2.4.1 |
| Java | Temurin JDK 17.0.21+9 с исполняемым `javac` |
| Android API | min 23, compile/target 36 |
| Build Tools / NDK | 36.0.0 / 27.3.13750724 (r27d) |
| Gradle / Android Gradle Plugin | 8.11.1 / 8.10.1 |
| Kotlin | 2.2.20 |
| Flixel | исходный Psych-Plus fork 5.6.1, закреплённый commit |
| flixel-addons | 3.3.2 с проверяемой адаптацией cameras для Flixel 5.6.1 |
| flixel-ui | официальный 2.6.1: совместимый FlxInputText без новых API Flixel |
| Android tools | `src/android` и `dependencies/androidtools` внутри закреплённого Lime |

Точные Git commits — в `tools/dependency-lock.json`, URL и контрольные суммы
инструментов — в `tools/android-build-lock.json`. Установщик не заменяет глобальные
настройки Haxe, Java, Android или hxcpp. Патчи зависимостей имеют хеши до/после;
неожиданно изменённый файл вызывает ошибку вместо незаметной перезаписи.

Закреплённый Psych-Plus Lime **уже содержит** Android tools и запрещает подключать
`extension-androidtools` второй раз. Поэтому наличие только Project.xml без
восстановленного Lime недостаточно. `setup_deps.py` загружает нативные библиотеки
из проверенного Lime-архива, сохраняя Android/Kotlin templates выбранного fork.

Сборка использует одну активную конфигурацию
`source/mobile/include_android.xml`. Связка AGP 8.10.1 / Gradle 8.11.1 / API 36
сохранена из последних исходников Serein; её требования соответствуют
[документации AGP 8.10](https://developer.android.com/build/releases/agp-8-10-0-release-notes).
Для ARM64 проверяется реальное 16 KB выравнивание сегментов ELF. Изменение
targetSdk само по себе такую совместимость не обеспечивает.
Проверяется каждая упакованная `.so`, включая дополнительные библиотеки, а не
только Lime. Для 32-битного ARMv7 фиксируется его фактическое выравнивание;
16 KB требование относится к 64-битным ABI, как описано в
[руководстве NDK](https://android.googlesource.com/platform/ndk/+/master/docs/BuildSystemMaintainers.md).

## Воспроизводимая сборка на Linux x86-64

Нужны Python 3.12+, Git, `flock` из util-linux и доступ к официальным источникам
загрузок и Maven. Сборка удерживает отдельный lock для каждой ABI и отклоняет
второй процесс, который попытался бы изменить то же дерево C++/object files.
Генератор значков Android использует Pillow 13.0.0 из `tools/requirements-android.txt`;
сборка проверяет эту зависимость до запуска долгой нативной компиляции.
Установка выполняется в выбранную папку. Пример из корня проекта:

```bash
python3 -m venv /absolute/path/to/serein-python
source /absolute/path/to/serein-python/bin/activate
python3 -m pip install -r tools/requirements-android.txt
python3 tools/bootstrap_android.py --root /absolute/path/to/serein-toolchain
source tools/env_android.sh /absolute/path/to/serein-toolchain
python3 tools/setup_deps.py
bash tools/build_android.sh debug
```

`build_android.sh` обновляет проект Lime, запускает полную проверку типов,
готовит нативный Lime с 16 KB выравниванием, компилирует **ARM64 и ARMv7**,
собирает APK и проверяет подпись, ZIP, архитектуры, JNI/CFFI symbols и связь
нативных бинарников с текущими исходниками. Результат:
`export/SereinEngine-android-debug.apk`; подробные логи и отчёт — в `validation/`.
Сборку надо запускать после завершения правок исходников и ресурсов: проверка
отклоняет результат, если входные файлы менялись во время компиляции.

Отдельная полная проверка типов без генерации C++:

```bash
haxelib run lime update android -release -DofficialBuild
haxe export/release/android/haxe/release.hxml -D HXCPP_ARM64 --no-output
```

После `lime update` генератор Gradle нужно запускать заново. Полная команда
выше соблюдает этот порядок; параллельное изменение Gradle-файлов во время
сборки не поддерживается.

Debug APK подписывается локальным debug-ключом. Для собственного release
перед запуском `bash tools/build_android.sh release` задаются
`SEREIN_KEYSTORE`, `SEREIN_KEY_ALIAS`, `SEREIN_KEYSTORE_PASSWORD`,
`SEREIN_KEY_PASSWORD`. Пароли читаются Gradle из окружения и не записываются
в исходники. Восстановленный `android-development.keystore` не используется.

## Моды, данные и совместимость JNI

INTERNAL остаётся вариантом по умолчанию: рабочая папка находится в scoped
app storage нового package. EXTRA разрешения для неё и Android document picker
не требуются. EXTERNAL использует `.SereinEngine` в общей памяти; разрешение
на общую память запрашивается при выборе этого режима. После выбора нужен
перезапуск, чтобы не менять файловую систему посреди песни.

При старте EXTERNAL режим копирует **только отсутствующие пользовательские
файлы** из `.PsychEngine106`, `.JSliceEngine`, `JSliceEngine`: папки `mods`,
`saves`, `sm` и `modsList.txt`. Исходные файлы остаются на месте, совпадающие
файлы назначения не заменяются, символические ссылки не обходятся.
Содержимое `assets` старой версии не мигрирует поверх новых игровых ресурсов.
Неудачная миграция отдельной старой папки записывается в Android log и не
блокирует запуск нового приложения.

Новый package устанавливается рядом со старым. Приватные настройки и рекорды
старого APK Android не предоставляет другому приложению: их перенос требует
экспорта из старой версии, если в ней предусмотрена такая функция. Скопированная
папка `saves` сама по себе не означает перенос всех OpenFL SharedObject records.

Для старых встроенных конвертеров оставлен узкий JNI adapter
`com.blufffustian.psychmoon106.ChartFileActivity`; он делегирует вызовы новой
`org.serein.engine.ChartFileActivity`. Реальная activity и её manifest entry
принадлежат Serein. Идентификатор старого приложения для установки не используется.

## Что проверяют локальные тесты

`test_mod_archive.py` исполняет настоящий Java-код импорта ZIP. Новый
`test_android_storage.py` исполняет настоящий код миграции на JVM: проверяет
конфликтующие файлы, сохранение оригиналов, повторный запуск и границы symlink.
Java platform files компилируются против настоящего Android API 36.

Проверка Haxe/Java/C++, содержимого APK и ELF не заменяет игру на устройстве.
Физическое Android-устройство, производительность GPU, звук/задержка,
поворот конкретного телефона и прохождение песен отмечаются отдельными
результатами испытаний. Поле `physical_device_tested` в автоматическом отчёте
остаётся `false`, пока такого испытания не было.
