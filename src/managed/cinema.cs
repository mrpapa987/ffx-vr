// SPDX-License-Identifier: MIT
namespace FFXVR;
// The 3D cinema screen on demand (issues-67, the owner's design for issue #6's request; docs/design-notes.md, "The 3D cinema
// screen on demand"). The stereo screen blitzball uses (the game's own camera on the big screen, in 3D: native g_screen3d) can
// be switched on and off while playing, from any view, and back to exactly the view it was switched from: it never changes
// _fp_mode, so the view underneath stays as it was (scale, seat, diorama grabs and all). Native already makes the screen's
// frames clean (no UI panel split, no body hiding, no cut blinks or recentres) and puts the usual screens first: 2D frames
// (menus, movies, the title) stay on the plain big screen and a painted backdrop room keeps its own rule (backdrop_mode), so
// the toggle only shows on 3D frames - the field, cutscenes, battles. A battle transition window keeps the view it began in;
// the toggle ends the window (a view action), so the switch shows at once.
//
// Inputs: right grip + left stick click (native gesture_tick's cinema chord, ffxvr_gesture_poll's third byte), the Delete
// key, the "3D cinema screen" checkbox beside the view choice in F8 > View. The view switch (End, right grip + right stick
// click) while it is on leaves it for the view you were in (no blind cycle behind the screen); picking a view in F8 leaves
// it for that view. Not saved: like the current view, which
// starts from start_view at each launch.
public sealed unsafe partial class FFXVRModule {
    private bool _s3_view;        // the player's toggle, this session

    private const string k_s3_view_tip =
        "The 3D cinema screen now: the game's own camera on the big screen in 3D, as in blitzball (for cutscenes where people "
      + "walk in and out of the frame). Again to go back to your view. Right grip + left stick click, or Delete; the view "
      + "switch (End, right grip + right stick click) also goes back. Menus, movies and painted rooms keep their own screens. "
      + "Not saved: each launch starts in your start view.";

    /// <summary>The stereo screen's one switch, sent every frame (push_view_rules -> ffxvr_screen3d). Every reason for it is
    /// here: "everywhere", blitzball, the player's toggle. A later "automatically during cutscenes" rule goes here too, and
    /// only here (an OR with its own setting and condition), so the toggle, blitzball and the screen's frame rules stay as
    /// they are.</summary>
    private bool s3_want() => _s3_all || _s3_view || (_s3_blitz && _in_blitz);

    /// <summary>Why the screen is on even without the toggle (the F8 note), or null.</summary>
    private string? s3_on_anyway() => _s3_all ? "\"everywhere\" is ticked in Movies" : (_s3_blitz && _in_blitz) ? "blitzball" : null;

    private void s3_view_set(bool on, string why) {
        if (on == _s3_view) return;
        _s3_view = on;
        _bt_user_ev = true;   // a view action: an open battle transition window ends, so the switch shows at once
        string? anyway = s3_on_anyway();
        _logger.Info($"view: 3D cinema screen {(on ? "on" : "off, back to the view")} ({why}){(anyway != null ? $"; the screen stays on for {anyway}" : "")}");
    }
    private void s3_view_toggle(string why) => s3_view_set(!_s3_view, why);

    /// <summary>handle_hotkeys, after its text-input gate: Delete toggles on its press (ImGui's own press edge, no key repeat:
    /// a key held in a text box and still held after it lets go of the keyboard toggles nothing).</summary>
    private void s3_view_keys() {
        if (ImGui.IsKeyPressed(ImGuiKey.Delete, false)) s3_view_toggle("Delete");
    }

    /// <summary>F8 > View, on the view row: the toggle, and why the screen is on anyway when it is.</summary>
    private void s3_view_ui() {
        bool v = _s3_view;
        if (ui_check("", "3D cinema screen##vm", ref v, UiTag.None, k_s3_view_tip)) s3_view_set(v, "F8");
        string? anyway = s3_on_anyway();
        if (anyway != null) ui_same_note($"(on now anyway: {anyway})");
    }
}
