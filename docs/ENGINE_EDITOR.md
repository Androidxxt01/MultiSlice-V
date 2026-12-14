# Engine Editor

The Engine Editor changes MultiSlice itself from inside the game: its name, gameplay rules, HUD, first screen and player options. Open it from the debug menu (**Engine Editor**).

The left panel has five sections. The right side shows a live preview of the window title, the main menu version text, the hit windows and the HUD.

## Sections

### Identity

| Value | What it does |
| --- | --- |
| Engine Name | Used in the version text, window title, logs, crash reports and the `generatedBy` of saved charts. |
| Version Text | Text in the corner of the main menu. `{name}` and `{version}` are replaced. |
| Window Title | Title of the game window. Empty keeps the one from the project. |
| Window Icon | A PNG in the mod or the game files, like `images/icon.png`. |
| Story Menu Color | Background of weeks that don't set their own color. |
| Discord App ID | Your Discord application for Rich Presence. Applies on the next start. |

### Gameplay Rules

Hit windows (Perfect, Sick, Good, Bad, Shit) in milliseconds, the score for a perfect hit, the minimum score, the miss and ghost miss score, and how much health each rating, hold, miss, ghost miss and mine gives or takes, in percent of the bar. The Shit window is also the latest a note can be hit.

### HUD

| Value | What it does |
| --- | --- |
| Score Text | Replaces the text under the health bar. Use `{score}`, `{breaks}`, `{misses}`, `{accuracy}`, `{combo}` and `{rating}`. Empty keeps the default. |
| Botplay Text | Text shown while Botplay is on. |
| Health Bar Position | `auto` follows Downscroll, or always `top` or `bottom`. |
| Opponent and Player Bar Color | Health bar colors for characters without their own. |
| Health Icons, Show Score, Ratings and Combo | Turn those parts of the HUD off. |

`{rating}` is S+ (99%), S (95%), A (90%), B (80%), C (70%), D (60%) or F. Accuracy counts a Sick as 100%, Good 75%, Bad 50% and Shit 25%.

### Screens

**Start Screen** picks the first screen after loading: `title`, `main-menu`, `freeplay` or `story-menu`. **Title Intro** off skips the intro texts and goes straight to the logo.

### Options

**Set** gives a player option a new default. Players get it once and can still change it. If you change the default later, they get the new one once too.

**Lock** always uses your value and hides the option.

**Hidden Options** removes options from the Options menus without changing them.

## Saving

| Button | Where it goes |
| --- | --- |
| Save to Mod | Writes `data/engine.json` in the mod picked in **Mod** and applies it right away. |
| Save File | Saves `engine.json` anywhere, to put in a mod later. |
| Export Code | Writes `source/funkin/engine/EngineDefaults.hx`, or lets you save it if the source folder isn't next to the game. Build the engine again to bake the values in. |
| Apply / Test | Use the values without saving. Test opens the start screen; open the editor again from the debug menu to keep editing. |

Only values that differ from the engine's defaults are saved, so a mod's `engine.json` stays small.

## Load order

1. The values in the code.
2. `EngineDefaults.hx`, which is what Export Code writes.
3. `data/engine.json` of each loaded mod, in load order. Later mods win, and their option defaults, locks and hidden options are added together.

Values are read again when mods reload (F5).

## engine.json

```json
{
	"identity": {
		"name": "Funkin' Plus",
		"versionText": "{name} {version} | by me",
		"windowTitle": "{name}"
	},
	"gameplay": {
		"sickWindow": 40,
		"missHealth": -5
	},
	"hud": {
		"scoreText": "Score: {score} | Misses: {misses} | {accuracy} ({rating})",
		"playerColor": "#31B0D1"
	},
	"screens": {
		"startScreen": "main-menu",
		"titleIntro": false
	},
	"options": {
		"defaults": {"ghostTapping": true, "downscroll": true},
		"locked": ["ghostTapping"],
		"hidden": ["Galaxy Menu"]
	}
}
```

Scripts can read the current values from `funkin.engine.EngineConfig`, like `EngineConfig.sickWindow` or `EngineConfig.name`.
