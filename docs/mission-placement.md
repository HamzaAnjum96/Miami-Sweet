# Mission placement

Mission steps play through Maps, Messages, and the existing job timers. Each `MissionDef` lists its steps in order. The script uses the step's job ID to unlock the next step after collection.

Treat `place` in each job resource as the current pin. `placement_notes` records what the final map needs to communicate, including the kind of frontage, nearby landmarks, or a transport requirement. The job's `blurb` and message `pitch` describe the work to the player. In the pitch, `{place}` inserts the current pin's name.

To move a mission step, point its job at a valid `PlaceDef` on the new map. Keep the job ID and mission step order stable for existing saves. On reopening the game, a running mission contract adopts the current pin and retains the original due time, payout and assigned vehicle. Old mission messages resolve the current pin through the job ID.
