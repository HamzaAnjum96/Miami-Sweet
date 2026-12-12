# Mission placement

Mission steps play through Maps, Messages, and the existing job timers. Each `MissionDef` lists its steps in order. The script uses the step's job ID to unlock the next step after collection.

Treat `place` in each job resource as the current pin. `placement_notes` records what the final map needs to communicate, including the kind of frontage, nearby landmarks, or a transport requirement. The job's `blurb` and message `pitch` describe the work to the player. In the pitch, `{place}` inserts the current pin's name.

To move a mission step, point its job at a valid `PlaceDef` on the new map. Keep the job ID and mission step order stable for existing saves. On reopening the game, a running mission contract adopts the current pin and retains the original due time, payout and assigned vehicle. Old mission messages resolve the current pin through the job ID.

## Provisional stops

### The Sample Run · Level 2

| Job | Temporary pin | Placement intent |
| --- | --- | --- |
| [Meet Rosa for the tasting](../data/jobs/sample_brief.tres) | `night_window` | Little Havana or another walkable mainland neighbourhood. Use a small bakery counter or café with a street-facing entrance. Keep it a short trip from the market. |
| [Pick up the samples](../data/jobs/sample_stock.tres) | `tide_pier` | A compact market supplier or a bakery's back counter on the mainland. Give the pickup its own recognizable door or awning near the tasting venue. |
| [Deliver the market samples](../data/jobs/sample_tasting.tres) | `palm_arcade` | A covered market hall or neighbourhood plaza with a vendor entrance, room for stalls and a clear landmark visible at overview zoom. |

### A Regular Account · Level 3

| Job | Temporary pin | Placement intent |
| --- | --- | --- |
| [Buy the taffy samples](../data/jobs/account_pickup.tres) | `tide_pier` | A confectionery wholesaler, shopfront or small dispatch counter on the mainland. It should be recognizable as a supplier on the route into a business district. |
| [Deliver the trial order](../data/jobs/account_trial.tres) | `halo_lobby` | A mid-rise office or business tower in Brickell or Downtown. Use a service entrance or an obvious lobby. Keep the sign-off and recurring order at this office. |
| [Confirm the weekly account](../data/jobs/account_signoff.tres) | `halo_lobby` | Reception at the same office as the trial delivery and restock. If there is a separate service door, use both entrances on one block. |
| [Restock the office counter](../data/jobs/office_restock.tres) | `halo_lobby` | The same office as the trial and sign-off. Give regular deliveries a clear curb or desk waypoint. |

### Across the Bay · Level 5

| Job | Temporary pin | Placement intent |
| --- | --- | --- |
| [Reserve the club order](../data/jobs/bay_brief.tres) | `marco_wharf` | Freight desk or small warehouse office on the mainland side of the bay. Leave space for a distinct lorry bay and keep it reachable before the player buys a car. |
| [Load the club order](../data/jobs/bay_loading.tres) | `marco_wharf` | Loading bay at the same dispatch complex as the booking. A visible service road, curb cut or freight canopy should make the pickup point easy to recognise. |
| [Deliver the club order](../data/jobs/bay_delivery.tres) | `club_azul` | Nightclub or entertainment venue on the beach side of a vehicle crossing. Choose a pin near its service entrance with a clear path back to the mainland bridge. |

The Sample Run grants one box of samples. A finished sample pickup stays finished if the box is sold elsewhere. Buy replacement stock through the regular pickup. The Regular Account unlocks a repeatable taffy order. Across the Bay uses the existing car and garage rules.

## Later missions

### The Prep Room · Level 4

| Job | Temporary pin | Placement intent |
| --- | --- | --- |
| [Buy the market brick](../data/jobs/prep_brick.tres) | `marco_wharf` | A wholesale counter or loading alcove on the mainland with a clear supplier sign. It should be easy to find from the first den. |
| [Prepare the market batch](../data/jobs/prep_split.tres) | `stash_flat` | The physical work belongs to the Stash Flat's production room. Its selectable pin can move, but keep the Stash Flat asset assigned so its room is reserved. |
| [Fill the vendor's bulk order](../data/jobs/prep_bulk.tres) | `palm_arcade` | A covered market with a clear delivery entrance. A stall canopy or service lane should distinguish this stop from regular street sales. |

### The Hotel Round · Level 7

| Job | Temporary pin | Placement intent |
| --- | --- | --- |
| [Take the two-stop order](../data/jobs/round_brief.tres) | `club_azul` | The same recognisable beach-club complex used by Across the Bay. Set this at its public-facing entrance so it contrasts with the delivery bay. |
| [Deliver the club taffy](../data/jobs/round_club.tres) | `club_azul` | Service entrance at the same venue as the briefing. Use a short road approach on the beach side of a car crossing. |
| [Fill the hotel welcome trays](../data/jobs/round_hotel.tres) | `hotel_mirage` | A Mid-Beach or comparable large hotel on a distinct northern beach block. Mark its porte-cochère or loading entrance. Connect it to the club by a drivable coastal route. |
| [Refill the welcome trays](../data/jobs/hotel_refill.tres) | `hotel_mirage` | Use the same hotel receiving desk and vehicle access as the original welcome tray delivery. |

### Port Contract · Level 8

| Job | Temporary pin | Placement intent |
| --- | --- | --- |
| [Book a freight window](../data/jobs/freight_brief.tres) | `marco_wharf` | A freight office near the port with a distinctive gate or canopy, separate from public waterfront commerce. |
| [Load two wholesale bricks](../data/jobs/freight_load.tres) | `marco_wharf` | A recognisable loading bay in the same freight complex as the office. Provide van access. Keep pavement and service roads distinct from the quayside. |
| [Deliver the wholesale bricks](../data/jobs/freight_delivery.tres) | `body_shop` | A mainland wholesale kitchen or warehouse distinct from the pick-up yard. Use a broad service lane and an obvious freight receiver. |

### The Big Table · Level 10

| Job | Temporary pin | Placement intent |
| --- | --- | --- |
| [Plan the market showcase](../data/jobs/table_brief.tres) | `starling_estate` | An event terrace or civic market plaza with a recognisable canopy or stage. It should feel like a culmination and work at any time of year. |
| [Buy the showcase taffy](../data/jobs/table_taffy.tres) | `tide_pier` | A bulk confectionery shop or a dispatch kiosk with a clear awning and a road toward the event plaza. |
| [Deliver the showcase order](../data/jobs/table_showcase.tres) | `starling_estate` | A vendor drop-off at the showcase venue, either on its service edge or the same pin as the opening briefing. |
| [Restock the market assortment](../data/jobs/market_assortment.tres) | `starling_estate` | Keep the recurring order at the showcase vendor entrance so the return visit feels familiar. |

The Hotel Round requires the final Across the Bay delivery. The Big Table requires the final Hotel Round and Port Contract deliveries. Both the hotel and market unlock recurring mixed orders. The market story is available year-round.

The Prep Room job's `den_asset` links the room to the Stash Flat by asset ID. Its `place` is the temporary selection pin. Moving that pin leaves room reservations at the owned property.
