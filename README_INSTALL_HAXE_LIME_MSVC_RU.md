# Serein Engine: установщик Windows Toolchain

Это **скрипты установки**, не готовые Haxe/Lime/MSVC и не скомпилированный `SereinEngine.exe`. Для выполнения нужен **настоящий ПК с Windows 10/11 x64**, интернет, свободное место (Visual Studio C++ Build Tools может занимать несколько ГБ) и разрешение администратора на установку MSVC.

## Быстрая установка

1. Поместите **все файлы из этой папки** в корень исходников Serein Engine (рядом с `Project.xml`). Если устанавливаете инструменты отдельно, можно запускать из этой папки, однако скрипт сборки требует `Project.xml`.
2. Запустите `INSTALL_HAXE_LIME_MSVC.cmd`. Он загружает официальный **Haxe 4.3.7 Windows x64** (проверяет SHA256), устанавливает **Lime 8.1.2** и **hxcpp 4.3.0** через haxelib и официальные **Visual Studio 2022 Build Tools с C++ workload и Windows SDK**. Запрос Windows UAC необходимо подтвердить. При необходимости перезагрузите Windows.
3. Запустите `CHECK_TOOLCHAIN.cmd` и убедитесь, что `haxe -version` показывает `4.3.7`, `haxelib list` содержит Lime и hxcpp, и `cl.exe /Bv` находит компилятор Microsoft C++.
4. При наличии `tools/dependency-lock.json` установите **остальные закреплённые в проекте библиотеки** через `INSTALL_PROJECT_LIBRARIES.cmd` (нужен Git for Windows и интернет).
5. Запустите `BUILD_SEREIN_WINDOWS.cmd`. Это **попытка нативной компиляции**; при ошибках Haxe в исходниках лог и ошибки нужно исправлять отдельно.

Папка `installed/` создаётся рядом с этими скриптами. Установка Haxe/Lime — локально для проекта; не требует изменять системный PATH. Visual Studio Build Tools устанавливается для всей системы.

## Ограничения

- Windows-сборка через Lime/HXCPP **официально требует Windows-хост** и совместимый Visual Studio C++.
- Скрипты установки для Windows используют сеть для загрузки Haxe и Visual Studio Build Tools.
- Архив не содержит установленных бинарников, не распространяйте его как уже собранный движок.

### Источники

- Haxe 4.3.7: https://github.com/HaxeFoundation/haxe/releases/tag/4.3.7
- SHA256: https://github.com/ScoopInstaller/Main/blob/master/bucket/haxe.json
- Lime setup: https://lime.openfl.org/docs/home/
- Windows/MSVC: https://lime.openfl.org/docs/advanced-setup/windows/
- Visual Studio Build Tools workload: https://learn.microsoft.com/en-us/visualstudio/install/workload-component-id-vs-build-tools
