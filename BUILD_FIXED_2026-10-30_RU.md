# Serein Engine — исправления установщика и статическая проверка (30.10.2026)

Статус: **исходники проверены статически, реальный EXE/APK НЕ собран**.

## Исправления

1. `Serein_Dual_Platform_Installer/INSTALL_CORE.ps1`: исправлена логика установки Haxe 4.3.7. Раньше чистая Windows-система могла пропустить загрузку, если отсутствовали и `haxe.exe`, и `haxelib.exe`. Теперь загрузка выполняется, если отсутствует **любой** из этих файлов.
2. Там же Windows-компиляция выполняется в одной сессии `cmd.exe` после `VsDevCmd.bat`, чтобы переменные MSVC применялись к настоящему вызову Lime (не только к диагностической команде).
3. `tools/serein_haxe437_validation.py`: проверка Lime теперь сверяется с фактическим выводом `haxelib list`, а не просто проверяет наличие `haxelib`.

## Статическая проверка

- `Project.xml` разбирается штатным XML-парсером.
- 308 JSON и 333 XML-файла ассетов корректно читаются.
- Исходники SScript и hscript-improved находятся в `vendor/`.
- `tools/test_mod_archive.py` выполняется без ошибок.
- Haxe, Lime, MSVC и Android SDK отсутствуют в текущем Linux-исполнителе. Проверка не утверждает, что код скомпилирован.

## Запуск на Windows

1. Распакуйте архив целиком на Windows 10/11 x64 (не запускайте из ZIP).
2. Запустите `Serein_Dual_Platform_Installer/INSTALL_WINDOWS.cmd` для Windows или `INSTALL_BOTH.cmd` для Windows+Android. Нужен доступ в интернет и разрешение на установку Visual Studio C++ Build Tools.
3. Запустите `CHECK_SETUP.cmd`, затем `BUILD_WINDOWS_EXE.cmd` и при необходимости `BUILD_ANDROID_APK.cmd`.
4. Если сборка выдаёт ошибки, приложите `Serein_Dual_Platform_Installer/logs/windows-compiler.log` или `android-compiler.log` — эти ошибки необходимо исправить до появления рабочей игры.

Логи/артефакты не подделываются. Исходники в этом архиве — ветка 1.0.6, а не окончательная 2.0.2. Работающий `SereinEngine.exe` и APK требуют успешной нативной компиляции и проверки запуска.
