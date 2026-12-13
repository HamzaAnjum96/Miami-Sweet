# Interactive missions

**Proposed first playtest** · The Hotel Round on the mission branch

The named deliveries are optional offers within the wider trading game. All qualifying sales contribute to citywide targets, including sales from buyers outside these stories. [Mission targets](mission-targets.md)

The Hotel Round offers a mixed delivery to the beach. Let the player compare two offers, decide what to commit from Stash, and set the terms of the hotel's optional refill. Both sales contribute to citywide targets according to the goods delivered.

## The Hotel Round

At level 7, Nico texts two receiving options at the same hotel. The message opens the order comparison. The current hotel pin opens the same comparison directly. Show carried and required amounts, the payout, car time, and the terms of the resulting refill.

| Order | Hand over | Payout | Car time | Recurring order |
| --- | --- | ---: | ---: | --- |
| Welcome desk | 4 baggies, 2 taffy packs | $146 | 2 min 15 sec | 3 baggies, 2 taffy packs for $115 in 2 min 20 sec |
| Pool cart | 6 baggies | $112 | 1 min 15 sec | 4 baggies for $76 in 1 min 20 sec |

These are base terms for the playtest. The welcome desk pays more and takes taffy and more car time. The pool cart keeps taffy available for other customers and turns the car around sooner. Both paths need a car. Show the result of current event pricing on each card before the player dispatches.

1. **Compare.** Open a card to see exact terms or follow the existing Stash and supplier links. Back returns to the order. Browsing preserves stock and leaves the car available.
2. **Dispatch.** Confirm the named order. That tap spends its quoted stock, reserves the car, and starts its timer as one saved action.
3. **Collect.** The receipt names the receiving spot. The contact's reply links to the resulting refill, with its own name and terms. The hotel pin and current job list show that same refill the next time the player returns.

The initial hotel POI supports both receiving spots. The map pass can identify the public desk under the entry canopy and the pool cart at the service edge with distinct artwork. The job and choice IDs carry the story. The pin supplies location. [Mission placement](mission-placement.md)

## Implementation boundaries

| Surface | Change |
| --- | --- |
| `game/jobs/` and `data/jobs/` | Give the hotel sale two typed options with stable IDs and explicit terms. Use the same car and one-time guard for both. Keep `round_hotel` and `hotel_refill` as the canonical IDs. |
| `game/core/job_runner.gd` | Validate the selected option, current story and gear gates, quoted terms, and available stock in the start command. Freeze the option ID beside the existing quote, timer and vehicle in the contract. On collection, save the completion flag, option outcome, payout and refill message in the existing transaction. |
| `game/core/game_state.gd` | Use an optional contract option ID and a saved story flag for the pool-cart outcome. Welcome desk is the default for completed Hotel Round saves and for outstanding contracts created before the option existed. Pending, unstarted Hotel Round jobs can offer both options. |
| `game/messages/` and `game/phone/` | Reuse the current job link and phone job sheet for selection. Replace the ordinary hotel recommendation with the comparison prompt. Render one completion message with the selected refill. Missing items and gear link to the same supply and vehicle screens used by current jobs. |

The jobs carry the choice as `JobOption` resources. `round_hotel` and `hotel_refill` each list `welcome_desk` and `pool_cart`. Collecting the delivery saves `option:round_hotel:<id>` beside `done:round_hotel`, and the refill `follows` that flag. Each reply is keyed to one of the flags.

The selected option's live quote is authoritative at dispatch. If an event changes an amount or duration while open, refresh the card and require the player to confirm the new terms. An active order settles its saved terms and its option outcome even after the resource changes. A failed save restores stock, car and progress together.

On a 320 × 568 phone, stack the two offers with readable quantities, time, and the refill consequence. Give the active choice a text label and keep its confirmation in reach. Pending selection can be reached from Messages or Maps after Back, app close, or a move of the provisional pin.

## Next mission mechanics

| Mission | Player interaction | Consequence |
| --- | --- | --- |
| The Big Table | Fill four trays from Stash with a tap-to-place control. A sugar tray costs 3 baggies and a taffy tray costs 2 packs. Use at least one of each. Show stock left after each edit and allow removing a tray before confirming. | Try $65 per tray with a $30 bonus for two of each. An uneven mix saves one stock type for other orders. Reserve the chosen assortment only at dispatch. |
| Port Contract | At the first delivery's original arrival time, a bay closure changes the job to **Needs reply**. Choose to hold for the booked window or send the loaded van to the alternate receiver. Surface the reply in Messages, Maps and the running jobs list. | Test 90 seconds and $420 for the booked bay against 30 seconds and $375 for the alternate receiver. The choice keeps the existing contract and van, sets the new destination and time, and resumes when the player responds. |

The Big Table uses the same stock preview and commit boundary as the hotel. Port Contract comes after it because a response has to change an already-running contract. A pending freight response survives app close and leaves both offers available. The booked bay takes the existing cargo with no added cash or equipment requirement. The map team can place both receivers after the port layout settles.

## Acceptance checks for the first playtest

- Start with 6 baggies and zero taffy. The player can compare both hotel cards, open the exact taffy source, return, and dispatch the pool-cart order. Stock deduction, car reservation, timer, $112 base payout and the recurring order match the selected terms.
- Play the welcome-desk option with both items. Confirm its $146 base payout, mixed refill and exact progress for the goods sold across all matching targets.
- Tap twice, simulate a failed save, and flip an event between preview and dispatch. A successful dispatch consumes stock once. A rejected dispatch leaves stock, car and the order available. A completed delivery pays once.
- Reopen a save before choice, while a choice is running, and after collection. Open an older active or completed hotel save. Move the hotel pin during an active order. Both the old message and the contract lead to the current pin with the original timer, terms and refill outcome.
- Walk both options on a compact phone. The player can explain what the faster option gives up and find the refill they earned from the receipt or the reply.
