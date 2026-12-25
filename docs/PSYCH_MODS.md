# Psych Engine Mods

MultiSlice loads mods made for Psych Engine 1.0.4, 0.7.3 and older versions from the `mods` folder without any changes. Scripts can use the names of any of these versions, so `backend.ClientPrefs.data.downScroll` and the older `ClientPrefs.downScroll` both work.

## How it works

When the game scans the mods folder, it finds folders that look like Psych Engine mods: they have a `pack.json`, or they have no `_polymod_meta.json` and have `weeks`, `characters`, `stages`, `custom_events` or `custom_notetypes` folders.

Each one is converted once into files MultiSlice can read. The converted files are written inside the same mod folder:

| Psych Engine | MultiSlice |
| --- | --- |
| `pack.json` | `_polymod_meta.json` (only when the mod has none) |
| `data/<song>/<song>.json`, `<song>-<difficulty>.json`, `events.json` | `data/songs/<song>/<song>-metadata.json` and `<song>-chart.json` |
| `characters/<id>.json` | `data/characters/<id>.json` |
| `stages/<id>.json` | `data/stages/<id>.json` |
| `weeks/<id>.json` | `data/levels/<id>.json` |

Songs that are not in any week are added to a hidden level, so they still show up in Freeplay.

The list of converted files is kept in `_multislice_psych.json`. The conversion runs again when a source file changes. Delete that file to force a full conversion.

Images, sounds, music, songs, shaders, videos and fonts are read from the Psych Engine folders as they are.

## Charts

- Legacy and `psych_v1` charts both work, including BPM changes, section camera focus, alt animation and GF sections.
- Note types become note kinds with the same name.
- Base game stages (`stage`, `spooky`, `philly`, `limo`, `mall`, `mallEvil`, `school`, `schoolEvil`, `tank`) use the MultiSlice stages unless the mod has its own.
- `Voices.ogg`, or `Voices-Player.ogg` with `Voices-Opponent.ogg`, are used for the vocals. A character's `vocals_file` is used when `Voices-<vocals_file>.ogg` exists.
- Songs on a pixel stage (`stageUI` set to `pixel`, or `isPixelStage`) use the pixel note style.
- A chart without a stage uses the one Psych Engine picks for the base game song with that name.
- The chart `offset` moves the song like in Psych Engine.
- The song data is kept, so scripts can read `PlayState.SONG`: `SONG.notes[curSection].mustHitSection`, `sectionBeats`, `sectionNotes`, `SONG.speed`, `SONG.player2` and the other fields.
- `curSection`, `mustHitSection`, `gfSection`, `altAnim` and `onSectionHit` follow the real sections of the chart, including sections with a different number of beats.

## Weeks and menus

- `weekBefore` with `startUnlocked` off locks the week until the other one is beaten in Story Mode. Its songs stay out of Freeplay until then. `hiddenUntilUnlocked` hides it.
- `weekCharacters` show up in Story Mode. The mod's `images/menucharacters/<name>.json` files are used, and the base game characters are known by name.
- `weeks/weekList.txt` sets the order of the weeks of the mod.
- `data/credits.txt` (or `data/credits-<language>.txt`) is added to the credits.
- `pack.png` can be animated, with 150x150 frames and `iconFramerate` in `pack.json`.
- `data/<language>.lang` files translate `getTranslationPhrase`, `getFileTranslation` and the images loaded by scripts.
- `data/achievements.json` and `data/settings.json` of every enabled mod are used.

## Stages

- Character positions, camera offsets, `defaultZoom`, `camera_speed` and `hide_girlfriend` work like in Psych Engine.
- Girlfriend scrolls at 0.95, like in Psych Engine.
- The `objects` list keeps its order, with the characters written as `gf`, `dad` and `boyfriend` or `gfGroup`, `dadGroup` and `boyfriendGroup`. Characters missing from the list are drawn on top.
- `sprite`, `square` and `animatedSprite` objects support scale, scroll, color, alpha, angle, flip, blend, animations and `filters` (low quality, high quality, story mode and freeplay).
- An opponent whose name starts with `gf` stands in Girlfriend's place and hides her.
- Scripts see characters at the same `x`, `y`, `offset` and midpoint as in Psych Engine, so camera scripts that use `getMidpointX` and `cameraPosition` land in the right place. `boyfriendGroup`, `dadGroup` and `gfGroup` positions match the stage JSON, and so do `defaultBoyfriendX` and the others.
- Image paths in scripts ignore letter case, so `HUD/bar` finds `images/hud/bar.png` on Android and Linux too.

## Characters

- Sparrow, Packer, multi-atlas (`image` with commas) and Animate atlas characters all load. Each animation in a multi-atlas character uses the sheet that has its frames.
- Animate atlas characters play the symbol named in each animation and are placed by its registration point, like in Psych Engine. Atlases that only have frame labels work too.
- `position`, `camera_position`, `scale`, `flip_x`, `no_antialiasing`, `sing_duration`, animation offsets and indices work like in Psych Engine.
- Characters with `danceLeft` and `danceRight` dance every beat. Other characters dance every two beats.
- `healthbar_colors` colors the health bar.

## Notes

- `GF Sing`, `Alt Animation`, `Hey!` and `No Animation` notes work like in Psych Engine, and sections marked as `gfSection` or `altAnim` do too.
- Scripts can set `noAnimation`, `noMissAnimation`, `gfNote`, `animSuffix`, `ignoreNote` and `multAlpha` on notes in `unspawnNotes` and `notes`.
- Changes to the look of the notes in `unspawnNotes` are kept until each note scrolls in: `flipX`, `flipY`, `scale`, `offset`, `visible`, `color`, `offsetX`, `offsetY`, `offsetAngle`, `multAlpha`, and `alpha` and `angle` when `copyAlpha` and `copyAngle` are off.
- `notes`, `playerStrums`, `opponentStrums`, `strumLineNotes` and `grpNoteSplashes` work as groups: `visible`, `alpha`, `cameras`, `members`, `forEach`, `forEachAlive`, `add` and the rest, from Lua and HScript.
- Note splashes are placed like in Psych Engine. The `.json` next to the splash image (animations, `scale`, `allowRGB`, `rgb`) or the older `.txt` sets them up. The `vanilla`, `electric`, `diamond` and `sparkles` splashes of Psych Engine are included.
- `custom_notetypes/<name>.txt` sets properties on every note of that type, for example `ignoreNote: true` or `rgbShader.r: 0xFF00FF00`.
- `goodNoteHit` and `opponentNoteHit` are also called for each step of a sustain, with `isSustainNote` set to `true`.
- HScript can read and change notes in `game.notes` and `game.unspawnNotes`, with `note.rgbShader`, `note.noteSplashData` and `note.extraData`.
- Hold notes are built from the `hold piece` and `hold end` frames of the note skin, including the old `pruple end hold` name.
- Notes, sustains and hold covers follow their strum, like in Psych Engine. Moving a strum with `noteTweenX`, `setPropertyFromGroup('strumLineNotes', ...)` or any other way moves the notes of that lane too, and the notes copy the strum angle.
- Sustains of converted Psych note skins are drawn at 60% opacity like in Psych Engine. Note styles can set this with `alpha` inside `assets.holdNote.data`.
- `game.iconP1.changeIcon(name)` and `game.iconP2.changeIcon(name)` work in `runHaxeCode` and HScript.
- Note skins made for the Psych Engine RGB shader are detected and colored with the same palette as Psych (`arrowRGB`). Pre-colored skins and charts with `disableNoteRGB` keep their own colors.
- Lua and HScript can change the palette of a single note with `rgbShader.r`, `rgbShader.g`, `rgbShader.b`, `rgbShader.mult` and `rgbShader.enabled`.
- Setting `texture` on a note changes only that note, like in Psych Engine. Setting it on a strum changes the whole side.
- Songs with Psych Lua or HScript scripts get the Psych Engine time bar (`timeBar`, `timeTxt`) and `botplayTxt`. `ClientPrefs.timeBarType` ('Time Left', 'Time Elapsed', 'Song Name' or 'Disabled') and `setTimeBarColors` work on it.
- Text functions (`setTextString`, `setTextSize`, `setTextFont`, `setTextColor`, ...) also work on the game texts like `scoreTxt`, `timeTxt` and `botplayTxt`. Once a script sets the `scoreTxt` text, the game stops replacing it.
- `ratingPercent`, `ratingName`, `ratingFC` and `totalPlayed` can be read with `getProperty`, and `setRatingPercent`, `setRatingName` and `setRatingFC` change the values the scripts see.
- `runHaxeCode` can use `game.getLuaObject`, `game.createRuntimeShader`, `game.variables`, `game.modchartSprites` and `new Character(x, y, name, isPlayer)`.
- Health icons in `images/icons/` can be named `icon-<name>.png` or `<name>.png`.

## Interface

- `images/ready.png`, `set.png` and `go.png`, the ratings (`sick.png`, `good.png`, `bad.png`, `shit.png`) and the numbers (`num0.png` to `num9.png`) of the mod replace the ones of the game in its songs. Pixel stages and custom `stageUI` names use the `<name>UI` folder.
- `sounds/intro3.ogg`, `intro2.ogg`, `intro1.ogg`, `introGo.ogg` (with `introSoundsSuffix`) and `missnote1.ogg` to `missnote3.ogg` are used the same way.
- In songs of Psych Engine mods the health bar and the icons have the positions and the bop of Psych Engine.
- Note skins with their own colors have no hold covers, like in Psych Engine.
- `PlayState.ratingStuff` changes the rating names, and `ratingsData[0].hits` to `ratingsData[3].hits` count the judgements.

## Events

| Psych Engine event | Runs as |
| --- | --- |
| Change Character | `ChangeCharacter` |
| Play Animation | `PlayAnimation` |
| Add Camera Zoom | `BopCameraOnce` |
| Change Scroll Speed | `ScrollSpeed` |
| Camera Follow Pos | `FocusCamera` |
| Hey!, Set GF Speed, Alt Idle Animation, Screen Shake, Play Sound, Set Property | `PsychEvent` |
| Dadbattle Spotlight, Philly Glow, Kill Henchmen, BG Freaks Expression, Trigger BG Ghouls | `PsychEvent` |
| Any other event | `PsychEvent`, handled by `custom_events/<name>.lua` |

Lua scripts always receive `onEvent(name, value1, value2, strumTime)` with the original Psych Engine name and values.

## Lua scripts

These scripts are loaded:

- `scripts/*.lua`
- `data/<song>/*.lua`
- `stages/<stage>.lua`
- `characters/<name>.lua` for the characters of the song, including the ones from `Change Character` events
- `custom_events/<name>.lua` for every event used by the song
- `custom_notetypes/<name>.lua` for every note type used by the song

Callbacks use the Psych Engine arguments, for example `goodNoteHit(id, direction, noteType, isSustainNote)` and `onCountdownTick(counter)`.

- Scripts are loaded in the order of Psych Engine: `scripts`, stage, characters, note types, events and song. `onCreate` runs as soon as each file is loaded, so what the first three groups add stays below the HUD.
- `onUpdateScore` is called once before `onCreatePost`, and then every time the score changes.
- When two mods have a character or a stage with the same name, scripts still see the original name.
- `Function_Stop` cancels what the game was about to do. `Function_StopLua`, `Function_StopHScript` and `Function_StopAll` only keep the next scripts from being called.
- Lua scripts are called first, then HScript.
- `callOnLuas`, `callOnHScript`, `callOnScripts` and `callScript` return what the function returned, and take the Psych Engine arguments (`ignoreStops`, `ignoreSelf`, `excludeScripts`, `excludeValues`).
- Functions return the same values as in Psych Engine. Tweens, timers and sounds return their tag, and `getVar('tween_<tag>')`, `getVar('timer_<tag>')`, `getVar('sound_<tag>')` and `getVar('<sprite>')` give the object to HScript.
- Restarting a song with Psych Engine scripts creates the whole song again, so scripts start clean. `seenCutscene` stays `true`.
- `startDialogue(file, music)` opens the Psych Engine dialogue box with the portraits in `images/dialogue/`, and calls `onNextDialogue` and `onSkipDialogue`. Tap to continue, or tap the text in the corner to skip.

Psych Engine variables (`curBpm`, `scrollSpeed`, `songLength`, `difficultyName`, `score`, `misses`, `hits`, `rating`, `ratingName`, `ratingFC`, `defaultBoyfriendX`, `defaultPlayerStrumX0`, ...) and property names (`defaultCamZoom`, `songMisses`, `camOther`, `scoreTxt`, `boyfriendGroup`, `playerStrums`, `notes`, `unspawnNotes`, ...) are mapped to MultiSlice.

## HScript

`.hx` files run from the same folders as Lua scripts, and `runHaxeCode` and `runHaxeFunction` work inside Lua. Both use the names from Psych Engine (`PlayState`, `Character`, `ClientPrefs`, `Conductor`, `CustomSubstate`, `game`, `controls`, `parentLua`, ...). Fields and functions of the game can be used without `game.`, and `createCallback` and `createGlobalCallback` add functions to Lua. `game.updateScore`, `updateScoreText`, `fullComboFunction`, `updateIconsScale` and `updateIconsPosition` can be replaced with your own functions.

Imports work with the packages of Psych Engine 0.7 and 1.0 and with the names without package of 0.6, with `import x.Y as Z`, `import x.Y.field`, `using` and `package`. Modifiers such as `public` and `static` are accepted. Imports of classes that moved in Flixel, like `flixel.system.FlxSound`, find the new ones. Errors in the log have the name of the script and the line.

`game.members`, `insert`, `remove`, `addBehindBF`, `addBehindDad` and `addBehindGF` use the drawing order of Psych Engine, so objects can be put between the characters and the stage.

Functions and variables declared in the file stay available to callbacks, `callOnHScript` and `runHaxeFunction`.

These Psych Engine classes work in HScript, and in `getPropertyFromClass`, `setPropertyFromClass` and `callMethodFromClass` from Lua, with or without their package (`backend.CoolUtil`):

- `Paths` returns graphics and atlases like in Psych Engine (`Paths.image('x').width`, `Paths.getSparrowAtlas`, `Paths.getMultiAtlas`), and finds files with `modFolders`, `mods`, `fileExists` and `getTextFromFile`
- `CoolUtil`, `Mods`, `Difficulty`, `WeekData`, `Highscore`, `Song`, `Language`, `Achievements`, `Controls` and `ClientPrefs.data`
- `Conductor` with `crochet`, `stepCrochet`, `getBeat`, `getStep` and `bpmChangeMap`
- `File` and `FileSystem`, only for files inside `mods/` and the game's assets
- `Note`, `StrumNote`, `NoteSplash`, `Character`, `HealthIcon`, `Bar`, `HealthBar`, `AttachedSprite`, `AttachedText`, `Alphabet`, `BGSprite`, `CutsceneHandler` and `ColorSwap` can be created with `new`
- `LuaUtils`, `FunkinLua`, `CustomSubstate`, `Rating`, `InputFormatter`, `StageData` and `TJSON`
- `MusicBeatState.switchState` with the menus of Psych Engine (`MainMenuState`, `FreeplayState`, `StoryMenuState`, `OptionsState`, `TitleState`, ...) opens the ones of MultiSlice
- `PlayState.SONG = Song.loadFromJson(chart, song)` followed by `LoadingState.loadAndSwitchState(new PlayState())` or `MusicBeatState.resetState()` opens another song

`PlayState` fields that change the song also work from both languages: `healthGain`, `healthLoss`, `instakillOnMiss`, `skipCountdown`, `skipArrowStartTween`, `camZoomingDecay`, `gfSpeed`, `canReset`, `strumsBlocked`, `updateTime`, `songLength`, `startCallback`, `endCallback`, `uiGroup` and `noteGroup`.

Characters have the Psych Engine fields and functions (`curCharacter`, `playAnim`, `heyTimer`, `stunned`, `skipDance`, `cameraPosition`, `healthColorArray`, `singDuration`, `animOffsets`, ...), and strums have `playAnim`, `resetAnim`, `downScroll` and `rgbShader`.

Add `"runsGlobally": true` (or `"isGlobal": true`) to `pack.json` to run the mod's `scripts/` folder in every song. Without it, those scripts only run in the mod's own songs. See [GLOBAL_MODS.md](GLOBAL_MODS.md).
