> **Актуальная сборка: Serein 1.0.6, build 20004, 7 ноября 2026 года.** Начните с [текущего руководства](START_HERE_2026-11-07_RU.md). Текст ниже сохранён как документация предыдущего состояния: старые имена/хеши APK, EXE, номера build и отчёты не описывают текущие готовые файлы.

# Serein Engine — Haxe 4.3.7: проверка компиляции и совместимости модов

Дата проверки: 29 октября 2026 года. Основа: пользовательский архив J-slice 2.0.1 с патчем Serein Script Runtime.

## Реальные результаты, а не обещания

- Пользовательский архив исходников успешно распакован.
- Исправлены пять некорректных XML-ресурсов: `assets/data/alphabet.xml` (неэкранированный `<`), четыре `assets/languages/it/assets/images/menus/mainmenu/*.xml` (XML declaration после комментария). Все пять после правки проходят XML-парсер.
- После правок все 116 JSON и 216 XML в `assets` прошли синтаксический парсер. AndroidManifest.xml — Lime template со специальными маркерами и не является готовым XML до обработки Lime; он исключён из этого теста.
- Java `tools/test_mod_archive.py`: 3/3 сценария распаковки модов прошли после реальной компиляции Java-класса.
- На подключённом Google Диске обнаружен пользовательский Codename-мод `irida-modpack-Demo` (в папке Shucks Hotfix). Прочитаны три оригинальных скрипта `data/global.hx`, `songs/ui.hx`, `songs/z_ratingHandler.hx`. Сверены их импорты и имена обработчиков с `CodenameBindings.hx`; все перечисленные импорты встречаются в привязках движка. Это структурная проверка, **НЕ** выполнение скриптов Haxe и не доказательство работоспособности мода.
- Haxe 4.3.7, Haxelib, Lime, каталоги `vendor/SScript-7.7.0` и `vendor/hscript-improved`, Android SDK/NDK/keystore и MinGW-w64 в этом контейнере отсутствуют. Нативная сборка **не выполнена**.
- В исходном `Project.xml` также имеются ссылки на отсутствующие `example_mods`, `list.txt`, `alsoft.txt`, `art/readme.txt`, `assets/modchart/{arrowShape,eyeShape}.csv`. Эти файлы нельзя заменять пустыми заглушками и объявлять проект проверенным: их надо восстановить из корректной базы и протестировать.
- Реального запуска ни одного внешнего мода в EXE/APK в данной среде не было. Отдельный Psych-мод для этого этапа не был предоставлен в доступном файловом наборе.

## Что находится в пакете

- `tools/serein_haxe437_validation.py`: воспроизводимая проверка наличия инструментов, ресурсов, скриптов, импортера модов и (при наличии компилятора) сборки и Haxe-тестов.
- Пять исправленных XML; исходные файлы сохранены в предыдущем ZIP, изменена только рабочая копия.
- `reports/windows_preflight.json`, `reports/android_preflight.json`: журналы с точными причинами блокировки.
- `reports/real_codename_script_static_audit.json`: проверка трёх пользовательских Codename-файлов без их копирования в дистрибутив.

## Запуск на ПК с Haxe 4.3.7

Из каталога `Source` после восстановления зависимостей и ресурсов:

```powershell
haxe -version
haxelib list
py -3 tools/serein_haxe437_validation.py --target windows --run-haxe-tests --build --psych-mod "D:\mods\PsychMod" --codename-mod "D:\mods\CodenameMod" --json windows-validation.json
```

Для Android после настройки JDK, SDK, NDK, Gradle и подписывающего ключа:

```powershell
py -3 tools/serein_haxe437_validation.py --target android --run-haxe-tests --build --psych-mod "D:\mods\PsychMod" --codename-mod "D:\mods\CodenameMod" --json android-validation.json
```

Для новых изолированных библиотек дополнительно укажите `--modern` после установки `vendor/SScript-24.0.0` и `vendor/hscript-2.7.0` через `tools/serein_restore_dependencies.py`.

Когда все блокеры устранены, скрипт пытается вызвать `haxelib run lime build windows -release` или `... build android -release`. Его результат является результатом реального компилятора, а не статического анализа. Но даже удачная компиляция не заменяет проверки песни, меню, анимаций и модов на целевой ОС и устройстве.

**Статус этого пакета: исходники и аудит; не рабочие EXE/APK.**
