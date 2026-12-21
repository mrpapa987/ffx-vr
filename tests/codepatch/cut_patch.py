#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Cuts the cull patches' code out of src/native/ffxvr_native.cpp (from `struct CodePatch {` to the line of
ffxvr_cull_scene_get, both included) into one file, for tests/codepatch/codepatch_test.cpp to compile behind Windows
stand-ins. ffxvr_native.cpp itself needs Windows and D3D. Run by tests/odsword/run.sh.
Usage: cut_patch.py <repo root> <out file>"""
import os
import sys

root, out = sys.argv[1], sys.argv[2]
lines = open(os.path.join(root, 'src', 'native', 'ffxvr_native.cpp'), encoding='utf-8').read().split('\n')


def find(sub, start=0):
    for i in range(start, len(lines)):
        if sub in lines[i]:
            return i
    sys.exit('cut_patch: this line is no longer in ffxvr_native.cpp: ' + sub)


a = find('struct CodePatch { const char* name;')
b = find('extern "C" __declspec(dllexport) int ffxvr_cull_scene_get()', a)
with open(out, 'w', encoding='utf-8') as f:
    f.write('// cut from src/native/ffxvr_native.cpp lines %d-%d by tests/codepatch/cut_patch.py\n' % (a + 1, b + 1))
    f.write('\n'.join(lines[a:b + 1]) + '\n')
