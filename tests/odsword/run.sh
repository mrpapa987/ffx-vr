#!/bin/sh
# SPDX-License-Identifier: MIT
# The od-sword tests (no Windows, no game): tests/odsword/run.sh from anywhere. Needs g++ (C++17) and python3.
#   1. odsword_test.cpp: the pure headers (the sword's line, the weapon-hands rule, the targets, the trail; the still of Auron's
#      Bushido window, ffxvr_odstill.h, replayed over four frames of the owner's frame censuses).
#   2. glue_check.py: ffxvr_wpnh_set and the readers of the line, cut out of ffxvr_native.cpp and run behind stand-ins.
#   3. tests/codepatch (fh-patches): the cull patches' live write, ffxvr_codepatch.h and the real patch code of ffxvr_native.cpp
#      (cut out by cut_patch.py) behind Windows stand-ins on a fake FFX.exe image.
#   4. tests/slow/spike_test.cpp (spell-spike): the spike watch of ffxvr_slow.h, and why the guard missed the battle spikes.
#   5. tests/hitch/hitch_test.cpp (perf-pass): the hitch watch of ffxvr_hitch.h (trigger, longest step, line rate, episodes),
#      and its glue in ffxvr_native.cpp, cut out by tests/hitch/cut_hitch.py and driven behind stand-ins.
#   6. tests/pad/cinema_chord_test.cpp (issues-67): the 3D cinema chord of ffxvr_pad.h (pad::CinemaChord).
#   7. tests/pad/cinema_grab_test.cpp (cinema-grab): the 3D cinema screen's grab of ffxvr_pad.h (pad::CinemaGrab, the grips'
#      quick-squeeze side with the cinema flag).
#   8. tests/pad/cinema_glue_test.cpp (cinema-grab): its glue in ffxvr_native.cpp (cinema_grab_input and the exports), cut out by
#      tests/pad/cut_cinema.py and driven behind stand-ins.
#   9. tests/s3text/s3text_test.cpp (cinema-subs): the game's text on the 3D cinema screen (ffxvr_s3text.h: when the UI pass is
#      split off there, where the text layer's two quads go).
set -e
here="$(cd "$(dirname "$0")" && pwd)"
tmp="${TMPDIR:-/tmp}"
g++ -std=c++17 -O1 -Wall -Wextra -Wno-unused-function -Wno-unused-variable -I"$here/../../src/native" "$here/odsword_test.cpp" -o "$tmp/ffxvr_odsword_test"
"$tmp/ffxvr_odsword_test"
python3 "$here/glue_check.py" "$here/../.." "$tmp"
python3 "$here/../codepatch/cut_patch.py" "$here/../.." "$tmp/ffxvr_codepatch_glue.inc"
g++ -std=c++17 -O1 -Wall -Wextra -Wno-unused-function -I"$here/../../src/native" -I"$tmp" "$here/../codepatch/codepatch_test.cpp" -o "$tmp/ffxvr_codepatch_test"
"$tmp/ffxvr_codepatch_test"
g++ -std=c++17 -O1 -Wall -Wextra -I"$here/../../src/native" "$here/../slow/spike_test.cpp" -o "$tmp/ffxvr_spike_test"
"$tmp/ffxvr_spike_test"
python3 "$here/../hitch/cut_hitch.py" "$here/../.." "$tmp/hitch_glue.inc"
g++ -std=c++17 -O1 -Wall -Wextra -I"$here/../../src/native" -I"$tmp" "$here/../hitch/hitch_test.cpp" -o "$tmp/ffxvr_hitch_test"
"$tmp/ffxvr_hitch_test"
g++ -std=c++17 -O1 -Wall -Wextra -I"$here/../../src/native" "$here/../pad/cinema_chord_test.cpp" -o "$tmp/ffxvr_cinema_chord_test"
"$tmp/ffxvr_cinema_chord_test"
g++ -std=c++17 -O1 -Wall -Wextra -I"$here/../../src/native" "$here/../pad/cinema_grab_test.cpp" -o "$tmp/ffxvr_cinema_grab_test"
"$tmp/ffxvr_cinema_grab_test"
python3 "$here/../pad/cut_cinema.py" "$here/../.." "$tmp/cinema_glue.inc"
g++ -std=c++17 -O1 -Wall -Wextra -I"$here/../../src/native" -I"$tmp" "$here/../pad/cinema_glue_test.cpp" -o "$tmp/ffxvr_cinema_glue_test"
"$tmp/ffxvr_cinema_glue_test"
g++ -std=c++17 -O1 -Wall -Wextra -I"$here/../../src/native" "$here/../s3text/s3text_test.cpp" -o "$tmp/ffxvr_s3text_test"
"$tmp/ffxvr_s3text_test"
