extends AudioStreamPlayer
# 垂直リミキシング。全パートを同時に流し続け、音量だけを動かす。

const Defs = preload("res://defs.gd")
var sync := AudioStreamSynchronized.new()
var levels: Array[float] = []      # パートごとの今の音量(0〜1)


func _ready() -> void:
	sync.stream_count = Defs.PARTS.size()
	for i in Defs.PARTS.size():
		var part := AudioStreamOggVorbis.load_from_file("res://audio/%s.ogg" % Defs.PARTS[i].file)
		part.loop = true
		sync.set_sync_stream(i, part)
		levels.append(1.0 if Defs.PARTS[i].by == "always" else 0.0)
		sync.set_sync_stream_volume(i, _db(levels[i]))
	stream = sync
	play()


# state は {"near": 0.3, "carrying": 1.0, ...}
func follow(state: Dictionary, delta: float) -> void:
	for i in Defs.PARTS.size():
		var target: float = state[Defs.PARTS[i].by]
		levels[i] = lerpf(levels[i], target, 1.0 - exp(-Defs.FADE * delta))
		sync.set_sync_stream_volume(i, _db(levels[i]))


func _db(v: float) -> float:
	return maxf(linear_to_db(v), -60.0)
