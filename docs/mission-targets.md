# Mission targets

Targets give players a goal while they trade. Every target at the player's level is tracked at the same time. Stock goes into one Stash and any open supplier, buyer or den can contribute to a matching target.

## Trading and progression

- A new player can take paid work from Lio and buy baggies before making a sale. The free sample and the one-time arcade offer are available separately. The arcade accepts a baggie from any source.
- Each trade uses its advertised stock, cash, time and equipment. Targets use no job slots and reserve no stock. Normal trades and one-time offers are available according to level, equipment and the usual job capacity.
- A stock target reads the amount currently in Stash. Sales count when payment is collected. Production counts when its output is collected from a den. One trade can advance every matching target at the current level. Partial deliveries from different buyers add up.
- Stash has a Targets view with progress for each sweet, a completion marker and the cash bonus. Completion and its bonus are saved with the action that earned them.

## Initial targets

Quantities and cash bonuses are playtest values.

| Level | Target | Objective | Bonus |
| ---: | --- | --- | ---: |
| 1 | Stock the Shelves | Hold 6 baggies at once | $25 |
| 3 | Taffy Trade | Sell 6 taffy packs | $45 |
| 4 | The Prep Room | Produce 20 baggies in any den | $60 |
| 5 | Baggie Business | Sell 18 baggies | $75 |
| 7 | Mixed Orders | Sell 12 baggies and 6 taffy packs | $100 |
| 8 | Wholesale Trade | Sell 3 bricks | $120 |
| 10 | The Big Table | Sell 24 baggies and 12 taffy packs | $150 |

Sales and production start counting as soon as a target is available. A trade that reaches its level counts as well. A completed stock target stays complete as the player spends the goods.

## Persistence and map

Keep the existing job IDs, timed quotes and isometric map pins. The old mission resources supply target IDs. Version 3 saves store progress by target and item. A finished version 2 chain carries over as a completed target, with its original payout. An unfinished chain opens into the available citywide targets while its running jobs can still be collected.

Hotel offers, the market display and freight rerouting can give individual jobs different terms. Any qualifying transaction still contributes to the same targets. [Interaction design](mission-interactions.md)

## Playtest checks

- Earn enough for two pickups before the first sale and hold both batches. Sell at the buyer of your choice.
- Use stock from different sources and collect sales at different places. Check that two eligible targets advance together and each pays just once.
- Restart mid-trade and after completion. Recover from a failed save without losing stock or duplicating a bonus. Open a version 2 save with both completed and running work.
- Check progress and navigation in Stash at 320 × 568 and use the isometric map to reach the normal offers.

The Android workflow also collects ready trades from populated test saves on a disposable emulator. The stockpile case starts from wages and two sources without a sale. The sales case reopens the app between collecting at Palm Arcade and Tide Pier, then checks the shared target bonuses and opens Stash targets for screenshots. [Android workflow](../.github/workflows/android.yml)
