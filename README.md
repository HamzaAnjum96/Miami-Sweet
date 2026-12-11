# Miami Sweet

A portrait Android game about the street trade in outlawed sugar on a fictional Miami coast. Tap places on a fixed map. Meet a contact, collect a filled sugar baggie at the pier and make your first sale at the arcade.

[Game and Android design](https://github.com/HamzaAnjum96/Miami-Sweet/blob/1e861ee53af80125d6043fe950051936ff588127/docs/street-game-design.md) · [Three phone visual targets](https://github.com/HamzaAnjum96/Miami-Sweet/blob/1e861ee53af80125d6043fe950051936ff588127/docs/visual-targets/README.md)

## Play the street-job build

Open `project.godot` in **Godot 4.7.2 Standard** and press F6 on the main scene or F5 on the project. It runs offline. A tap on any map marker opens its activity. **Inventory** shows stock and the latest receipt.

The first sale earns $45. Afterwards, meetings, pickups, sales, drops and rival jobs are repeatable. A pickup earns two baggies. A rival job earns a brick. Sales consume a baggie and drops consume a brick. One job can be active at a time. Check the quoted time, payout and stock change before starting. Open its marker when it is ready to claim. All payout figures and job durations in this build are prototype values.

## Android

The **Android playable** pull-request workflow exports a signed **debug APK** for arm64 and x86_64. Open the workflow run and download **Miami-Sweet-Android**. Extract the APK and install it on your Android test device. The same workflow installs that APK on an API 35 emulator, plays the tutorial using touch events, stops the app during a pickup, then reopens it and verifies the reward. Phone screenshots are a separate run artifact.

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
| `game/jobs.gd` | Activity definitions, items, tutorial text, level thresholds and payout/duration curves. |
| `game/progress.gd` | Tutorial transitions, stock reservations, frozen job quotes, settlement and two alternating save snapshots. |
| `game/map_board.gd` | Original fixed map and five labelled, selectable points. |
| `game/main.gd` | Phone layout, job and inventory views, remaining time and action receipts. |
| `game/skin.gd`, `assets/` | Shared controls, original coastline and icons, and the two OFL font families. |
| `game/jobs/` | The next job system: an abstract `Job` with one subclass per kind (meeting, pickup, sale, steal, attack, den work, buy), plus `Requirement` gates and `AssetDef` tools. Not yet wired into the screens. |
| `game/core/` | `GameState` (save version 2 and the version 1 migration), `JobRunner`, `JobBoard`, `Catalog`, `Ledger` and the `GameEvents` signals. |
| `game/world/` | The vector city: `CityData` and its districts, places and causeways, `CityGenerator`, `CityMapView`, `PinLayer` and `MapCamera`. |
| `data/` | Jobs, gates and tools as `.tres` files, and `city/marea.tres`, the hand-placed outline of the city. |
| `tools/` | `starter_content.gd` and `marea_city.gd` rewrite the data files; `map_preview.gd` renders the map to `build/previews/`. |

A completed tutorial or repeatable job adds one to the job counter. The current level changes at 3, 7, 12 and 20 completed jobs. Tier changes apply to the next quote. Jobs store an absolute due time, the tier and their quoted reward. Starting reserves required stock. Claiming credits the reward and clears the same active job in a single saved revision. Changing the device clock can change when a local timer becomes ready.

Each confirmed action writes a checksummed snapshot into the older slot. The previous slot stays available for recovery after a damaged write. Only a successful save updates the visible balance. Competing button events carry the expected revision. The app reads the newest valid snapshot on restart.

## Checks

```sh
godot --headless --editor --import
godot --headless --script res://tests/street_loop.gd
godot --headless --script res://tests/job_system.gd
```

`job_system.gd` plays every kind of job headless: the tutorial, pickups that cost cash, sales, street jobs with frozen odds, den work, garages and vehicles, saving, and opening a version 1 save mid-pickup. The street-loop suite exercises the normal UI actions, tutorial order, all five activities, level increases, stock limits, saved timers, duplicate claims, damaged-save recovery and phone-width layouts. The Android smoke test requires an installed debug APK, adb and Pillow.

## Credits

The coastal illustration was generated for Miami Sweet and is shared with its visual targets. The marker and stock icons were drawn for the game. Godot uses the MIT licence. The in-game credits include its licence and bundled third-party notices. Barlow Condensed and DM Sans are supplied under the SIL Open Font License. Their notices are included in `assets/fonts/`.
