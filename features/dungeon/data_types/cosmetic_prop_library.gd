class_name CosmeticPropLibrary
extends Resource
## The cosmetic props a recipe may use (`data/dungeon/props/prop_library.tres`). An explicit list, not a directory scan
## (a web export cannot list `res://`). Props never change a room's plan or what a save stores, so this list has no
## version: adding a prop only changes what a room looks like.

@export var props: Array[CosmeticProp] = []
