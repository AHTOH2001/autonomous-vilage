# Autonomous Village

A 2D simulator of villages that live, build, trade, fight and sometimes die without you.
Made with Godot 4.8 and GDScript.

## Run it

Open the folder in Godot 4.8 or later and press F5. Every run uses a random seed, shown in
the menu. Type a seed there to replay the same map.

| Control | Action |
| --- | --- |
| W A S D, arrow keys, or drag with the right or middle mouse button | Move the camera |
| Mouse wheel | Zoom |
| Space | Pause |
| 1, 2, 3, 4 | Speed |
| Z, X, C, V, B, or the buttons on the left | Choose a power, then left click to use it. Right click or Escape puts it away. |
| Escape, or the Menu button | Save, load, start a new run, read the history |
| Left click | Inspect anything: people, buildings, fields, trees, rich soil, lakes, wolves |

## How it is organised

| Folder | What it holds |
| --- | --- |
| `simulation/` | The rules of the world. Knows nothing about drawing, so it can run without a screen. |
| `data/` | Building recipes as Godot resources. Change a cost here, not in code. |
| `view/` | Draws the simulation and moves the camera. Never changes the simulation. |
| `ui/` | The panels and buttons. |
| `saving/` | Writes the whole world to a file and reads it back. |
| `game/` | Connects the parts and runs the clock. |
| `tests/` | Checks that run without a screen. |

The simulation moves in fixed ticks and uses one seeded random generator. The same seed
always gives the same story, at any speed.

## How the village decides

- `village_council.gd` scores what to build from need, character and a little misjudgement.
- `village_character.gd` holds what the village cares about. Hard times can change it.
- `trade_planner.gd` hands out trades. Well-fed children mostly follow a parent, children
  who went hungry mostly do not.
- `villager_mind.gd` picks what one person does next.

## What you can do

You are an unseen spirit. Each power in `data/powers/` costs strength, which comes back
slowly. `spirit.gd` changes the land, never the people. `faith.gd` decides who notices,
what they feel about it and how that sways the village.

## What can go wrong

`dangers.gd` runs five dangers, each in its own `*_danger.gd` file. None is scripted: fire
needs dry land, floods need wet years or snow melt, sickness needs hunger, crowding or cold,
and wolves come in winter, sooner where the forest is thin. People fight fires, nurse the
sick, run from wolves or drive them off.

## When a village dies

Its buildings fall down, its fields go wild and the forest comes back. `newcomers.gd` brings
travellers who search the ruins and then settle there, settle nearby or move on. Builders
take old ruins apart for wood and stone. Living villages get visitors too, and decide for
themselves whether strangers may stay. Each village is a `chapter.gd` in the history.

## Saving

The game saves by itself every year and when you leave a run. `object_graph.gd` walks
through the simulation and writes every variable it finds, so new variables are saved
without extra work. A new class whose `_init` cannot run with empty arguments needs a line in
`_create_blank()`. Raise `VERSION` in `save_store.gd` only when old saves can no longer work.

## Tests

```
godot --headless --path . --import
godot --headless --path . --script res://tests/run_tests.gd
```

To see how long villages last, run many of them for 40 years each. The numbers are the
years, the first seed and the last seed:

```
godot --headless --path . --script res://tests/survey.gd -- 40 1 5
```

Add `kind` or `cruel` at the end to let a sample player use powers in those villages.

## Branches

`main` always runs. Each step is built on its own branch, uncertain ideas go on `try/...`
branches, and each finished step gets a tag.
