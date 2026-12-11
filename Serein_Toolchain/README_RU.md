# Serein Engine: Haxe 4.3.7 и Lime 8.1.2 — Windows + Android

Это **установочный комплект**, а не уже установленный Haxe: в нём нет скачанных EXE/SDK/NDK или готовой игры. Скрипты выполняют настоящую установку **при запуске на Windows c интернетом**. Сборка Windows EXE и Android APK происходит на ПК или CI, а не на Android-телефоне.

## Начало работы (Windows)

1. Распакуйте архив исходников с этим комплектом. Найдите `Serein-Engine/Project.xml` и подпапку `Serein-Engine/Serein_Toolchain/`.
2. Установите **Git for Windows** и **Visual Studio 2022 Build Tools** (компонент **Desktop development with C++**). Для Android сначала запустите `Serein_Toolchain/INSTALL_ANDROID_PREREQUISITES.cmd` (JDK 17 + Android Studio через Winget), затем откройте Android Studio и завершите первоначальную настройку Android SDK; выберите **Android SDK Command-line Tools (latest)** в SDK Manager.
3. Запустите `Serein_Toolchain/INSTALL_WINDOWS_AND_ANDROID.cmd`: загрузка проверенного SHA-256 официального Haxe 4.3.7, установка Lime 8.1.2 и git-зависимостей из `tools/dependency-lock.json`, затем Android SDK Platform 36, Build Tools 36.0.0 и NDK 27.3.13750724. Если нужен пока только Windows — `Serein_Toolchain/INSTALL.cmd`.
4. Проверьте установку: `powershell -NoProfile -ExecutionPolicy Bypass -File Serein_Toolchain/VERIFY.ps1`.
5. Для Windows запускайте `Serein_Toolchain/BUILD_WINDOWS_EXE.cmd`, для Android — `Serein_Toolchain/BUILD_ANDROID_APK.cmd`.

## Зависимости

Haxe **4.3.7**, Lime **8.1.2**, OpenFL **9.5.2**, Flixel **5.6.1**, форк hxcpp по `tools/dependency-lock.json`. `INSTALL.ps1` сначала ставит Lime 8.1.2 из Haxelib, затем в режиме `-AllEngineLibraries` заменяет его зафиксированным git-форком и ставит остальные библиотеки из lock. Важная тонкость: Lime предупреждает, что официальный **hxcpp 4.3.2** может собрать Android APK с ошибкой `__atomic_compare_exchange_4`; поэтому для Serein применяется форк hxcpp, который **нужно дополнительно проверить при настоящем запуске на Android**.

Для Android: JDK **17**, SDK Platform **36**, Build Tools **36.0.0**, NDK **27.3.13750724**. Создаётся только локальный отладочный keystore, если его нет; он не подходит для официального релиза.

Все ошибки установки: `Serein_Toolchain/logs/last-install-error.txt`. Ошибки сборки: `logs/windows-build.log` и `logs/android-build.log`. Скрипты проверяют наличие реальных `SereinEngine.exe` и `.apk`; не создают фиктивные файлы.

## Linux + Android

На Linux x86_64 можно запустить `bash Serein_Toolchain/INSTALL_LINUX_AND_ANDROID.sh`. Для Android требуется установленный JDK 17, `ANDROID_SDK_ROOT`, SDK Command-line Tools; затем `bash Serein_Toolchain/INSTALL_LINUX_AND_ANDROID.sh --android`. Этот скрипт устанавливает базовые Haxe и Lime, но не все project-specific git-библиотеки. Windows EXE необходимо собирать на Windows-совместимом toolchain.

## Статус

Скрипты скачивают зависимости с GitHub и Haxelib. Для сборки используйте версию Serein и закреплённые зависимости из корня исходников.

Документация: https://haxe.org/download/version/4.3.7/ · https://lime.openfl.org/docs/home/ · https://lime.openfl.org/docs/advanced-setup/android/
