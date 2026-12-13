class_name ItemDef
extends Resource
## Something you carry. It fills blocks of your inventory grid, and up to
## `stack` of it share one block before it needs another.

@export var id := ""
@export var title := ""
@export var plural := ""
## Fallback glyph for items without a sprite.
@export var icon := "bag"
@export var sprite: Texture2D
## Separately drawn for quote rows and other small spaces.
@export var small_sprite: Texture2D
## How many share one block. Perks and dens can raise it.
@export var stack := 1
