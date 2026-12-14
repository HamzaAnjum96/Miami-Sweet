class_name LeadDef
extends Resource
## One of Lio's leads: where she points the player next. The guide follows
## the first lead, in order, that has opened and isn't finished, and Lio texts
## it once when it becomes the lead. Leads live in data/leads.

@export var id := ""
@export var order := 0
## This lead can highlight its current stop on the map during the opening.
@export var opening := false
## The short line for the home screen and Maps. {place} is the current step's
## place and {job} its job title.
@export var title := ""
## Lio's text when this becomes the lead. {place} as in the title.
@export_multiline var text := ""
## Where a lead without jobs points: "maps:<place>", "maps:<place>:<job>",
## "estate:<job>", "stash" or "calendar".
@export var link := ""
@export var link_label := ""
## A chain of jobs: the lead points at the first one not yet done and
## finishes when they all are. Repeatable work counts once it's been done.
@export var jobs: Array[String] = []
## Opens from this much street reputation once every condition here is met.
## An entry can list alternatives: "did:pier_pickup|stock_to_sell".
@export var min_rep := 0
@export var needs: Array[String] = []
## Finished when any of these conditions is met, the player owns this asset, has
## looked at this place in Maps, or reaches this much street reputation.
@export var done_flags: Array[String] = []
@export var done_owns := ""
@export var done_seen := ""
@export var done_rep := 0
## An older text with the same news. Its saved flag stands for this lead's, so
## a save that had it isn't told twice.
@export var replaces := ""
## Another contact already texts this news, so Lio stays quiet; the lead still
## names the next stop.
@export var quiet := false


## The flag that remembers Lio has texted this lead.
func sent_flag() -> String:
	return "msg:" + (replaces if not replaces.is_empty() else "lead:" + id)
