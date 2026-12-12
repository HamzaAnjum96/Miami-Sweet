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
