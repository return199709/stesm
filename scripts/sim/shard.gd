extends RefCounted
## A light shard (光屑) dropped by a dead enemy. It only flies home once a beam
## touches it, and fades after SHARD_LIFETIME seconds if no beam does.

var pos: Vector2
var age := 0.0
var flying := false
var done := false
var spin := 0.0
