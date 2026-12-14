# Miami Sweet

A portrait Android pixel-art game about the street trade in outlawed sugar in Miami, played from an in-game phone. The map is Greater Miami condensed, from the Everglades and the Redland farms to the beaches, with real names for its neighbourhoods, water and parks; every business and person in the game is invented. Take jobs from the map, hear about new work by text, and grow from a few baggies to bricks, dens, garages and vehicles.

[Game and Android design](https://github.com/HamzaAnjum96/Miami-Sweet/blob/1e861ee53af80125d6043fe950051936ff588127/docs/street-game-design.md) · [Three phone visual targets](https://github.com/HamzaAnjum96/Miami-Sweet/blob/1e861ee53af80125d6043fe950051936ff588127/docs/visual-targets/README.md)

## Play the phone build

Open `project.godot` in **Godot 4.7.2 Standard** and press F6 on the main scene or F5 on the project. It runs offline. The phone opens on its home screen: a widget with your cash, level and next step, and six apps.

- **Maps** is the isometric city. Drag to move, pinch or use the mouse wheel to zoom, and tap a pin to open its illustrated offer drawer. The quote shows what you pay, what you get and how long it takes. A ready job opens a compact collection ticket. Tap **Details** on the ticket to review its saved terms. Blocked offers link to help, and edge arrows point to ready or suggested jobs.
- **Messages** carries the tutorial, tips and new work: when a job opens up, the contact who offers it texts you, and the chip under the text opens that pin.
- **Real Estate** sells dens and garages. Tapping a den or garage you don't own on the map opens its listing; Back returns to the map.
- **Stash** shows the block grid, perks, tools, running jobs and the last receipt. Tap **Targets** to see all available objectives and their progress.
- **Calendar** lists events on now and coming up.
- **Settings** has Reduce motion, haptics, notification banners, credits and Reset progress.

Android Back steps back through apps and returns to the home screen; the bar at the bottom also goes home.

You start with no cash and no stock. Meet Lio at the Night Window, then run her sale: carry her bag to her buyer and keep $30, with nothing of your own. That run is always there, so a player who loses everything can work their way back. Bigger runs open with street reputation and pay more, but always less than trading. Use Lio's $30 to buy three baggies at Tide Pier and sell them at Palm Arcade. Lio is your guide: she always has one lead, from the first meeting to the late game, opened by street reputation and what you've done, and texts it once with a link to the place, listing or app (`data/leads`). The home widget names it. When you finish the step she pointed at, the Maps sheet offers her next stop as its main button. The map only moves when you tap that, a link or a pin. Take any available pickup or sale from Maps. Each offer checks its own equipment, stock, cash and any configured reputation requirements. One action can run at each location, and different locations can work in parallel. Collect a finished job from its pin or the active jobs drawer. Prices, times and rep are prototype values in `data/jobs`.

What you carry fills a grid of blocks, 5 wide and 5 rows to start: 3 baggies share a block and a brick fills one. A job reserves the blocks its reward needs when it starts, so it won't start without room, and selling always works. Every level after the first gives a perk point. Perks add rows (Deep Pockets) or pack items tighter (Tight Packing, Brick Strap), and dens add stash rows, with the bigger dens packing tighter too. Stash shows the grid: held blocks are solid, blocks held for stock on its way are dashed with an arrow, and free blocks are an outline, so the states read without colour.

Time-limited events run from the clock, so they need no server: a bake sale every Saturday in a different neighbourhood, and seasonal weeks such as Valentine's, spring break, the Fourth of July, Halloween and the winter holidays. While one runs, sales pay more and jobs take less time, citywide or in its neighbourhoods. A contact texts before it starts and when it begins. A job keeps the deal it started with, even if the event ends first. Events and their texts are `.tres` files in `data/events`.

## Android

The **Android playable** workflow runs on pull requests into `main`, or on demand from the Actions tab, and exports a signed **debug APK** for arm64 and x86_64. Download **Miami-Sweet.apk** from the workflow run summary and install it on your Android test device. The same workflow installs that APK on an API 35 emulator, opens Maps from the home screen, plays the opening using touch events (meets Lio and collects her paid sale), starts a paid pickup, stops the app, reopens it and collects, taps a map pin to start a sale, drags the map, and uses Back to return to the home screen. Phone screenshots are a separate run artifact.

The game saves on the device, and removing the app removes the save, so every APK is built to install over the last one. The workflow signs it with the project's key, a base64 PKCS12 file with the alias `miamisweet`. The key and its password are kept in the `ANDROID_SIGNING_KEY` and `ANDROID_SIGNING_PASSWORD` repository secrets. The workflow then checks the certificate's SHA-256 digest. The version code is the workflow's run number, so it rises with every build. Without both secrets, as on a fork, the workflow signs with a one-off key and warns that the APK can't install over an earlier one. Neither the key nor its password ever goes in the repository.

To export locally, install the matching Godot Android templates and configure OpenJDK 17 and the Android SDK in Godot. To install over a phone's copy, sign with the project's key. Set `GODOT_ANDROID_KEYSTORE_DEBUG_PATH` to the key file, `GODOT_ANDROID_KEYSTORE_DEBUG_USER=miamisweet` and `GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD` to its password. Then raise `version/code` in `export_presets.cfg` above the installed build's. From the project directory run:

```sh
mkdir -p build
godot --headless --editor --import
godot --headless --export-debug Android build/Miami-Sweet.apk
```

## Rebuilding the map

The map is an isometric picture of the city, baked from the city data in `data/city/miami.tres` into `assets/iso/`. Every building, prop and road is drawn by one ray caster (`tools/iso/`), so gameplay buildings and set dressing look the same. The baker writes:

- `l0/`: 256 px chunks of the picture. Each holds four layers (colour, lights, sun and height) that the map's shader lights by the local time.
- `l1/` and `l2/`: the picture at a half and a quarter of the size, lit at four times of day, for zoomed-out views. The game streams them within a budget.
- `l3.png`: the whole map at 1/32, always loaded under everything else while sharper pictures stream in.
- `iso.json`: sizes, the chunk lists, each place's building and the light keyframes.

The city is drawn at 3 view pixels per map unit (`S` in `tools/iso/city.js`). Each district has a style. The old city's styles fill blocks on a grid (`city.js`), and each neighbourhood picks its buildings from a catalogue (`catalog.js`): bungalows, Mediterranean houses, mid-century homes, townhouses, garden apartments and trailer parks on side streets, and shops, gas stations, fast food, motels, big-box stores and garages along main streets. Office and condo towers are put together from parts (`towers.js`): a podium (lobby, shops or a parking podium with a pool deck), a shaft with its own outline (box, chamfered, octagonal, set back, twin, terraced, cross or offset) and skin (curtain wall, ribbon windows, balconies, fins, a grid, mixed glass or stone), and a crown (plant rooms, a lit band, steps, a spire, a glass pyramid or slope, an open frame, a helipad or a pool). Schools, churches and garages stand on whole blocks. Suburbs, estates, farms, the Everglades and mangroves lay out their own streets and fields (`greater.js`). Landmarks and the Metrorail stand at their real sites (`landmarks.js`, from `features` in the city data). Place IDs and the sites waiting for content are listed in `data/city/LOCATIONS.md`.

To rebake after editing the city data or the baker, use Godot 4.7.2 and Node 22. Run the following from the project root. The bake takes about six minutes and 3.5 GB of memory; `check.js` bakes again to compare, so allow as long again. The baked pictures are about 90 MB, so commit a rebake only when the map is ready.

```sh
godot --headless --editor --import
godot --headless --script res://tools/miami_city.gd
godot --headless --script res://tools/export_city.gd
node --max-old-space-size=7000 tools/iso/bake.js --out assets/iso
node tools/iso/pictures.js
godot --headless --editor --import
node tools/iso/check.js
godot --headless --script res://tests/map_camera.gd
```

To look at one part of the city without writing assets, run `node tools/iso/bake.js --region x,y,w,h --hour 19.3 --preview out.png`.

With a display, run `godot --rendering-driver opengl3 --script res://tools/map_preview.gd` to render the city from the overview to 2x, by day and by night. Compare pins and labels against buildings and streets after every map edit.

## Project structure

| File | Responsibility |
| --- | --- |
| `game/main.gd` | The phone: home screen, status bar, app navigation and deep links, banners and celebrations. It shows the state; the rules live in the job classes. |
| `game/phone/` | The home screen and the apps: Maps (and its job sheet), Messages, Real Estate, Stash, Calendar and Settings. |
| `game/map_board.gd` | The map in Maps: the drawing, the camera, names, a pin button for each place and edge arrows. |
| `game/skin.gd`, `assets/` | Shared controls, icons and the two OFL font families. |
| `game/jobs/` | The job system: an abstract `Job` with one subclass per kind (paid work or meeting, pickup, sale, den work, property or vehicle purchase), `JobOption` terms for jobs that offer a choice, `Requirement` gates and `AssetDef` tools. |
| `game/inventory/` | `ItemDef` and `PerkDef` data types, `Inventory` (blocks, stack limits, reservations, perk and den bonuses) and `InventoryGrid`, which draws the grid. |
| `game/core/` | `GameState` (save version 4 with earlier save migrations), `SaveStore` (two checksummed slots), `ActionContract`, `JobRunner`, `JobBoard`, `Catalog`, `Ledger` and the `GameEvents` signals. |
| `game/world/` | `IsoCityView` streams the baked chunks, lights them by the clock (`iso_city.gdshader`, with `IsoLight`). `MapCamera` zooms smoothly (pinch and wheel), projects city data into the picture and keeps pins and labels on whole pixels. `CityGenerator` clips district outlines to land. |
| `game/events/`, `game/messages/` | `EventDef` and `EventCalendar` for time-limited events; `ContactDef`, `MessageDef` and `Messenger` for texts. |
| `data/` | Jobs, gates, tools, items, perks, contacts, texts and events as `.tres` files, and `city/miami.tres`, the hand-placed outline of the city. |
| `tools/` | `starter_content.gd` and `miami_city.gd` rewrite the data files; `iso/` bakes the map; `map_preview.gd` and `phone_preview.gd` render previews to `build/previews/`. |

Activities award street reputation, which the existing level display and optional guide use. A sale can also award reputation for its business or network. Starting an action saves its type, site, costs, output and due time together. Collecting pays the contract and releases its reservations in a single saved revision. Changing the device clock can change when a local timer becomes ready. [Action engine and save migration](docs/location-actions.md)

A job can offer options: alternative terms with stable IDs, such as the welcome desk and the pool cart for the same hotel delivery. Starting checks the chosen option's live quote, stock and vehicle in the same save, and the contract keeps the option ID. Collecting it saves an `option:<job>:<option>` story flag next to the job's usual `done:` flag. A job that `follows` it, like the hotel refill, offers the matching terms. Contracts and saves from before a job had options use its first option.

Each confirmed action writes a checksummed snapshot into the older slot. The previous slot stays available for recovery after a damaged write. A failed save rolls the action back, so only a successful save changes the visible balance. Competing button events carry the expected revision. The app reads the newest valid snapshot on restart, and saves from the first playable open with their running job intact.

## Checks

```sh
godot --headless --editor --import
godot --headless --script res://tests/street_loop.gd
godot --headless --script res://tests/job_system.gd
godot --headless --script res://tests/mission_loop.gd
godot --headless --script res://tests/live_ops.gd
godot --headless --script res://tests/guide.gd
```

Seven concurrent targets open from levels 1 through 10. They track stock, sales and production across the city. The mission suite checks open trading from a new save, simultaneous target progress, bonuses, migration and opening an offer at a moved pin. It plays both Hotel Round choices with stale offers, double taps, failed saves, restarts, a moved pin and saves from before the choice existed, and compares the two offer cards on a 320 × 568 phone. [Mission targets](docs/mission-targets.md) · [Offer placement](docs/mission-placement.md)

The Hotel Round offers the first delivery choice. Inventory-based setup and decisions during a running job come next. [Interaction plan](docs/mission-interactions.md)

`job_system.gd` plays every kind of job headless: the opening, Lio's recovery runs from an empty save (paid once across a restart and slower than trading), pickups that cost cash, sales, concurrent locations, den work, garage reservations, selling reputation, saving, and opening a version 1 save mid-pickup. It also checks the block inventory: stacking, a full grid, space held for running jobs, perk points, perks and den bonuses. `live_ops.gd` checks events and texts on fixed clocks: when each event runs, what it boosts, that a started job keeps its deal, and that each text arrives once. `guide.gd` checks Lio's leads in `data/leads`: that each points somewhere real, that a save has a lead from the first launch to the late game, that each finishes on the right step, and that Lio texts each once. `street_loop.gd` plays the phone with its real buttons and pins: the opening, Messages links, Maps to Real Estate and back, Stash, Calendar and Settings, and a progressed save's job sheet at 320 × 568, 360 × 640 and 390 × 780. It also checks restarts, damaged-save recovery, opening a first-playable save and unreadable saves. The Android smoke test requires an installed debug APK, adb and Pillow.

## Credits

The phone pairs pixel-art pictures with sharp text. Screens are laid out about 360 units wide and scaled by a whole number on each phone (2x at 720 px wide, 3x at 1080, 4x at 1440), so pixel art stays square and text is drawn at full resolution. Pictures are drawn at 2 units per art pixel: `tools/pixel_scenes.py` draws the home wallpaper (with Halloween, winter holiday and Fourth of July versions and swaying palms), the app tiles (pixel data in `tools/app_icons.py`), the contact portraits (`tools/portraits.py`) and `tools/pixel_art.py` draws the small icons. The map is an isometric pixel city: `tools/iso/` lays out each neighbourhood's own mix of buildings (see Rebuilding the map), streets, parks, beaches, farms, wetland and a building for every place on the real geography from `data/city/miami.tres`, and bakes it into `assets/iso/`. `tools/iso/pictures.js` cuts the place pictures from the baked map, so they show the same buildings in the same colours: each place's lot by day for the Maps drawer, and each property in its street at the map's four times of day for Real Estate, which shows the one for the hour. All text uses Miami Pixel, a 5 x 7 font drawn for the game by `tools/pixel_font.py`, like the labels under the app tiles. Reading text is 8 units tall, and 16 with Large text; titles and figures use 16, 24 or 32, so every letter stays on the pixel grid. Place and water names are real Miami geography; the map shows no road names. Every business and person is invented. Godot uses the MIT licence. The in-game credits include its licence and bundled third-party notices.
