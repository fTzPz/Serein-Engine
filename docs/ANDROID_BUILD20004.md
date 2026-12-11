# Android: проверенная сборка 20004

## Результат и исходная база

Сборка выполнена 6 ноября 2026 года в отдельной физической копии проекта
`work/Serein-Engine-android-next`. Общий кандидат исходников и первоначальная
сборка 20003 при этом не изменялись. Здесь сохранены копии фактических отчётов
и логов; абсолютные пути внутри них относятся к использованной сборочной машине.

| Параметр | Проверенное значение |
|---|---|
| Название | `Friday night funkin: Serein engine` |
| Android package | `org.serein.engine` |
| Версия / versionCode | `1.0.6` / `20004` |
| Вариант | Debug, подписанный |
| ABI | `arm64-v8a`, `armeabi-v7a` |
| min / target SDK | 23 / 36 |
| APK | `export/Serein-engine-next-android-debug.apk` |
| Размер APK | 790 799 258 байт |
| SHA-256 APK | `f9063f5dc6b3643144b84d4e56064ea55eff575bd3c944ead6eddca4c47c2307` |

Основа — восстановленная **1.0.6**. Архив версии 1.0.8 не получен, поэтому
результат не обозначается как 1.0.8. Сборка использует выбранные компоненты
P-Slice 3.4.2 вместе с игровым кодом Serein; происхождение Android-адаптации
описано в [android-port.md](android-port.md).

Обе ABI, проверенный APK и общий Windows-кандидат соответствуют одному набору
из **3788 входных файлов**. Его SHA-256:

```text
af9a3214823e8b9c0c80c794bc1230cdbeb2a7a48f1358dfe3ab65e7b83cecc8
```

Это контрольная сумма входов, вычисляемая `tools/record_build_inputs.py`,
а не всего ZIP с документацией и отчётами. Добавление этих отчётов не меняет её.

## Сборка из чистой копии на Linux x86-64

Нужны Python 3.12+, Git и `flock` из util-linux. Инструменты и зависимости
закреплены в `tools/android-build-lock.json` и `tools/dependency-lock.json`.
Использованы Haxe 4.3.7, Neko 2.4.1, JDK 17, NDK 27.3.13750724,
Gradle 8.11.1, AGP 8.10.1 и Pillow 13.0.0.

Из корня **отдельной Android-копии** проекта:

```bash
python3 -m venv /absolute/path/to/serein-python
source /absolute/path/to/serein-python/bin/activate
python3 -m pip install -r tools/requirements-android.txt
python3 tools/bootstrap_android.py --root /absolute/path/to/serein-toolchain
source tools/env_android.sh /absolute/path/to/serein-toolchain
bash tools/build_android.sh debug
```

Этот полный сценарий сам восстанавливает зависимости, готовит нативный Lime,
генерирует C++, компилирует и связывает обе ABI, собирает и проверяет APK.
Его стандартное имя результата — `export/SereinEngine-android-debug.apk`;
название приложения и номер 20004 берутся из текущего `Project.xml`.
Полный сценарий нельзя запускать в рабочей копии с общими изменяемыми
регистрациями зависимостей другой параллельной сборки. В частности, локальные
Lime/hxcpp для Windows должны оставаться в отдельной рабочей копии.

Для фактической сборки 20004 зависимости Android и нативный Lime уже были
подготовлены и проверены. В отдельную копию физически перенесены по 2800
проверенных object files каждой ABI; старые связанные `.so` исключены.
Выполнены следующие команды:

```bash
set -euo pipefail
source tools/env_android.sh /absolute/path/to/serein-toolchain
mkdir -p validation/android-next-native
haxelib run lime update android -release -DofficialBuild \
  > validation/android-next-lime-update.log 2>&1
haxe export/release/android/haxe/release.hxml -D HXCPP_ARM64 --no-output \
  > validation/android-next-typecheck.log 2>&1
export HXCPP_COMPILE_THREADS=2
export JSLICE_LOG_DIR="$PWD/validation/android-next-native"
bash tools/run_native_target.sh android-arm64 \
  > "$JSLICE_LOG_DIR/driver-arm64.log" 2>&1
bash tools/run_native_target.sh android-armv7 \
  > "$JSLICE_LOG_DIR/driver-armv7.log" 2>&1
python3 tools/stage_android_libraries.py \
  > validation/android-next-libraries-stage.log 2>&1
python3 tools/assemble_android.py --variant debug \
  --output export/Serein-engine-next-android-debug.apk \
  > validation/android-next-assembly.log 2>&1
python3 tools/verify_android.py export/Serein-engine-next-android-debug.apk \
  > validation/android-next-verification-run.log 2>&1
```

Это вариант для **уже подготовленных Android-зависимостей**. Для новой машины
используйте полный сценарий выше. Две ABI запускались последовательно; по
15 изменившихся C++ файлов каждой архитектуры перекомпилированы, обе библиотеки
связаны заново. Существование кеша само по себе не засчитывалось как успешная
компиляция. `run_native_target.sh` фиксирует успешный результат только после
реального завершения генерации, native-команды и проверки неизменности входов.

После сборки можно повторить полную проверку пакета командой
`python3 tools/verify_android.py export/Serein-engine-next-android-debug.apk`.
Ей нужны актуальные записи успешной сборки обеих ABI и манифест staging,
которые создают приведённые команды. Доставленные исторические отчёты не
заменяют эти записи при собственной новой сборке.

## Иконка и подпись

Генератор `tools/stage_android_icon.py` вызывается при упаковке APK.
Проверка `tools/check_android_icons.py` подтвердила совпадение видимых RGBA
пикселей с текущим `art/icons/iconOG.png` во всех шести плотностях:
120, 160, 240, 320, 480 и 640 dpi. Допускается только нормализация RGB
полностью прозрачных пикселей, которую делает AAPT.

Повторная проверка иконок после успешного `verify_android.py`:

```bash
python3 - <<'PY'
import json
import sys
from pathlib import Path
sys.path.insert(0, 'tools')
from check_android_icons import check
report = json.loads(Path('validation/android-verification.json').read_text())
checks = check(Path('export/Serein-engine-next-android-debug.apk'), report['apk']['badging'])
print('Проверено плотностей:', len(checks))
PY
```

Сертификат фактического APK 20003 отдельно прочитан и проверен `apksigner`.
Он совпал с сертификатом APK 20004:

```text
38f8b07eeb8729fa80f14fc68e546b290995d587c1daed39d5077552ac38dc38
```

Повторная штатная проверка публичных сведений о подписи:

```bash
"$JAVA_HOME/bin/java" \
  -jar "$ANDROID_SDK_ROOT/build-tools/36.0.0/lib/apksigner.jar" \
  verify --verbose --print-certs export/Serein-engine-next-android-debug.apk
```

Одинаковый package, прежняя подпись и увеличенный versionCode обеспечивают
совместимость идентификации обновления 20003 → 20004. Установка обновления
на телефоне не проверялась. В сборочной среде использован прежний локальный
debug key через штатный `ANDROID_USER_HOME`; закрытый ключ и пароли в исходники
и отчёты не включены. На другой машине вновь созданный debug key будет другим,
поэтому собственная пересборка не получает автоматически подпись этого APK.
Повторная сборка также не обязана иметь тот же побайтовый SHA-256 APK.

## Подтверждения и ограничения

Актуальные подтверждения сборки 20004:

| Файл в `validation/` | Что подтверждает |
|---|---|
| `android-next-summary.json` | Итог, идентичность исходников, подпись предыдущего/нового APK, границы проверки |
| `android-verification.json` | Идентичность APK, свежие результаты обеих native-сборок, ELF/symbols, подпись, ZIP CRC, выравнивание, DEX и ресурсы |
| `android-next-icons.json` | Шесть проверенных вариантов новой иконки |
| `jslice-build-inputs-android-arm64.json`, `jslice-build-inputs-android-armv7.json` | Пофайловые входы и общий хеш обеих ABI |
| `android-next-native/` | Фактические логи генерации C++, компиляции и линковки |
| `android-next-assembly.log`, `android-next-verification-run.log` | Упаковка APK и завершение автоматической проверки |
| `android-next-copy.json`, `android-next-signing-baseline.json`, `android-next-cleanup.json` | Изоляция сборки, исходная подпись и разрешённая очистка воспроизводимых промежуточных файлов |
| `android-next-report-transfer.json` | Контрольные суммы скопированных отчётов и сохранённые предыдущие версии |

Отдельный `android-packaged-assets.json` этой сборкой не создавался: результат
проверки **2898 записей ресурсов** находится в `packaged_assets` внутри
`android-verification.json`. Раздел `native_builds` того же отчёта содержит
актуальные результаты native-сборок 20004. Предыдущие версии трёх заменённых
отчётов сохранены в `validation/baseline-build20003/`; остальные исторические
логи проекта не являются подтверждением текущей сборки.

Прошли полная проверка типов Haxe, реальная C++ компиляция и линковка двух ABI,
Gradle-упаковка, проверка состава и подписи APK, соответствия ресурсов и native
библиотек исходникам, требуемых runtime-классов, символов и выравнивания.
В исходниках сохранён Android-путь сенсорного управления; новые desktop gates
проверены отдельно в `validation/desktop-mobile-gates-review.json`.

**Физическое Android-устройство не использовалось.** Запуск игры, GPU/шейдеры/3D,
звук и задержки, производительность, сенсорное управление конкретного устройства,
прохождение всех песен и установка обновления на телефоне не подтверждены этой
сборкой. Поля `physical_device_tested` и `on_device_upgrade_tested` остаются `false`.
