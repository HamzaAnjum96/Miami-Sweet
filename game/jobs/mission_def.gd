class_name MissionDef
extends Resource
## An ordered story played through the normal job board and contract timers.
## Job IDs identify progress. The job resources supply the current map locations.

@export var id := ""
@export var title := ""
@export var steps: PackedStringArray
## Optional regular work unlocked by finishing the story.
@export var follow_up := ""


func step_index(job_id: String) -> int:
	return steps.size() if job_id == follow_up and not follow_up.is_empty() else steps.find(job_id)
