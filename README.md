# Wise-Guys-Beta
Goodfellas based '70s era mob game 

**Wise Guys** is an original 1970s Brooklyn crime saga for Windows, built in **Godot 4.3** (GDScript).
You run a three-man crew (Johnny "Boy" Taylor, Bobby McCormick, Frankie Vinchenzo), switch between them,
work jobs around the neighborhood, and steer the story through mood-based dialogue choices toward one of
six endings. All characters, names, music and story are original.

**Current code:** v0.5 shipped build plus the v0.6 work in progress (Act II, new camera, meters menu).

## Where to start

| File | What it is |
| --- | --- |
| [`DESIGN.md`](DESIGN.md) | Full game design: story, cast, meters, endings, roadmap |
| [`HANDOFF.md`](HANDOFF.md) | Code tour, file map, how to run/test/export, known bugs, **code review checklist** |
| [`PLAYER_GUIDE.md`](PLAYER_GUIDE.md) | How to play: controls and player-facing rules |
| [`AI_PROMPT.md`](AI_PROMPT.md) | Paste-ready prompt for handing the project to another AI assistant |

## Run it from source

1. Install **Godot 4.3 stable** (standard build, not .NET): https://godotengine.org/download/archive/4.3-stable/
2. Run Godot, click **Import**, pick this repo's `project.godot`.
3. Press **F5**. First launch takes a few seconds while Godot imports assets (it creates a `.godot/` cache, which git ignores).

## Repo layout

```
project.godot, export_presets.cfg   Godot project + Windows export preset
scenes/      .tscn scenes
scripts/     all game code (GDScript)
dev/         dev/test scenes
audio/       music, radio stations, voice-over (.ogg, generated)
models/      character .glb files (generated from CC0 MakeHuman base)
textures/    generated building/street textures
tools/       Python generators for audio, voices, characters, textures
```

Large binaries: nothing in the repo is over 5 MB, so it uses plain git (no Git LFS). The Windows `.exe`
and zips are not committed; put builds on a GitHub Release instead.

## For reviewers

Start with `HANDOFF.md` section on code review. Open an Issue or a PR comment for anything you find;
small fixes are welcome as PRs against `main`.

## Updating this repo with a new build

The game is developed in Claude project threads and packed as a source zip (the "handoff pack").
To bring a new version in:

1. Get the latest `WiseGuys_source.zip` from the handoff pack and unzip it.
2. Copy its contents over this repo, **except** rename its `README.md` to `PLAYER_GUIDE.md`
   (this `README.md` is the repo front page) and leave `.gitignore` / `.gitattributes` alone.
3. Check `git status`, then commit on a branch (e.g. `update-v0.6`) and open a PR into `main`.

Or just ask Claude in the project to "push the latest build to GitHub", and it will do the same steps.
