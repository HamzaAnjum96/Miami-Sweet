# Location-scoped action engine

## Starting and collecting

Each activity is a `Job` with a stable ID, a display `place`, a physical `work_site(state)` and an `ActionContract.Kind`. Most jobs work at their display place. Den work resolves to the owned property. A started action keeps its `site` and absolute `due` time even if its display pin moves. `JobBoard` shows ready actions first, followed by running actions and current offers.

`JobRunner.start` checks the quote revision, current terms, requirements, site, compatible vehicle, inputs and space for incoming stock. It debits the inputs and saves the action together. There is one active action per site. Different sites can run together, including distinct owned dens. Ready results retain the site and any assigned vehicle through collection. Vehicle purchases also reserve a garage bay while their ownership papers are pending.

`JobRunner.settle` removes the action and applies the frozen rewards, ownership, reputation and target progress in the same save. Failure restores the previous in-memory snapshot. Each action spends and settles once. The two checksummed save slots retain the previous valid revision and reject a stale writer. A stale quote prompts the player to confirm the current terms.

An accepted contract also keeps its title, briefing and completion flags. Offer refreshes can change what a business offers next while active work stays visible and collectible. The Jobs drawer can open an accepted ticket whose original map pin was removed. Legacy property paperwork without an ownership record shows the original payment as a refund.

## Follow-on work

- **Opening and recovery.** The opening is meet Lio, run her sale, buy at Tide Pier, sell at Palm Arcade. Lio's sale (`lio_catch_up`) is an `ErrandJob`: a `ContactJob` kind of paid work with an empty cost, no vehicle and no property. It pays $30 a minute and stays open all game. Bigger runs at the same place (`lio_hotel_drop`, `lio_estate_run`) need only a `StreetRepRequirement`. They pay more per minute, but less than trading. Events never boost them. Every collected job sets `did:<id>`, so Lio's leads can follow repeatable work.
- **Trade.** P04 can give a `SaleJob` a `selling_scope` and `selling_rep_gain`, then use `SellingRepRequirement` on offers that need standing with that business or network. The accepted scope and award are frozen in the contract. A clean, stock-consuming sale credits that scope when collected. Street reputation comes from `state.rep`. Individual loyalty and live thresholds belong to the trade work.
- **Production.** P05 can extend `ProcessJob` with recipes and facility requirements. Define inputs and outputs in the quote and return the owned property's ID from `work_site`. Additional recipes at the same property share the same reservation.
- **Fleet.** P06 can add vehicle compatibility and assignment through the current `vehicle` requirement and the saved vehicle UID. Release follows saved collection. Purchases carry an ownership snapshot so their accepted asset and garage reservation survive a reload.

Lio's leads and texts open by street reputation and by what the player has done (`min_rep`, `done_rep` and `needs` in `data/leads`), not by level. Job level bands still order existing listings and Lio's recommendations. Trade and property eligibility use the activity's requirements. The guided opening, final reputation thresholds and rotating offers follow in their own slices.

## Existing saves

Version 4 reads versions 1 through 3. Accepted non-combat work keeps its paid inputs, due time, choice, output and vehicle. Legacy batches at the same den can all be collected. That den accepts new work after those batches settle.

Unsettled retired combat actions close on load and return their paid cash and stock. Previously settled balances, assets and progress carry forward. The migration is written with the next successful save, so reopening an earlier snapshot reapplies it to that snapshot exactly once. Retired offer links lose their action. A legacy property purchase missing both an ownership record and its catalog entry returns its original cost when collected.

The Godot suites cover mixed action types, a busy site, shared garage capacity, independent reputation scopes, stale terms and saves, legacy settlement, rollback and restart.
