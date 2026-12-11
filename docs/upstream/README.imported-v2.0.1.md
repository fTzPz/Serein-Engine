> Текущее дерево: **Serein 1.5 Preview 2, build 20008**, на основе предоставленного build20007.
> См. [актуальные исправления и границы проверки](README_REVIEW_RU.md).
> Прежние сведения о сборках ниже являются историей входного архива.

> Текущая поставка: Serein 1.0.6, build 20007.
> Описание текущих изменений и границ проверки: [README_BUILD20007_RU.txt](README_BUILD20007_RU.txt).
> Разработка в Visual Studio Code: [README_VSCODE_RU.txt](README_VSCODE_RU.txt); откройте [Serein-Engine.code-workspace](Serein-Engine.code-workspace).
> Текущие сведения о файлах и проверках: [SOURCE_EXPORT_STATUS.json](SOURCE_EXPORT_STATUS.json) и [DELIVERY_MANIFEST.json](DELIVERY_MANIFEST.json).
> Текст ниже сохранён как историческая документация. Его прежние номера сборок, имена файлов, хеши и результаты проверок не описывают текущую поставку.

# Friday night funkin: Serein engine

![Serein engine icon](art/icons/icon512.png)

**Serein 1.0.6 · build 20004 · Windows x64 / Android ARM64 + ARMv7**

Исправленная восстановленная ветка Serein с собственным Android target,
выбранными компонентами P-Slice 3.4.2, обновлёнными меню/настройками,
shader/modchart logic и Away3D / Stage3D-сценой.

| Начать здесь | Ссылка |
| --- | --- |
| Готовые приложения, изменения и границы проверки | [Руководство сборки 20004](START_HERE_2026-11-07_RU.md) |
| Пересборка Windows x64 | [Windows build](docs/windows-build.md) |
| Пересборка Android | [Android build 20004](docs/ANDROID_BUILD20004.md) |
| 3D API и ограничения | [Serein 3D](docs/SEREIN_3D.md) |
| Происхождение исходной базы и компонентов | [Source recovery](docs/SOURCE_RECOVERY.md) |
| Подготовленные примечания к релизу | [Release notes](docs/RELEASE_NOTES_BUILD20004_RU.md) |

Windows: распакуйте весь runtime ZIP и откройте `SereinEngine.exe`.
Android: установите `Serein engine.apk`. В Windows сохранены клавиатура и
геймпад; экранные мобильные элементы и Android-разделы настроек отключены.

Windows и обе Android ABI прошли настоящую native компиляцию и линковку.
Игровой запуск на устройствах, каждый GPU-шейдер и каждый сторонний мод
пока не проверены. Актуальные machine-readable отчёты находятся в
`validation/`; история прежних сборок сохранена отдельно и явно обозначена.

**Оригинальный архив 1.0.8-beta1 пока недоступен.** Поэтому эта сборка
честно остаётся 1.0.6. Подготовка файлов не означает, что репозиторий или
GitHub Release уже обновлены: публикация требует подключённого доступа.

Исходные авторства и лицензии компонентов сохранены в `LICENSE`,
`licenses/`, `vendor/` и документах происхождения.

---

## Сохранённая документация исходной ветки

Текст ниже описывает прежнюю базу проекта. Для текущих имён приложений,
версии build, команды сборки и результатов используйте ссылки выше.

> **Serein recovery / Android / 3D — 2026-11-06:** start with [the current Russian delivery guide](START_HERE_2026-11-06_RU.md), [source provenance](docs/SOURCE_RECOVERY.md), [Android build instructions](docs/android-port.md), and [3D API](docs/SEREIN_3D.md). Older build reports below belong to the recovered archive. The supplied MediaFire 1.0.8-beta1 was not available and is not represented as merged.

![PsychionalEngineLogo](docs/img/PsychEngineLogoTweak.png)

This is the user fork **Psych Engine 1.0.6**, based on official Psych 1.0.4.
It adds legacy mod APIs, vendored SScript 7.7.0, hxCodec video adapters and
partial Codename mod support. See [README_RU.md](README_RU.md) for installation,
supported APIs, build instructions and compatibility limits. The original
upstream description and credits are preserved below.

Engine originally used on [Mind Games Mod](https://gamebanana.com/mods/301107), intended to be a fix for the vanilla version's many issues while keeping the casual play aspect of it. Also aiming to be an easier alternative to newbie coders.

## Installation:

Refer to [the Build Instructions](/docs/BUILDING.md)

## Customization:

If you wish to disable things like *Lua Scripts* or *Video Cutscenes*, you can refer to the `Project.xml` file.

Inside `Project.xml`, you will find several variables to customize Psych Engine to your liking.

To start you off, disabling *Video Cutscenes* should be simple, simply delete the line `"VIDEOS_ALLOWED"` or comment it out by wrapping the line in XML-like comments, like this: `<!-- YOUR_LINE_HERE -->`

Same goes for *Lua Scripts*, comment out or delete the line with `LUA_ALLOWED`, this and other customization options are all available within the `Project.xml` file.

## Softcoding (.lua/.hx)
For this you can head over to [the wiki](https://shadowmario.github.io/psychengine.lua)

There you can learn how to use the 212 PlayState funcions in your mod!

## Credits:
* Shadow Mario - Main Programmer and Head of Psych Engine.
* Riveren - Main Artist/Animator of Psych Engine.

### Special Thanks
* bbpanzu - Ex-Team Member (Programmer).
* crowplexus - HScript Iris, Input System v3, and Other PRs.
* Kamizeta - Creator of Pessy, Psych Engine's mascot.
* MaxNeton - Loading Screen Easter Egg Artist/Animator.
* Keoiki - Note Splash Animations and Latin Alphabet.
* SqirraRNG - Crash Handler and Base code for Chart Editor's Waveform.
* EliteMasterEric - Runtime Shaders support and Other PRs.
* MAJigsaw77 - .MP4 Video Loader Library (hxvlc).
* iFlicky - Composer of Psync, Tea Time and some sound effects.
* KadeDev - Fixed some issues on Chart Editor and Other PRs.
* superpowers04 - LUA JIT Fork.
* CheemsAndFriends - Creator of FlxAnimate.
* Ezhalt - Pessy's Easter Egg Jingle.
* MaliciousBunny - Video for the Final Update.

***

# Features

## Attractive animated dialogue boxes:

![Animated Dialogue Boxes](docs/img/dialogue.gif)

## New Main Menu
* A brand new menu that makes your experience even better!
![Main Menu](docs/img/MainMenu.png)

## Mod Support
* Probably one of the main points of this engine, you can code in .lua files outside of the source code, making your own weeks without even messing with the source!
* Comes with a Mod Organizing/Disabling Menu.
![Mod Support](docs/img/ModsMenu.png)


## Atleast one change to every week:
### Week 1:
  * New Dad Left sing sprite
  * Unused stage lights are now used
  * Dad Battle has a spotlight effect for the breakdown
### Week 2:
  * Both BF and Skid & Pump does "Hey!" animations
  * Thunders does a quick light flash and zooms the camera in slightly
  * Added a quick transition/cutscene to Monster
### Week 3:
  * BF does "Hey!" during Philly Nice
  * Blammed has a cool new colors flash during that sick part of the song
### Week 4:
  * Better hair physics for Mom/Boyfriend (Maybe even slightly better than Week 7's :eyes:)
  * Henchmen die during all songs. Yeah :(
### Week 5:
  * Bottom Boppers and GF does "Hey!" animations during Cocoa and Eggnog
  * On Winter Horrorland, GF bops her head slower in some parts of the song.
### Week 6:
  * On Thorns, the HUD is hidden during the cutscene
  * Also there's the Background girls being spooky during the "Hey!" parts of the Instrumental

## Cool new Chart Editor changes and countless bug fixes
![Chart Editor](docs/img/chart.png)
* You can now chart "Event" notes, which are bookmarks that trigger specific actions that usually were hardcoded on the vanilla version of the game.
* Your song's BPM can now have decimal values
* You can manually adjust a Note's strum time if you're really going for milisecond precision
* You can change a note's type on the Editor, it comes with five example types:
  * Alt Animation: Forces an alt animation to play, useful for songs like Ugh/Stress
  * Hey: Forces a "Hey" animation instead of the base Sing animation, if Boyfriend hits this note, Girlfriend will do a "Hey!" too.
  * Hurt Notes: If Boyfriend hits this note, he plays a miss animation and loses some health.
  * GF Sing: Rather than the character hitting the note and singing, Girlfriend sings instead.
  * No Animation: Character just hits the note, no animation plays.

## Multiple editors to assist you in making your own Mod
![Master Editor Menu](docs/img/editors.png)
* Working both for Source code modding and Downloaded builds!

## Story mode menu rework:
![Story Mode Menu](docs/img/storymode.png)
* Added a different BG to every song (less Tutorial)
* All menu characters are now in individual spritesheets, makes modding it easier.

## Credits menu
![Credits Menu](docs/img/credits.png)
* You can add a head icon, name, description and a Redirect link for when the player presses Enter while the item is currently selected.

## Awards/Achievements
* The engine comes with 16 example achievements that you can mess with and learn how it works (Check Achievements.hx and search for "checkForAchievement" on PlayState.hx)
![Achievements](docs/img/Achievements.png)

## Options menu:
* You can change Note colors, Delay and Combo Offset, Controls and Preferences there.
 * On Preferences you can toggle Downscroll, Middlescroll, Anti-Aliasing, Framerate, Low Quality, Note Splashes, Flashing Lights, etc.
![Options](docs/img/Options.png)

## Other gameplay features:
* When the enemy hits a note, their strum note also glows.
* Lag doesn't impact the camera movement and player icon scaling anymore.
* Some stuff based on Week 7's changes has been put in (Background colors on Freeplay, Note splashes)
* You can reset your Score on Freeplay/Story Mode by pressing Reset button.
* You can listen to a song or adjust Scroll Speed/Damage taken/etc. on Freeplay by pressing Space.
* You can enable "Combo Stacking" in Gameplay Options. This causes the combo sprites to just be one sprite with an animation rather than sprites spawning each note hit.


#### Psych Engine by ShadowMario, Friday Night Funkin' by ninjamuffin99
