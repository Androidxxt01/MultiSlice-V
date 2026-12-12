# NightmareVision Mods

MultiSlice loads mods made for [NightmareVision](https://github.com/NMVTeam/NightmareVision) from the `mods` folder.

NightmareVision is built on Psych Engine and uses the Psych Engine file formats, but keeps the files in other folders. MultiSlice reads those folders as if they were a Psych Engine mod and converts them the same way, so everything in [PSYCH_MODS.md](PSYCH_MODS.md) applies here too.

## How a mod is found

A folder is treated as a NightmareVision mod when it has a `meta.json`, has no `pack.json`, and has at least one of these:

- JSON files in `data/characters` or `data/weeks`
- a stage folder with `data/stages/<stage>/data.json`
- a song with Psych Engine charts in `songs/<song>/charts`

## Folders

| NightmareVision | Read as |
| --- | --- |
| `meta.json` | `pack.json` (name and description) |
| `data/characters/<id>.json` | `characters/<id>.json` |
| `data/stages/<stage>/data.json` | `stages/<stage>.json` |
| `data/weeks/<id>.json` | `weeks/<id>.json` |
| `songs/<song>/charts/<difficulty>.json` | `data/<song>/<song>-<difficulty>.json` (`normal` becomes `<song>.json`) |
| `songs/<song>/charts/events.json` | `data/<song>/events.json` |
| `data/events/`, `data/notetypes/` | `custom_events/`, `custom_notetypes/` |

- When a song has a `meta.json` with a `difficulties` list, only those charts become difficulties.
- The `picospeaker` chart is not shown as a difficulty.
- The audio is read from `songs/<song>/audio/`. `Voices-player.ogg` and `Voices-opp.ogg` work, and so does a single `Voices.ogg`.
- Images, sounds, music, shaders, videos and fonts are read from the same folders as in NightmareVision.

## Scripts

HScript files (`.hx`) are loaded from:

- `data/scripts/*.hx`, in every song of the mod
- `data/stages/<stage>/script.hx` and any other `.hx` in the stage folder
- `songs/<song>/script.hx` and any other `.hx` in the song folder
- `data/events/<name>.hx` for every event the song uses
- `data/notetypes/<name>.hx` for every note type the song uses
- `data/characters/<id>.hx` for the characters in the song

`onLoad` is called before `onCreate`, like in NightmareVision.

These NightmareVision imports work: `funkin.objects.BGSprite`, `funkin.states.PlayState`, `funkin.backend.Conductor`, `funkin.Paths`, `funkin.objects.Character`, `funkin.objects.HealthIcon`, `funkin.objects.note.Note`, `funkin.objects.note.StrumNote`, `funkin.backend.MusicBeatState`, `funkin.states.substates.GameOverSubstate`, `funkin.states.substates.PauseSubState` and `funkin.objects.Alphabet`. `BGSprite` works like in Psych Engine.

## Events

The NightmareVision events with Psych Engine names work as described in [PSYCH_MODS.md](PSYCH_MODS.md). These are handled too:

| Event | What it does |
| --- | --- |
| Camera Zoom | Tweens the camera zoom to value 1 times the stage zoom, over the seconds in value 2 |
| Set Cam Zoom | Sets the camera zoom to value 1 |
| HUD Fade | Fades the HUD camera to the alpha in value 1, over the seconds in value 2 |
| Camera Fade | Fades the game camera to the alpha in value 1, over the seconds in value 2 |

## Not supported yet

- Modcharts made with the NightmareVision `ModManager` and modifiers
- Custom states (`stateRedirects` in `meta.json`)
- Note skins from `data/noteskins`
- Freeplay tabs from `data/freeplay.json` (the songs still show up in Freeplay)
- The `Set Cam Pos` event
- NightmareVision objects that have no MultiSlice version, like the ABot visualizer
