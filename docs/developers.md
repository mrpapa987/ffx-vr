# FFX VR for developers and other mod authors

The main [README](../README.md) is for players. This page is for people working on FFX VR's code, or writing a mod that
runs beside it. Building FFX VR yourself: [README, "Building from source"](../README.md#building-from-source) and
[INSTALL-ALPHA.md](../INSTALL-ALPHA.md).

## Source layout

    src/managed/   C# Fahrenheit module: camera hook, mode detection, settings, the F8 overlay
    src/native/    C++ DLL: D3D11 hooks, OpenXR session, per-eye render, UI panels
    tools/         Build, install and diagnostic scripts (tools/build-mod.ps1 builds and deploys; INSTALL-ALPHA.md)
    assets/hands/  The generic VR hand packs (ours, MIT; regenerate with python tools/hands/make-generic-hand.py).
                   Only generic/ and generic-glove/ belong here: .gitignore keeps any other pack out of git
    tools/hands/   The hand-pack tools: the generator, the importer (import-hands.py, objio.py; tools/import-hands.ps1),
                   handlib.py, preview-pack.py
    tools/fmvdepth/ The 3D movie converter's Python code (tools/convert-fmv-depth.ps1 runs it)
    packaging/     The release zip's installer, its double-click launchers and README
    tests/         pins.py (python3 tests/pins.py: the static checks), odsword/ and codepatch/ (g++: bash tests/odsword/run.sh)
    docs/          Design notes; docs/img/ the controller diagrams; docs/tester-checklist.md the tester's checklist

[docs/design.md](design.md) has the reasoning behind each view,
[docs/design-notes.md](design-notes.md) the running log of findings,
[docs/camera-found.md](camera-found.md) the constant-buffer camera,
[docs/exe-analysis.md](exe-analysis.md) everything known about FFX.exe itself,
[docs/native-patches.md](native-patches.md) every place FFX VR patches directly, and
[docs/release.md](release.md) how a release is made. Changes per version: [CHANGELOG.md](../CHANGELOG.md).

## For other mod authors

FFX VR runs as the Fahrenheit mod `ffxvr`. Besides its Fahrenheit hooks, it patches some of the game's code and
Direct3D 11 directly: 23 changes (call sites, a few branches, two function entries, three import slots, five Direct3D 11
vtable slots and, for developers only, one ntdll entry). Each code patch is checked against the bytes it expects and left
alone if another mod changed them; the import and vtable slots are chained (whatever they held is still called).
[docs/native-patches.md](native-patches.md) lists every one: the address, the bytes before and after, when it is
written, and the setting that turns it off (the culling ones: F8 > View > Graphics & performance, `cull_dist` and
`cull_scene`; the overdrive ones: F8 > Overdrives, the "Hide the game's ..." boxes). To run without any of them, take
`ffxvr` out of `fahrenheit\mods\loadorder`. None of them is a place Fahrenheit (1.0.0 or 1.1.0) hooks itself.
