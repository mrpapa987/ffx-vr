#!/bin/sh
# SPDX-License-Identifier: MIT
# The od-sword tests (no Windows, no game): tests/odsword/run.sh from anywhere. Needs g++ (C++17) and python3.
#   1. odsword_test.cpp: the pure headers (the sword's line, the weapon-hands rule, the targets, the trail; the still of Auron's
#      Bushido window, ffxvr_odstill.h, replayed over four frames of the owner's frame censuses).
#   2. glue_check.py: ffxvr_wpnh_set and the readers of the line, cut out of ffxvr_native.cpp and run behind stand-ins.
set -e
here="$(cd "$(dirname "$0")" && pwd)"
tmp="${TMPDIR:-/tmp}"
g++ -std=c++17 -O1 -Wall -Wextra -Wno-unused-function -Wno-unused-variable -I"$here/../../src/native" "$here/odsword_test.cpp" -o "$tmp/ffxvr_odsword_test"
"$tmp/ffxvr_odsword_test"
python3 "$here/glue_check.py" "$here/../.." "$tmp"
