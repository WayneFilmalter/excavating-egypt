# Excavating Egypt

A cartoon-3D incremental game for macOS about digging up ancient Egypt, one careful layer at a time.

You start as a volunteer with bare hands and an empty museum building. Brush away sand, uncover real artifacts at 24 real sites, clean, restore, decipher and catalogue them in your tent, and put them on display. Visitors bring in ticket money, which buys better tools, a crew, and the permit for the next site.

Along the way the game teaches you to read hieroglyphs and a fair amount of Egyptian history, archaeology and law. Everything it tells you about the past is drawn from published sources, listed in [`docs/sources`](docs/sources).

![The dig](docs/images/dig.png)

| Tent | Map |
| --- | --- |
| ![Tent](docs/images/tent.png) | ![Map](docs/images/map.png) |

## How it plays

- **Dig.** Each site is a trench of stacked layers: loose sand, packed sand, silt, gravel, mudbrick, rubble, hard crust, stone blocks. Every layer cleared pays a little. Debris flies, sand slumps into cuts dug too steeply, and blocks have to be levered out.
- **Go gently near a find.** Dark, disturbed soil means something is close. Rough tools are fast but damage what they hit; switch to a brush or the conservator's kit for the last layer.
- **Tools wear out.** Repair or replace them in the tent. Each tool can be upgraded, a little at a time.
- **Work on what you find.** Clean, restore, decipher, catalogue. Each raises the artifact's value, and deciphering and cataloguing earn Knowledge.
- **Fill the museum.** Exhibits earn money every second, including for a few hours while the game is closed.
- **Move on.** A new site needs cash and Knowledge, so the learning is part of the game.

All finds stay in Egypt in your museum, as Egypt's Antiquities Protection Law (No. 117 of 1983) requires. Museum labels say where each real object is today.

## Controls

| Action | Controller | Keyboard / mouse |
| --- | --- | --- |
| Move cursor / menu | D-pad or left stick | Arrow keys or WASD, mouse |
| Dig / confirm (hold to keep digging) | A | Space or Return, left click |
| Back | B | Escape |
| Lift find / secondary | X | E |
| Go to tent | Y | T |
| Previous / next tool or tab | LB / RB | Q / R |
| Previous / next screen | LT / RT | [ / ] |
| Orbit camera | Right stick | Right-drag or Option-drag |
| Zoom | Stick clicks | Scroll, = and - |
| Pick a tool directly | | Number keys 1-9 |
| Pause and settings | Menu / Options | P |

Xbox, PlayStation, Switch Pro and MFi pads work through Apple's Game Controller framework. Generic USB pads that macOS does not recognise are read directly and can be remapped in the pause menu.

## Build and run

Requires macOS 14 or later and Xcode 16 or later (Swift 6 toolchain). No other dependencies.

```sh
./Scripts/build-app.sh          # builds build/Excavating Egypt.app with its icon
open "build/Excavating Egypt.app"
```

For development:

```sh
swift run ExcavatingEgypt       # run without bundling
swift test                      # game-logic tests (fast, no UI)
```

The app is signed ad hoc for local use. It is not notarised, so on another Mac you would need to right-click and choose Open the first time.

Progress is saved to `~/Library/Application Support/ExcavatingEgypt/save.json` every 30 seconds, when you change site, and when you quit.

## How it is put together

```
Sources/GameCore/          Game rules and all content. Pure Swift, no UI frameworks.
  Model/                   Game state and the simulation
  Economy/                 Every tuning number, tools and upgrades
  Dig/                     Trench grid and ground generation
  Puzzles/                 Decipher, lesson and quiz generation
  Content/                 Sites, artifacts, hieroglyphs, quiz and journal
  Save/                    JSON save file
Sources/ExcavatingEgypt/   The macOS app: SwiftUI, SceneKit, Game Controller, AVAudioEngine
Tests/GameCoreTests/       Logic tests
Scripts/                   App bundling and icon generation
docs/sources/              Where the facts come from
```

All 3D models are built in code from simple shapes, and all sound and music is synthesised at run time, so the game ships no model, texture or audio files. The only images in the repository are the README screenshots.

## A note on accuracy

Dates, names, findspots and museum locations were checked against the holding museums and standard references; see `docs/sources`. Where scholars disagree the game says "c." or "probably". The hieroglyph lessons follow standard Middle Egyptian sign values. Two things are deliberately not history: your mentor, Dr. Nadia Mansour, is fictional, and so is the music, because nobody knows how ancient Egyptian music really sounded.

If you spot an error, please open an issue.
