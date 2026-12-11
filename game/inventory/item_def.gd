class_name ItemDef
extends Resource
## Something you carry. It fills blocks of your inventory grid, and up to
## `stack` of it share one block before it needs another.

@export var id := ""
@export var title := ""
@export var plural := ""
## Icon key in skin.gd's ICONS.
@export var icon := "bag"
## How many share one block. Perks and dens can raise it.
@export var stack := 1
