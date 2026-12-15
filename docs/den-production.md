# Den production

Buy a den and open its Maps pin to pack sugar or cook syrup. Install a Drinks Station for milkshakes or a Confectionery Bench for peanut brittle. Fitting either station costs $180 and takes 45 seconds. Switching to another station replaces the current equipment. An idle fitted den can buy a $360 upgrade to double its specialised recipes' inputs and outputs.

The Drinks Station reveals Moo Meadow Dairy's milk pickup. The Confectionery Bench reveals Kernell Nut Co.'s peanut pickup. Both recipes use syrup. Stack Shack buys milkshakes, and Glaze Catering Supply buys peanut brittle. The recipe and equipment prices are prototype values.

A buyer's shortcut opens a producer, the station setup, or a den listing. It can reopen a matching installation or property closing already underway. A new setup prefers an idle property with no station installed. Replacing a station also replaces its batch upgrade, as shown in the switch quote.

When stock already on the way covers a shortfall, the shortcut opens the earliest matching job. The buyer stays a tap away through Back after collection.

An owned den’s Real Estate card shows its installed station, batch size and current work. Open Maps from an idle den or view the exact job ticket while it is running or ready. Back returns to the property card.

## Resources and saves

- `data/recipes/` holds `ProcessJob` templates. Each template can declare ingredient and product bundles, a station, and legal ingredients to discover. `ProductionCatalog` offers the applicable templates at each owned den. The older single-input job resources continue to load.
- Equipment and recipe jobs reserve the den until collected. Two owned dens can run at the same time. Ingredient payment and space for the expected output are checked at acceptance. Accepted inputs, quantities and timers survive a restart.
- Equipment collection writes the new station and number of batches to the owning asset through `ActionContract.Kind.DEN_CONFIGURATION`. Failed saves restore the paid contract and previous equipment. Earlier saves open with unequipped dens.
- One brick packs or unpacks into exactly 20 baggies. Both repeatable conversions take 20 seconds and award no reputation.

The existing job system tests cover equipment purchases and rollback, simultaneous kitchens, legal supply, reversible packing, batch size, recipe sales and reload.
