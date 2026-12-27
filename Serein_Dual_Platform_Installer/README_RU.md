# Serein Engine — два установщика инструментов и сборщики EXE/APK

## Что находится в этом архиве

Этот ZIP содержит **настоящие выполняемые PowerShell/Windows CMD-скрипты установки toolchain**, а не предварительно собранные приложения и не готовые установщики игры. Пользовательские игры `SereinEngine.exe` и `SereinEngine.apk` будут созданы **только если настоящий Haxe/Lime компилятор успешно завершит сборку**. Скрипты сами по себе не создают игровые бинарники.

Архив необходимо распаковать **внутри корневой папки исходников** `Serein-Engine/`, так чтобы путь имел вид `Serein-Engine/Serein_Dual_Platform_Installer/`, а `Serein-Engine/Project.xml` и `Serein-Engine/tools/dependency-lock.json` уже существовали.

## Перед началом

Используйте распакованный архив ветки Serein 2.0.4 в коротком пути без пробелов. Установите Python 3.9 или новее с командой python в PATH. Если нужны обе платформы, достаточно один раз запустить INSTALL_BOTH.cmd. Установщик загружает зависимости через интернет. Версии 19 библиотек закреплены в tools/dependency-lock.json. Сверяются Git-ревизии, метаданные пакетов и SHA-256 архива нативных библиотек Lime.

Сборщики BUILD_WINDOWS_EXE.cmd и BUILD_ANDROID_APK.cmd отдельно запускают компиляцию служебных инструментов hxcpp и Lime перед самой игрой. CHECK_SETUP.cmd показывает доступность инструментов. Для дополнительной проверки исходников без сборки из корня проекта выполните python tools/check_serein_source.py.

## Windows EXE

1. На Windows 10/11 x64 запустите `INSTALL_WINDOWS.cmd` (интернет обязателен, Microsoft Build Tools запрашивает разрешение администратора).
2. Скрипт скачает Haxe 4.3.7, проверит SHA256, установит по точным commit-id 19 Haxelib-зависимостей и Microsoft Visual Studio 2022 C++ Build Tools с Windows SDK. Понадобится Git. Дайте системе перезагрузиться, если попросит.
3. Запустите `CHECK_SETUP.cmd`, затем `BUILD_WINDOWS_EXE.cmd`.
4. При успешной компиляции появится **реальный** `export/release/windows/bin/SereinEngine.exe` (точный путь зависит от Lime). Не извлекайте exe из скомпилированной папки: для игры нужны assets и DLL.

## Android APK

1. **Используйте тот же Windows-компьютер**: на Android-телефон Haxe/Lime и компилятор не устанавливаются.
2. Запустите `INSTALL_ANDROID.cmd` либо `INSTALL_BOTH.cmd` (если нужны обе версии). Помимо Haxe/Lime и закреплённых библиотек, Android-установщик подготовит **Temurin JDK 17**, Android SDK command-line tools, Android platform 36, build-tools 36.0.0, platform-tools/ADB, **Gradle 8.11.1** и NDK 27.3.13750724. Пакет командной строки Android скачивается с `dl.google.com` с проверкой SHA256.
3. На запрос `sdkmanager --licenses` вручную примите лицензии, если согласны.
4. Запустите `BUILD_ANDROID_APK.cmd`. Сборка выполняется в режиме **debug**, с локальным отладочным ключом; результат ищется в `export/**.apk`.
5. Для установки полученного APK на телефон включите «Для разработчиков → Отладка по USB», подключите его к компьютеру и запустите `INSTALL_APK_TO_PHONE.cmd`. Вместо USB можно вручную передать готовый APK на телефон и открыть его через системный установщик Android.

## Версии и особенности

- Haxe **4.3.7** (официальный Windows x64 release).
- Lime **8.1.2** из точного Git-коммита проекта, а не установленная автоматически последняя версия.
- OpenFL **9.5.2**, Flixel **5.6.1**, hxcpp **4.3.0** и остальные версии по `tools/dependency-lock.json` в исходниках Serein Engine 2.0.4.
- Windows native: Visual Studio 2022 MSVC x64.
- Android: Java 17, Android API 36, NDK 27.3.13750724, debug APK.

## Ограничения и безопасность

- Скрипты требуют работающий Windows-ПК с интернетом и местом на диске; устанавливают/скачивают большие сторонние инструменты. Здесь они проверены на структуру, **но не исполнены в Windows**.
- Исходный проект может содержать ошибки Haxe и несовместимости Android (Gradle, Android manifest, HScript/Codename); установка зависимостей не гарантирует успешную компиляцию/игру.
- Отладочный keystore содержит общеизвестный пароль и **не подходит** для публичного релиза APK.
- Google Android SDK лицензии принимает пользователь; скрипт не принимает их автоматически.
- Логи установки и сборки: `Serein_Dual_Platform_Installer/logs/`.
- Не рекомендуется запускать чужие `.cmd/.ps1` от администратора без предварительного просмотра; команды открыты в текстовых файлах.

## Официальные источники

- Haxe 4.3.7: https://github.com/HaxeFoundation/haxe/releases/tag/4.3.7
- Lime 8.1.2: https://lib.haxe.org/p/lime/8.1.2
- Microsoft C++ Build Tools: https://visualstudio.microsoft.com/visual-cpp-build-tools/
- Android SDK command-line tools: https://developer.android.com/studio
- Android sdkmanager: https://developer.android.com/tools/sdkmanager
