---
name: bench
description: Define, run and report a performance benchmark or profiling comparison. Use when the user asks to benchmark, profile, measure, compare runtime/memory, take a "benchmark-driven approach", or analyze benchmark results — before running anything.
---

# Benchmark-driven work

## 1. Define before running

Write this definition (in the spec if one exists, else in the reply) and get the user's OK. Fill what the user gave; propose the rest; mark guesses.

```
Question:   which decision does this inform?
Hypothesis: expected effect and why
Variants:   baseline (sha/flag) vs candidate(s) — same build/deployment, toggled by a flag where possible
Workload:   datasets and sizes (at least two scales), shape (labels, props, id type, …)
Metrics:    primary (e.g. load time median) / secondary (peak memory, retained memory, allocations)
Harness:    JMH / criterion / snowgun / pytest-benchmark — exact command line
Protocol:   warmup, iterations/forks, machine, concurrency; what else runs on the box
Decision:   e.g. adopt if ≥10% faster at the large scale and ≤5% more peak memory
Results:    where raw output goes
```

## 2. Run rules

- Record the git sha and exact command for every run.
- Baseline and candidate on the same machine, same session where possible. Never compare against numbers from an earlier day or machine without rerunning the baseline.
- Rerun the baseline at the end to detect drift on noisy hosts (cloud, laptops, shared warehouses).
- Use non-quick/full modes for profiles; quick modes only for smoke tests.
- Raw logs go to a gitignored results directory outside build dirs that `clean` wipes — never into `docs/` or spec folders. If the project has no convention yet, ask once and save the location to project memory.
- Long runs: start in the background and wait for the completion notification. Don't poll.

## 3. Report

One table: variant × scale, median and spread (min–max or CI), delta % vs. baseline. Then one line per metric applying the decision rule. Flag any comparison where the spread exceeds the effect. If profiling: top 5 hot frames per variant, plus what changed between them.
