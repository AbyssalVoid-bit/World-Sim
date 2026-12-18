extends RefCounted
## Small deterministic-friendly fork/join helper. Each chunk is independent and
## disjoint by contract; threads are created per call and joined before return
## (about 0.02 ms per worker here), so no worker outlives its simulation phase.

static func threads_available() -> bool:
	# Web builds have Thread support disabled in the export preset. Native
	# desktop builds use real worker threads on the available CPU cores.
	return not OS.has_feature("web") and OS.get_processor_count() > 1


static func run_chunks(job: Callable, total_chunks: int) -> void:
	if not threads_available():
		job.call(0, 1)
		return
	var n: int = total_chunks
	var cores: int = OS.get_processor_count()
	if n > cores:
		n = cores
	if n <= 1:
		job.call(0, 1)
		return
	var threads: Array = []
	for c: int in range(1, n):
		var th: Thread = Thread.new()
		var err: int = th.start(job.bind(c, n))
		if err == OK:
			threads.append(th)
		else:
			job.call(c, n)
	job.call(0, n)
	for th: Thread in threads:
		th.wait_to_finish()
