# Rules: Things That Happen, Without Code

A rule says **when** something happens and **what** to do. Put rules in `data/rules/` of your mod, in any `.json` file:

```json
[
  { "on": "beat", "every": 4, "do": "shake 0.005" },
  { "on": "noteMiss", "do": "hurt 3" },
  { "on": "songStart", "do": { "text": "Good luck!", "for": 2 } }
]
```

Comments and trailing commas are fine. Press F5 to load your changes. When a rule has a mistake, a warning tells the file, the rule and what is wrong, and the other rules keep working.

Rules run in every song, unless the mod has songs of its own: then they run in those songs only. Add `"isGlobal": true` to the mod's `_polymod_meta.json` to run them everywhere.

## When: `on`

One name, or a list of names.

| Name | When | `value` |
| --- | --- | --- |
| `beat`, `step`, `section` | on each beat, step or section of the song | its number |
| `noteHit` | the player hits a note | `"left"`, `"down"`, `"up"` or `"right"` |
| `opponentHit` | the opponent hits a note | the direction |
| `noteMiss`, `ghostMiss` | a note is missed, a key is pressed for nothing | the direction |
| `holdHit`, `holdDrop` | a hold note is hit or let go too soon | |
| `combo` | the combo goes up | the combo |
| `event` | an event of the chart runs | the name of the event. Its fields can be used by name. |
| `customEvent` | every frame while a custom event runs | the name of the event, with `progress` and `eased` from 0 to 1 |
| `countdown` | during the countdown | `3`, `2`, `1` or `"go"` |
| `songLoaded`, `songStart`, `songEnd`, `songRetry`, `gameOver`, `pause`, `resume` | what the name says | |
| `key` | a key is pressed | the key, such as `"space"` |
| `screen` | another screen opens | its name, such as `"FreeplayState"` |
| `update` | every frame, use it with care | the seconds since the last frame |

The other events of the game work too, in the same style: `cutsceneStart`, `dialogueLine`, `characterSelected`.

## Which ones

All of these are optional:

| Field | What it does |
| --- | --- |
| `every`, `offset` | Runs every that many beats, steps or combo, starting from `offset`. |
| `at` | Runs only at that value, or at the ones in a list: `"at": [32, 64]`. |
| `from`, `to` | Runs only between these values. |
| `where` | Things that have to match: `{"song": "bopeebo", "difficulty": ["hard", "erect"]}`. For notes there are also `kind`, `direction` and `judgement`. |
| `if` | An expression that has to be true: `"health < 30 && combo > 10"`. |
| `needs` | A [condition](ADVANCED_MODS.md#conditions), such as `"setting:hard-mode"` or `"mod:other-mod"`. |
| `once` | Runs once per song. |
| `limit` | Runs at most that many times per song. |
| `chance` | Runs that percent of the times. |

A file can also be an object, so that a `where` holds for all of its rules:

```json
{
  "where": { "song": "neon-lights" },
  "vars": { "hits": 0 },
  "rules": [
    { "on": "beat", "at": 32, "do": ["flash", "zoom 1.2"] }
  ]
}
```

## What: `do`

One step or a list of steps. A step is short text, `"shake 0.01"`, or an object when it needs more: `{"shake": 0.01, "time": 0.5}`. Each step has one action.

**On the screen**

| Action | Fields |
| --- | --- |
| `text` | `x`, `y`, `size`, `color`, `font`, `width` |
| `image` | the path of a picture, `x`, `y`, `play` for an animation of its XML, `fps`, `loop` |
| `box` | the color, `width`, `height`, `x`, `y` |
| `move` | what to move, `x`, `y`, `byX`, `byY`, `scale`, `alpha`, `angle`, `time`, `ease` |
| `tint` | what to color, `to` |
| `hide`, `show`, `remove` | the name of the thing |
| `anim` | `"bf hey"`: who and which animation |

`text`, `image` and `box` also take:

- `id`: a name, so other rules can `move` or `remove` it. A `text` with the same `id` changes the one that is there.
- `for`: the seconds it stays.
- `scale`, `alpha`, `angle`.
- `camera`: `"hud"` (over everything) or `"game"` (in the stage), and `layer`, where higher is closer.

`move`, `tint`, `hide` and `show` take an `id`, `bf`, `dad`, `gf` or the name of a prop of the stage. `move` also takes `hud` and `game`.

**Camera and effects**

| Action | Fields |
| --- | --- |
| `shake` | how much, `time`, `camera` |
| `flash`, `fade` | the color, `time`, `camera`. `"back": true` fades back in. |
| `zoom` | how much, `time`, `ease` |
| `bop` | how much the camera bops, `every` how many beats |
| `focus` | `bf`, `dad` or `gf`, or `x` and `y`, `time`, `ease`. With nothing it goes back to normal. |
| `shader` | the name, `target`, `values`. `"shader none"` takes it off. |

**Sound**: `sound` and `music`, with `volume`.

**The song**

| Action | Fields |
| --- | --- |
| `heal`, `hurt`, `health` | a percent of the health bar |
| `score` | the points to add |
| `speed` | the scroll speed, `time`, `ease`, `who` (`player`, `opponent` or `both`) |
| `character` | the new character, `who` (`bf`, `dad` or `gf`) |
| `event` | the name of a chart event, `value` |
| `cancel` | stops what was about to happen, such as the miss of a `noteMiss` |
| `endSong` | |

**Logic**

| Action | Fields |
| --- | --- |
| `set` | the name of a variable, `to` |
| `add` | the name of a variable, `by` (1 if not set) |
| `toggle` | the name of a variable |
| `wait` | the seconds before the next steps |
| `pick` | a list of steps, one of them runs |
| `emit` | the name of your own event, for other rules (`on`) and for scripts |
| `stop` | skips the rest of the steps |
| `save` | a name, `to`. It is kept when the game closes, read it with `saved("name")`. |
| `log` | text for the log |

Any step can have its own `if`.

## Values

Text can hold expressions in `{ }`, and a value that starts with `=` is calculated:

```json
{ "on": "combo", "every": 50, "do": [
  { "text": "{combo} COMBO!", "id": "combo", "y": 200, "color": "#FFDD00", "for": 1.5 },
  { "heal": "=combo / 25" }
] }
```

You can use your variables, `value`, `event`, `beat`, `step`, `section`, `seconds`, `bpm`, `health` (0 to 100), `combo`, `misses`, `score`, `accuracy`, `song`, `difficulty`, `variation`, `stage`, `bf`, `dad`, `gf`, `screen`, `playing`, `botplay`, `mobile`, and `random(min, max)`, `randomInt(min, max)`, `chance(percent)`, `saved("name")`.

## A longer example

A mine that hurts, and a warning when the health is low:

```json
{
  "vars": { "warned": false },
  "rules": [
    {
      "on": "noteHit",
      "where": { "kind": "mine" },
      "do": ["hurt 20", { "flash": "#FF0000", "time": 0.3 }, "shake 0.02", "anim bf hit"]
    },
    {
      "on": "beat",
      "if": "health < 25 && !warned",
      "do": [
        { "set": "warned", "to": true },
        { "text": "Careful!", "color": "#FF4444", "size": 48, "for": 2 },
        { "wait": 10 },
        { "set": "warned", "to": false }
      ]
    }
  ]
}
```

## From scripts

Scripts can add actions and events of their own:

```haxe
ModRules.action("confetti", (value, args) -> makeConfetti(args.float("amount", 20)));
ModRules.fire("bossPhase", 2);
```
