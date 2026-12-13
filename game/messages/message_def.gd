class_name MessageDef
extends Resource
## A scripted text from a contact: a tutorial step, a tip or an introduction.
## It arrives once, when its trigger is met, in the same save as the change
## that caused it.

enum Trigger { START, FLAG, LEVEL, JOB_START }

@export var id := ""
@export var contact := ""
@export_multiline var text := ""
@export var trigger: Trigger = Trigger.START
@export var flag := ""
@export var level := 1
## JOB_START: the text arrives with the start of this job, on this option
## if one is named, in the same save.
@export var job := ""
@export var option := ""
## Where the chip under the text goes: "maps:<place>", "maps:<place>:<job>",
## "estate:<job>", "stash" or "calendar". Empty for no chip.
@export var link := ""
@export var link_label := ""
## Order among texts that arrive together.
@export var order := 0
