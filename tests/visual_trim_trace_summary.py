#!/usr/bin/env python3
"""Summarize opt-in synthetic clip touch/layout events; this is not display latency."""
import math
import re
import statistics
import sys

if len(sys.argv) != 2:
    raise SystemExit("usage: python3 tests/visual_trim_trace_summary.py TRACE")

pending = None
latencies = []
offsets = []
touches = 0
with open(sys.argv[1], encoding="utf-8") as stream:
    for line in stream:
        timestamp, _, event = line.partition(" ")
        if not event:
            continue
        if "clip_touch " in event:
            match = re.search(r" x=([-0-9.]+)", event)
            if match:
                pending = (float(timestamp), float(match.group(1)))
                touches += 1
        elif "clip_layout " in event and pending:
            match = re.search(r" left=([-0-9.]+)", event)
            if match:
                delay = (float(timestamp) - pending[0]) * 1000
                if 0 <= delay < 100 and math.isfinite(delay):
                    latencies.append(delay)
                    offsets.append(pending[1] - float(match.group(1)))
            pending = None

if not latencies:
    raise SystemExit("no paired clip touch/layout events")
print(f"touches={touches} paired={len(latencies)} "
      f"touch_to_layout_median_ms={statistics.median(latencies):.3f} "
      f"touch_minus_edge_min_pt={min(offsets):.3f} "
      f"touch_minus_edge_max_pt={max(offsets):.3f}")
