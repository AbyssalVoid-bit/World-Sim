class_name RngStreams
extends RefCounted
## Deterministic seed derivation helpers. Each simulation system uses its own
## named RandomNumberGenerator stream so that one system's draws never change
## the sequence used by another.

const STREAM_NAMES: Array[String] = [
	"worldgen", "names", "climate", "events", "ai", "diplomacy", "war",
	"technology", "culture", "economy", "population", "politics", "disasters",
	"trade", "misc", "statecraft"
]


static func seed_for(base_seed: int, stream_name: String) -> int:
	# Small, portable 31-bit mixing function (FNV-style over the stream name).
	var h: int = 2166136261
	for b: int in stream_name.to_utf8_buffer():
		h = ((h ^ b) * 16777619) & 0x7fffffff
	var mixed: int = ((base_seed & 0x7fffffff) * 2654435761 + h + 0x5bd1e995) & 0x7fffffff
	if mixed == 0:
		mixed = 1
	return mixed


static func make(base_seed: int, stream_name: String) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_for(base_seed, stream_name)
	return rng


static func weighted_index(rng: RandomNumberGenerator, weights: Array) -> int:
	var total: float = 0.0
	for w: Variant in weights:
		total += maxf(0.0, float(w))
	if total <= 0.0:
		return 0
	var roll: float = rng.randf() * total
	var acc: float = 0.0
	for i: int in range(weights.size()):
		acc += maxf(0.0, float(weights[i]))
		if roll <= acc:
			return i
	return weights.size() - 1


static func pick(rng: RandomNumberGenerator, arr: Array) -> Variant:
	if arr.is_empty():
		return null
	return arr[rng.randi_range(0, arr.size() - 1)]


static func shuffle(rng: RandomNumberGenerator, arr: Array) -> void:
	for i: int in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
