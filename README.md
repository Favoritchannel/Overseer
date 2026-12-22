# Overseer: Forever FPS Optimizer, Addon Manager & Minimap Buttons

An FPS optimizer, addon manager and minimap button menu for WoW Forever.

Which addon did that? Point at a window, button or tooltip and Overseer names the addon behind it. It also shows what each addon costs in FPS, lists Lua errors and changed settings, gathers the minimap buttons into one menu and lightens the graphics settings only in the places where your FPS drops.

![Overseer names the addon behind anything on screen](docs/overview.jpg)

For the WoW Forever client 1.60.1 (interface 16001 and 16002).

| | |
|---|---|
| ![Point at a window and get the name of its addon](docs/point.jpg) | ![What each addon costs in FPS](docs/cost.jpg) |
| ![Graphics settings for each kind of place](docs/graphics.jpg) | ![All minimap buttons in one menu](docs/minimap.jpg) |

The pictures show the addon's own windows with sample numbers and made-up addon names. The art around them is decoration.

## Install

Install it from [CurseForge](https://www.curseforge.com/wow/addons/overseer-forever-fps-optimizer-addon-manager), or download the archive from [Releases](https://github.com/Favoritchannel/Overseer/releases) and unpack it into `Interface/AddOns` of the game folder. There must be a folder named `!Overseer` there. The exclamation mark matters: it puts Overseer early in the loading order, so it can watch the addons that load after it.

## Use

- The addon buttons around the minimap go into one menu. The button with the blocks opens it. Addons without a button are listed too if they can be opened. Drag the ones you use most to the top.
- Auto graphics never lower the resolution, the render scale or the textures. If a computer cannot reach the chosen goal, the Graphics page says so and shows what is possible.
- The eye next to it, or `/overseer`, opens the window.
- `/overseer who` starts pointing right away. Ctrl holds the card, Escape ends it. The window folds into a small plate meanwhile.
- The key for pointing is set on the Settings page: click the field, press the key. Keys for the window, the menu and the FPS meter are in the game's key bindings under AddOns, Overseer.
- A red number on the eye means something needs your look: an error or a changed setting. One click opens it.
- Nine languages: English, German, French, Spanish, Portuguese, Italian, Polish, Ukrainian and Russian. Overseer follows the game; another one can be chosen on the Settings page.
- A new version is announced once by a small notice, later by a button in the window. Copies of Overseer in a guild or group tell each other their version number over the hidden addon channel, nothing else. The switch is on the Settings page.
- Next to the language there is a choice of fonts. Every language remembers its own, and only fonts that have all its letters are offered.

## What is where

| Folder | What it holds |
|---|---|
| `!Overseer` | the addon |
| `tests` | a stand-in for the game client and the tests that run in it |
| `tools` | the release check and the pictures of every screen |
| `docs` | the pictures on this page |

`python -I tools/release.py --lua <folder>` runs all tests side by side and builds the archive; `<folder>` holds `lua5.1` and `luac5.1`. One group of tests alone: `lua5.1 tests/overseer_test.lua core`.

## Bugs and ideas

Open an [issue](https://github.com/Favoritchannel/Overseer/issues). Name the addon you pointed at and what Overseer called it. For an error, the Copy button on the What happened page gives the text.

## License

The code and the textures are under the MIT license. Most icons come from the game and are not part of the archive. The fonts Philosopher and PT Sans are under the SIL Open Font License 1.1, their texts lie next to them in `!Overseer/Fonts`.
