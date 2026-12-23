#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""The hitch watch's glue (perf-pass): ffxvr_native.cpp's block "the hitch watch" (from `static hitch::Frame g_hw_fr;` to the line
before `static void perf_tick() {`) cut out into an include file, which tests/hitch/hitch_test.cpp builds behind stand-ins for
the clock, the log, the D3D event query and the game's state (ffxvr_native.cpp itself needs Windows and D3D). So the glue the
game runs is the glue the test drives: a stamped frame, End's return, the trigger, the rings' late results, the one line.
Run by tests/odsword/run.sh. Usage: cut_hitch.py <repo root> <out file>"""
import os
import sys

root, out = sys.argv[1], sys.argv[2]
lines = open(os.path.join(root, 'src', 'native', 'ffxvr_native.cpp'), encoding='utf-8').read().split('\n')


def find(sub, start=0):
    for i in range(start, len(lines)):
        if sub in lines[i]:
            return i
    sys.exit('cut_hitch: this line is no longer in ffxvr_native.cpp: ' + sub)


a = find('static hitch::Frame g_hw_fr;')
b = find('static void perf_tick() {', a)
with open(out, 'w', encoding='utf-8') as f:
    f.write('// cut from src/native/ffxvr_native.cpp lines %d-%d by tests/hitch/cut_hitch.py\n' % (a + 1, b))
    f.write('\n'.join(lines[a:b]) + '\n')
print('cut_hitch: %d lines of the hitch watch\'s glue -> %s' % (b - a, out))
