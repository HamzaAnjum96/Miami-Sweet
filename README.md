# Miami Sweet

A portrait Android pixel-art game about the street trade in outlawed sugar in Miami, played from an in-game phone. The map is the real city condensed to fewer, larger blocks, with real names for its neighbourhoods, water, streets and causeways; every business and person in the game is invented. Take jobs from the map, hear about new work by text, and grow from a few baggies to bricks, dens, garages and vehicles.

[Game and Android design](https://github.com/HamzaAnjum96/Miami-Sweet/blob/1e861ee53af80125d6043fe950051936ff588127/docs/street-game-design.md) · [Three phone visual targets](https://github.com/HamzaAnjum96/Miami-Sweet/blob/1e861ee53af80125d6043fe950051936ff588127/docs/visual-targets/README.md)

## Play the phone build

Open `project.godot` in **Godot 4.7.2 Standard** and press F6 on the main scene or F5 on the project. It runs offline. The phone opens on its home screen: a widget with your cash, level and next step, and six apps.

- **Maps** is the city. Drag to move, pinch or use the mouse wheel to step between ½×, 1×, 2× and 3×, and tap a pin to open its jobs on the sheet at the bottom. The sheet shows what you pay, what you get and how long it takes, keeps its button in reach and scrolls anything longer. A job that can't start says why and offers a way to sort it out, without starting anything. Arrows at the edge point to jobs that are ready or suggested.
- **Messages** carries the tutorial, tips and new work: when a job opens up, the contact who offers it texts you, and the chip under the text opens that pin.
- **Real Estate** sells dens and garages. Tapping a den or garage you don't own on the map opens its listing; Back returns to the map.
- **Stash** shows the block grid, perks, tools, running jobs and the last receipt.
- **Calendar** lists events on now and coming up.
- **Settings** has Reduce motion, haptics, notification banners, credits and Reset progress.

Android Back steps back through apps and returns to the home screen; the bar at the bottom also goes home.

The tutorial is three instant steps: meet Lio at the Night Window, pick up the baggie she fronts you at Tide Pier, and sell it at Palm Arcade for $45. Then pickups cost cash: three baggies for $30 at the pier, sold for $20 each at the arcade. Every job pays rep, and new jobs and districts open as your level rises; the next level's jobs show as locked pins. One street job runs at a time, dens run their own jobs, and a vehicle is busy while a job uses it. Collect a finished job from its pin. All prices, times and rep are prototype values in `data/jobs`.

What you carry fills a grid of blocks, 5 wide and 5 rows to start: 3 baggies share a block and a brick fills one. A job reserves the blocks its reward needs when it starts, so it won't start without room, and selling always works. Every level after the first gives a perk point. Perks add rows (Deep Pockets) or pack items tighter (Tight Packing, Brick Strap), and dens add stash rows, with the bigger dens packing tighter too. Stash shows the grid: held blocks are solid, blocks held for stock on its way are dashed with an arrow, and free blocks are an outline, so the states read without colour.

Time-limited events run from the clock, so they need no server: a bake sale every Saturday in a different neighbourhood, and seasonal weeks such as Valentine's, spring break, the Fourth of July, Halloween and the winter holidays. While one runs, sales pay more and jobs take less time, citywide or in its neighbourhoods. A contact texts before it starts and when it begins. A job keeps the deal it started with, even if the event ends first. Events and their texts are `.tres` files in `data/events`.

## Android

The **Android playable** pull-request workflow exports a signed **debug APK** for arm64 and x86_64. Open the workflow run and download **Miami-Sweet-Android**. Extract the APK and install it on your Android test device. The same workflow installs that APK on an API 35 emulator, opens Maps from the home screen, plays the tutorial using touch events, starts a paid pickup, stops the app, reopens it and collects, taps a map pin to start a sale, drags the map, and uses Back to return to the home screen. Phone screenshots are a separate run artifact.

The debug signing key is generated for each run. For testing updates that retain local progress, use a consistent local debug keystore. The game saves on the device. Removing the app may remove the save.

To export locally, install the matching Godot Android templates, configure OpenJDK 17 and the Android SDK in Godot, and prepare a debug keystore. From the project directory run:

```sh
mkdir -p build
godot --headless --editor --import
godot --headless --export-debug Android build/Miami-Sweet.apk
```

## Rebuilding the pixel map

The game reads the full map, overview and water mask from `assets/map/`. To regenerate them after editing city data, use Godot 4.7.2 and Python 3 with NumPy and Pillow. Run the following from the project root.

```sh
godot --headless --editor --import
godot --headless --script res://tools/export_city.gd
python3 tools/pixel_map.py
godot --headless --editor --import
godot --headless --script res://tests/pixel_camera.gd
```

With a display, run `godot --rendering-driver opengl3 --script res://tools/map_preview.gd` for the city and all four zoom levels. Compare pins and labels against streets after every map edit.

## Project structure

| File | Responsibility |
| --- | --- |
| `game/main.gd` | The phone: home screen, status bar, app navigation and deep links, banners and celebrations. It shows the state; the rules live in the job classes. |
| `game/phone/` | The home screen and the apps: Maps (and its job sheet), Messages, Real Estate, Stash, Calendar and Settings. |
| `game/map_board.gd` | The map in Maps: the drawing, the camera, names, a pin button for each place and edge arrows. |
| `game/skin.gd`, `assets/` | Shared controls, icons and the two OFL font families. |
| `game/jobs/` | The job system: an abstract `Job` with one subclass per kind (meeting, pickup, sale, steal, attack, den work, buy), plus `Requirement` gates and `AssetDef` tools. |
| `game/inventory/` | `ItemDef` and `PerkDef` data types, `Inventory` (blocks, stack limits, reservations, perk and den bonuses) and `InventoryGrid`, which draws the grid. |
| `game/core/` | `GameState` (save version 2 and the version 1 migration), `SaveStore` (two checksummed slots), `JobRunner`, `JobBoard`, `Catalog`, `Ledger` and the `GameEvents` signals. |
| `game/world/` | `PixelCityView` draws the city, water, boats and locked districts. `CityGenerator` clips district outlines to land. `MapCamera` keeps pins and labels aligned to the zoom grid. |
| `game/events/`, `game/messages/` | `EventDef` and `EventCalendar` for time-limited events; `ContactDef`, `MessageDef` and `Messenger` for texts. |
| `data/` | Jobs, gates, tools, items, perks, contacts, texts and events as `.tres` files, and `city/miami.tres`, the hand-placed outline of the city. |
| `tools/` | `starter_content.gd` and `miami_city.gd` rewrite the data files; `map_preview.gd` and `phone_preview.gd` render previews to `build/previews/`. |

Every job pays rep, and the level comes from rep (`GameState.LEVELS`). Starting a job pays its cost and saves a contract with an absolute due time and the deal as quoted, so later balance changes never alter it. Street jobs also save the seed that decides their outcome. Collecting pays the contract and removes it in a single saved revision, so it pays exactly once. Changing the device clock can change when a local timer becomes ready.

Each confirmed action writes a checksummed snapshot into the older slot. The previous slot stays available for recovery after a damaged write. A failed save rolls the action back, so only a successful save changes the visible balance. Competing button events carry the expected revision. The app reads the newest valid snapshot on restart, and saves from the first playable open with their running job intact.

## Checks

```sh
godot --headless --editor --import
godot --headless --script res://tests/street_loop.gd
godot --headless --script res://tests/job_system.gd
godot --headless --script res://tests/mission_loop.gd
godot --headless --script res://tests/live_ops.gd
```

Seven optional mission chains open from levels 2 through 10. Three chains unlock recurring orders. The mission suite plays the chains and checks phone navigation, property and vehicle requirements, mixed orders, and reopening active contracts at a moved pin. [Mission placement](docs/mission-placement.md)

The next mission design adds delivery choices, inventory-based setup and decisions during a running job. [Interaction plan](docs/mission-interactions.md)

`job_system.gd` plays every kind of job headless: the tutorial, pickups that cost cash, sales, street jobs with frozen odds, den work, garages and vehicles, saving, and opening a version 1 save mid-pickup. It also checks the block inventory: stacking, a full grid, space held for running jobs, perk points, perks and den bonuses. `live_ops.gd` checks events and texts on fixed clocks: when each event runs, what it boosts, that a started job keeps its deal, and that each text arrives once. `street_loop.gd` plays the phone with its real buttons and pins: the tutorial, Messages links, Maps to Real Estate and back, Stash, Calendar and Settings, and a progressed save's job sheet at 320 × 568, 360 × 640 and 390 × 780. It also checks restarts, damaged-save recovery, opening a first-playable save and unreadable saves. The Android smoke test requires an installed debug APK, adb and Pillow.

## Credits

The phone pairs pixel-art pictures with sharp text. Screens are laid out about 360 units wide and scaled by a whole number on each phone (2x at 720 px wide, 3x at 1080, 4x at 1440), so pixel art stays square and text is drawn at full resolution. Pictures are drawn at 2 units per art pixel: `tools/pixel_scenes.py` draws the home wallpaper (with Halloween, winter holiday and Fourth of July versions and swaying palms), the app tiles (pixel data in `tools/app_icons.py`), the contact portraits (`tools/portraits.py`) and a sunset scene for each property, and `tools/pixel_art.py` draws the small icons. The map is hand-tiled pixel art: `tools/pixel_map.py` lays out hand-drawn tiles and sprites (water, shore, streets, bridges, a building set for each kind of neighbourhood, parks, beaches, the port, boats) on the real geography from `data/city/miami.tres`, and writes `assets/map/`. Run `godot --headless --script res://tools/export_city.gd` first. Titles use Barlow Condensed and body text DM Sans, both under the SIL Open Font License (notices in `assets/fonts/`). Numbers and small labels use Miami Pixel, a 5 x 7 pixel font drawn for the game by `tools/pixel_font.py`. Place, street and water names are real Miami geography; every business and person is invented. Godot uses the MIT licence. The in-game credits include its licence and bundled third-party notices.
