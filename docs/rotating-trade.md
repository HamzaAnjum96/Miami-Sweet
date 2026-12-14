# Rotating trade prototype

## Offers

`data/trade/` holds one `TradeLocation` per configured map ID. Its offer templates use the existing `SaleJob` and `PickupJob` resources. Each location gets one offer per clock window. Its ID includes the place, window start and template ID, so reopening a window recreates the same offer. The prototype uses ten-minute windows.

`TradeMarket.offer_at` serves the current quote to `JobBoard`. `JobRunner.start` rechecks it at acceptance, debits the bundle and records the claimed window in the same save. A failed save restores the window and inputs. The accepted action holds its location through settlement and keeps the agreed payout through expiry. Each location stores one claim timestamp, which also prevents a clock rollback from reopening an older used window.

The Maps drawer shows the offer deadline before acceptance and keeps the terms above the greeting. The ready ticket uses the existing collection flow. A public visit can open a greeting even when its trade is locked or the current order has been used. Pins indicate eligibility and district labels identify geography.

## Reputation, supply and upgrades

- A completed stock sale credits `selling_scope` and the buyer's `customer_loyalty` separately. Unconfigured sales use the place ID for both. Members of `hotel_group` share selling reputation and retain separate offers, reservations and loyalty.
- A legal supplier can use `unlock_ingredient` to show purchases once a qualified buyer order reveals its ingredient. Production can use the same `ingredient:<item>` flag when a recipe becomes relevant. When an order needs stock, Maps can link to a current rotating pickup alongside regular sources. Following the link leaves stock and cash untouched.
- `route_upgrade_costs` lists consecutive upgrades from the authored lot size. Marco's Wharf tests $240 for twice the stock and $650 for triple stock, each ready in 45 seconds. The player pays when dispatch begins and collects the capacity when it is ready. That saved action holds the site and leaves the market's window claim intact.
- `GameState.trade_capacity[place]` scales future stock quantities and order totals at that location. It defaults to one. The collected upgrade stores the new capacity in the same save as the result. The unit price stays the same.

## Integration

Violet Yard and Marco's Wharf run on the current map alongside the existing offers. The new hotel and dairy profiles load when their matching POIs are present. Hotel Mirage's existing orders seed `hotel_group` reputation. `boutique_hotel` has its own scope. Expanded map content and final balancing follow their existing tasks.

The prototype uses P01's accepted-action engine and adds trade fields to save version 4. Earlier saves start with empty trade claims, loyalty and route capacities.

Run `godot --headless --script res://tests/trade_market.gd` after import to check expiry, stale taps, rollback, restart, independent networks, legal supply, concurrent locations, route purchases and the Maps drawer.
