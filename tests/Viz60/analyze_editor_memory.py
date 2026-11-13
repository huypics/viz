#!/usr/bin/env python3
"""Check a 30-cycle same-process run against the predeclared round-2 RSS criteria.

Usage: analyze_editor_memory.py xcodebuild.log rss.log
RSS samples are `epoch-seconds pid rss-KiB`; cycle markers come from XCUITest.
This is sampled resident memory, not a leak detector or a physical-device test.
"""
import re
import statistics
import sys

if len(sys.argv) != 3:
    raise SystemExit(__doc__)
log = open(sys.argv[1], encoding='utf-8').read()
markers = {int(i): float(t) for i, t in re.findall(r'VIZ60_MEMORY_MARK cycle_(\d+)_closed ([\d.]+)', log)}
if set(markers) != set(range(30)):
    raise SystemExit(f'Expected exactly 30 distinct closed cycles; got {len(markers)}')
samples = []
for line in open(sys.argv[2], encoding='utf-8'):
    fields = line.split()
    if len(fields) == 3 and fields[0] not in ('PROCESS_CHANGED', 'PROCESS_EXIT'):
        samples.append((float(fields[0]), int(fields[1]), int(fields[2])))
if not samples or len({sample[1] for sample in samples}) != 1:
    raise SystemExit('Expected samples from exactly one app process')
values = []
for i in range(30):
    after = [s for s in samples if 0 <= s[0] - markers[i] <= 2]
    if not after:
        raise SystemExit(f'No RSS sample within 2 seconds after cycle {i}')
    values.append(min(after)[2] / 1024)
post = values[10:30]
xs = list(range(10, 30)); mean_x = statistics.mean(xs); mean_y = statistics.mean(post)
slope = sum((x-mean_x)*(y-mean_y) for x, y in zip(xs, post)) / sum((x-mean_x)**2 for x in xs)
median_delta = statistics.median(values[20:30]) - statistics.median(values[10:20])
launch = re.search(r'VIZ60_MEMORY_MARK launch ([\d.]+)', log)
launch_samples = [s for s in samples if launch and 0 <= s[0] - float(launch.group(1)) <= 2]
launch_rss = min(launch_samples)[2] / 1024 if launch_samples else 'unavailable'
print('pid=', samples[0][1], 'first_sample_mib=', samples[0][2] / 1024,
      'after_launch_mib=', launch_rss, 'sampled_peak_mib=', max(s[2] for s in samples) / 1024)
print('post_close_mib=', ','.join(f'{x:.2f}' for x in values))
print(f'post_warmup_slope_mib_per_cycle={slope:.3f} last_minus_prior_median_mib={median_delta:.3f}')
passed = slope < 1 and median_delta <= 32
print('RSS_TREND_PASS' if passed else 'RSS_TREND_FAIL')
raise SystemExit(0 if passed else 1)
