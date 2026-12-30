#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""The 3D cinema screen's grab glue (cinema-grab): ffxvr_native.cpp's globals block (from the "cinema-grab (ffxvr_pad.h
pad::CinemaGrab; cinema_grab_input" comment to `LARGE_INTEGER g_cg_t_prev = {};`), cinema_grab_input (to the comment of
vrpad_take), and ffxvr_xr_screen_set with the two exports after it (to the end of ffxvr_cinema_grab_poll), cut out into an
include file that tests/pad/cinema_glue_test.cpp builds behind stand-ins (ffxvr_native.cpp itself needs Windows and D3D). So the
glue the game runs is the glue the test drives. Run by tests/odsword/run.sh. Usage: cut_cinema.py <repo root> <out file>"""
import os
import sys

root, out = sys.argv[1], sys.argv[2]
lines = open(os.path.join(root, 'src', 'native', 'ffxvr_native.cpp'), encoding='utf-8').read().split('\n')


def find(sub, start=0):
    for i in range(start, len(lines)):
        if sub in lines[i]:
            return i
    sys.exit('cut_cinema: this line is no longer in ffxvr_native.cpp: ' + sub)


a0 = find('// cinema-grab (ffxvr_pad.h pad::CinemaGrab; cinema_grab_input in vrpad_take')
a1 = find('LARGE_INTEGER g_cg_t_prev = {};', a0) + 1
b0 = find('static void cinema_grab_input(XrInput& in) {')
b1 = find('/// The one writer of g_vrpad', b0)
c0 = find('extern "C" __declspec(dllexport) void ffxvr_xr_screen_set(')
c1 = find('extern "C" __declspec(dllexport) int ffxvr_cinema_grab_poll(', c0)
c2 = c1
while lines[c2] != '}':
    c2 += 1
with open(out, 'w', encoding='utf-8') as f:
    for s, e in ((a0, a1), (b0, b1), (c0, c2 + 1)):
        f.write('// cut from src/native/ffxvr_native.cpp lines %d-%d by tests/pad/cut_cinema.py\n' % (s + 1, e))
        f.write('\n'.join(lines[s:e]) + '\n')
print('cut_cinema: %d lines of the cinema grab\'s glue -> %s' % ((a1 - a0) + (b1 - b0) + (c2 + 1 - c0), out))
