# Miami Sweet

A portrait Android game about the street trade in outlawed sugar in Marea, a fictional Miami. Drag and pinch a city of streets and blocks, tap places to take jobs, and grow from a few baggies to bricks, dens, garages and vehicles.

[Game and Android design](https://github.com/HamzaAnjum96/Miami-Sweet/blob/1e861ee53af80125d6043fe950051936ff588127/docs/street-game-design.md) · [Three phone visual targets](https://github.com/HamzaAnjum96/Miami-Sweet/blob/1e861ee53af80125d6043fe950051936ff588127/docs/visual-targets/README.md)

## Play the street-job build

Open `project.godot` in **Godot 4.7.2 Standard** and press F6 on the main scene or F5 on the project. It runs offline. Drag the map to move around and pinch (or use the mouse wheel) to zoom. A tap on a pin opens that place's jobs on the card below the map. **Inventory** shows stock, owned tools, running jobs and the latest receipt.

The tutorial is three instant steps: meet Lio at the Night Window, pick up the baggie he fronts you at Tide Pier, and sell it at Palm Arcade for $45. Then pickups cost cash: three baggies for $30 at the pier, sold for $20 each at the arcade. Every job pays rep, and new jobs and districts open as your level rises; the next level's jobs show as locked pins. One street job runs at a time, dens run their own jobs, and a vehicle is busy while a job uses it. Collect a finished job from its pin. All prices, times and rep are prototype values in `data/jobs`.

What you carry fills a grid of blocks, 5 wide and 5 rows to start: 3 baggies share a block and a brick fills one. A job reserves the blocks its reward needs when it starts, so it won't start without room, and selling always works. Every level after the first gives a perk point. Perks add rows (Deep Pockets) or pack items tighter (Tight Packing, Brick Strap), and dens add stash rows, with the bigger dens packing tighter too. The Inventory tab shows the grid, the blocks held for running jobs, and the perks.

## Android

The **Android playable** pull-request workflow exports a signed **debug APK** for arm64 and x86_64. Open the workflow run and download **Miami-Sweet-Android**. Extract the APK and install it on your Android test device. The same workflow installs that APK on an API 35 emulator, plays the tutorial using touch events, starts a paid pickup, stops the app, reopens it and collects, taps a map pin to start a sale, and drags the map. Phone screenshots are a separate run artifact.

The debug signing key is generated for each run. For testing updates that retain local progress, use a consistent local debug keystore. The game saves on the device. Removing the app may remove the save.

To export locally, install the matching Godot Android templates, configure OpenJDK 17 and the Android SDK in Godot, and prepare a debug keystore. From the project directory run:

```sh
mkdir -p build
godot --headless --editor --import
godot --headless --export-debug Android build/Miami-Sweet.apk
```

## Project structure

| File | Responsibility |
| --- | --- |
| `game/main.gd` | Phone layout, the job card for the selected place, inventory, countdowns and receipts. It shows the state; the rules live in the job classes. |
| `game/map_board.gd` | The city map on the main screen: the drawing, the camera and a pin button for each place. |
| `game/skin.gd`, `assets/` | Shared controls, icons and the two OFL font families. |
| `game/jobs/` | The job system: an abstract `Job` with one subclass per kind (meeting, pickup, sale, steal, attack, den work, buy), plus `Requirement` gates and `AssetDef` tools. |
| `game/inventory/` | `ItemDef` and `PerkDef` data types, `Inventory` (blocks, stack limits, reservations, perk and den bonuses) and `InventoryGrid`, which draws the grid. |
| `game/core/` | `GameState` (save version 2 and the version 1 migration), `SaveStore` (two checksummed slots), `JobRunner`, `JobBoard`, `Catalog`, `Ledger` and the `GameEvents` signals. |
| `game/world/` | The vector city: `CityData` and its districts, places and causeways, `CityGenerator`, `CityMapView`, `MapCamera`, `PinButton` and `PinLayer`. |
| `data/` | Jobs, gates, tools, items and perks as `.tres` files, and `city/marea.tres`, the hand-placed outline of the city. |
| `tools/` | `starter_content.gd` and `marea_city.gd` rewrite the data files; `map_preview.gd` renders the map to `build/previews/`. |

Every job pays rep, and the level comes from rep (`GameState.LEVELS`). Starting a job pays its cost and saves a contract with an absolute due time and the deal as quoted, so later balance changes never alter it. Street jobs also save the seed that decides their outcome. Collecting pays the contract and removes it in a single saved revision, so it pays exactly once. Changing the device clock can change when a local timer becomes ready.

Each confirmed action writes a checksummed snapshot into the older slot. The previous slot stays available for recovery after a damaged write. A failed save rolls the action back, so only a successful save changes the visible balance. Competing button events carry the expected revision. The app reads the newest valid snapshot on restart, and saves from the first playable open with their running job intact.

## Checks

```sh
godot --headless --editor --import
godot --headless --script res://tests/street_loop.gd
godot --headless --script res://tests/job_system.gd
```

`job_system.gd` plays every kind of job headless: the tutorial, pickups that cost cash, sales, street jobs with frozen odds, den work, garages and vehicles, saving, and opening a version 1 save mid-pickup. It also checks the block inventory: stacking, a full grid, space held for running jobs, perk points, perks and den bonuses. `street_loop.gd` plays the main screen with its real buttons and pins, and checks restarts, damaged-save recovery, opening a first-playable save, unreadable saves and phone-width layouts. The Android smoke test requires an installed debug APK, adb and Pillow.

## Credits

The city map is drawn in code from `data/city/marea.tres`. The earlier coastal illustration, `assets/bay.webp`, was generated for Miami Sweet and is shared with its visual targets; the game no longer shows it. The marker and stock icons were drawn for the game. Godot uses the MIT licence. The in-game credits include its licence and bundled third-party notices. Barlow Condensed and DM Sans are supplied under the SIL Open Font License. Their notices are included in `assets/fonts/`.
