Откройте Codename Mods в главном меню.
Распакуйте мод в codename_mods/НазваниеМода, затем нажмите F5.
Внутри НазваниеМода должны находиться songs, data, images и другие папки мода.
Пример: codename_mods/НазваниеМода/songs/Песня/charts/normal.json
Музыка: codename_mods/НазваниеМода/songs/Песня/song/Inst.ogg
Enter — выбрать мод/песню, стрелки влево/вправо — сложность, Esc — назад.
O открывает эту папку. Compatibility-Test — встроенная короткая проверка.

Совместимость частичная. 4-key чарты, дополнительные CPU-линии, XML и основные HScript callbacks поддерживаются.
Для проверки третьей линии выберите multi-line в Compatibility-Test.
Сложные механики и специальные API Codename требуют переноса.
Подробности и ограничения — в README_RU.md рядом с PsychEngine.exe.

Codename использует свой hscript-improved: .hx/.hscript/.hxc/.hxs/.hsc/.pack.
Globals: data/global.* и data/globals; states: data/states/Имя.*.
Gameplay, сцена и каждый персонаж имеют собственные ScriptPack/public-переменные.
static-переменные общие для мода до его смены.
Аддоны: codename_addons или addons внутри мода; [LOW]/[HIGH] задают приоритет.
Шейдеры и native CFFI/NDLL загружаются через API Codename; ABI плагина должен совпадать.

Исправлены нативные .pack с кодом, JSON и значком; #if-условия импортируемых классов;
приоритет и отключение одноимённых аддонов; поиск песен/сложностей из аддонов;
передача событий персонажам и остановка последующих обработчиков preventDefault().
Ошибочный global-скрипт больше не оставляет мод частично включённым.
