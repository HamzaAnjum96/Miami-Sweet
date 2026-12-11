# Miami Sweet · Street jobs and the Android design

## What the player comes back for

White sugar is outlawed along a fictional Miami coast. The player starts alone. At the Night Window, Lio has a buyer and needs someone to make a small sale. Within the opening session the player handles the stock, sees the cash arrive and chooses their next job. The long-term ambition is to spend those earnings on a business whose map marker can pay the player on a later visit.

The illustrated map is the play surface. All five places stay visible and in the same position. Selecting a point opens its job card. Its timer represents time spent on the chosen job. There is no travel or player movement. The map’s value is recognition: a returning player should remember where to get stock and where to exchange it.

## Opening and first return

| Moment | Player decision and feedback |
| --- | --- |
| Meet | The selected speech-bubble marker names Night Window. Meet Lio to learn that the first pickup is at Tide Pier. |
| Pick up | Select Tide Pier and collect one filled sugar baggie. Inventory immediately shows one. |
| Sell | Select Palm Arcade and confirm the $45 sale. The receipt shows one baggie spent and $45 earned. This completes the tutorial and the first job towards level two. |
| Choose | The player can meet again for cash, pick up stock for future sales or take a fictional rival job for a brick. The regular job card shows the time, cash and stock change before it starts. |
| Return | A level-one pier pickup takes 16 seconds. Leave the app, return when the marker is ready and tap Collect. The $45 wallet becomes $57 and two baggies appear in inventory. The receipt remains available after dismissing the job card. |

Receipt wording matters. A $12 reward and two baggies answer different questions. Show them separately, alongside the resulting account and stock balances. A player who comes back late still gets the quoted payout. One active job and one claim keep the decision about what to do next legible.

## Five places and two forms of sugar

| Place | Job | Level-one duration | Cash | Stock on completion or commitment |
| --- | --- | ---: | ---: | --- |
| Night Window | Contact meeting | 12 sec | $16 | No stock required |
| Tide Pier | Pier pickup | 16 sec | $12 | Receive two filled baggies |
| Palm Arcade | Street sale | 20 sec | $48 | Commit one baggie |
| Lantern Steps | Sugar drop | 32 sec | $95 | Commit one brick |
| Violet Yard | Rival stash | 28 sec | $22 | Receive one brick |

These are prototype values. Working with baggies enables two sales from one pickup. A brick leads to a separate, larger drop. Selecting a job with missing stock tells the player exactly which point offers it. Rival jobs resolve as fictional outcomes through the same timed interface.

## Pacing across sessions

The tutorial has three immediate actions. Regular jobs start short so the player can watch one complete on their first visit. The table applies the implemented progression curve to the same Tide Pier pickup. The level is determined by total completed jobs. Every quoted pickup still supplies two baggies.

| Level | Completed jobs to enter | Pickup time | Pickup cash |
| ---: | ---: | ---: | ---: |
| 1 | 0 | 16 sec | $12 |
| 2 | 3 | 1 min 36 sec | $60 |
| 3 | 7 | 6 min 24 sec | $240 |
| 4 | 12 | 24 min | $816 |
| 5 | 20 | 1 hr 36 min | $2,592 |

Later jobs pay more per visit. In this prototype their cash per minute declines as duration rises. A playtest should establish when the wait first makes the next purchase feel closer and when the larger number stops feeling worthwhile. Ask someone to play the tutorial without prompting, return after a timed job, explain the receipt and choose a use for their stock. Before tuning a future business price, compare it with the earnings from that actual sequence.

## From one worker to an empire

The next design milestone is one additional sweet. Its introduction should give an existing point of interest a recognisably different stock requirement or reward. The sweet’s identity, unlock level and exchange values belong to the next discussion. A player with existing white sugar should still have a reason to use it.

Business ownership then gives street earnings a purpose. A legitimate shop and an illicit sweet operation can each occupy a fixed map point. For that milestone, settle what the player spends to buy the first property, what it produces and how often it makes sense to check it. A property card should show the purchase changing ownership and later show the earnings available to collect. The opening street jobs already establish that visual language.

Rival crews and gang wars can build on the same geography. Players choose a contested point, see the stakes and later see which crew controls it. The first territorial decision should visibly affect a business or its income. Districts, war rules, costs and loss conditions need a design decision before implementation. These later milestones remain on the project backlog.

## Android architecture

Use Godot 4.7.2 Standard, typed GDScript and the Compatibility renderer for the current build. The workload is a fixed 2D illustration, five controls, panels and small integer transactions. A packaged illustration gives the project control of the coastline, works offline and avoids a billed map service. Godot’s desktop editor, matching Android templates, OpenJDK and Android SDK cover the development and export path. The game uses local storage and requests no internet permission. [Godot licence](https://godotengine.org/license/) · [Android export guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html)

| Responsibility | Design in the playable |
| --- | --- |
| Job catalogue | Stable activity IDs carry place, name, base duration, cash and signed stock deltas. A level selects integer time and payout multipliers. |
| World interaction | Normalised map coordinates anchor the same five named controls across phone widths. The selected ID determines which activity opens. |
| Player state | A versioned local record contains tutorial step, cash, baggies, bricks, completed jobs, the active quote, last receipt and revision. The level is derived from the job count. |
| Command handling | Tutorial, start and collect are separate transitions. Start checks stock and reserves inputs. The active record freezes the due time and reward so later balance changes cannot alter an accepted quote. |
| Clock and collection | Read the device’s Unix time when starting, resuming or collecting. Returning after process death works without a background service. A changed system clock can move the ready time. |
| Persistence | Write the next checksummed revision to the alternate save slot, reopen it and verify it before exposing the new balance. On load, choose the newest valid record and keep an older valid copy available for recovery. |
| Recovery and repeat taps | Stale actions have an expected revision. A successful claim credits cash and stock, records progress and clears the active quote together. A second claim sees a completed transaction. |

The job catalogue, transition service and UI can be tested independently. Keep gameplay numbers in the catalogue. A new sweet or property that changes persisted state will need a versioned migration and a test that opens a prior player’s save before enabling the new feature.

## Visual direction and delivery

The map takes its colour from warm shopfronts at dusk, plum shadows and dark turquoise water. Each destination has a different silhouette and a written label. The active point gains a ring. Job panels sit on solid dark surfaces so small text and payout amounts stay readable against dense streets. The opening action is coral and the ready-to-collect action is mint. The first inventory view uses the shape of folded baggies and wrapped bricks to distinguish stock at a glance. [Full-size visual targets](visual-targets/README.md)

The Android workflow imports the project, runs the game checks, exports a debug-signed APK, verifies the APK signature and exercises it through Android touch input. The smoke route covers the first sale, closing the application during a second job and collecting after relaunch. Device checks should also cover smaller screens, actual touch comfort and resuming from the Android launcher before any public release.

The MIT-licensed engine has no royalties. The project ships the engine and bundled font notices, with original game art and no paid map or runtime service. The present deliverable is an installable test APK. Google Play charges a separate one-time US$25 developer registration fee if that distribution route is chosen. [Godot licence](https://godotengine.org/license/) · [SIL Open Font License](https://openfontlicense.org/) · [Play Console registration](https://support.google.com/googleplay/android-developer/answer/6112435)
