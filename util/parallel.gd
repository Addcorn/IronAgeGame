class_name Parallel
extends RefCounted
## Shares row-by-row work between processor cores. Each job builds its own
## arrays for its rows, so nothing is written to from two threads at once.

## "work" is called as work.call(first_row, end_row) and its results are
## returned in order.
static func rows(height: int, work: Callable) -> Array:
	var jobs := clampi(OS.get_processor_count(), 1, 32) * 2
	var results := []
	results.resize(jobs)
	var task := WorkerThreadPool.add_group_task(func(job: int) -> void:
		results[job] = work.call(height * job / jobs, height * (job + 1) / jobs), jobs)
	WorkerThreadPool.wait_for_group_task_completion(task)
	return results
