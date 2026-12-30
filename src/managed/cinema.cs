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
//
// cinema-grab (docs/design-notes.md, "The 3D cinema screen's grab"): while the screen is up, a grip squeezed then holds it (native
// cinema_grab_input, pad::CinemaGrab): one hand's stick up / down moves it farther / nearer, both hands stretch or squish its width.
// Native changes the width and distance live; managed takes them from ffxvr_cinema_grab_poll and saves them as screen_width /
// screen_distance (the big screen's own keys). Off in blitzball (the grips and sticks play the game there), while a field menu,
// the sphere grid or a save screen is up (their LB / RB), and with stereo_screen_grab=0. The depth (stereo_screen_depth, 0..6) has a slider here, beside the toggle, as well as in Movies.
//
// cinema-subs (docs/design-notes.md, "Text on the 3D cinema screen"): the game's text (subtitles, text boxes, menus, the battle
// window) used to stay in the picture there, the same in both eyes, so it lay on the screen's surface while the scene around it
// had depth. stereo_screen_text: 0 (default) native splits the game's UI pass off on the screen as in the 3D view and shows the
// text as its own layer over the screen, its rectangle, in front of the nearest the picture may come (the pop-out limit) and
// stereo_screen_text_front metres nearer (ffxvr_s3text.h); 1 the floating panel of the 3D view (ui_panel and its placement);
// 2 in the picture, as before. Blitzball's scoreboard and radar (blitz_overlay) go with the text.
public sealed unsafe partial class FFXVRModule {
    private bool _s3_view;        // the player's toggle, this session
    private bool _s3_grab = true; // ini stereo_screen_grab: the screen's grab gestures while it is up
    private const float k_screen_w_max = 16f, k_screen_d_max = 12f;   // screen_width 1..16 m, screen_distance 1..12 m (native pad::CinemaGrabCfg: the same)
    private delegate* unmanaged[Cdecl]<int, void> _fn_cinema_grab_set;     // ABI 83
    private delegate* unmanaged[Cdecl]<float*, int> _fn_cinema_grab_poll;   // ABI 83
    private int _cg_state;        // the last poll: 1 a grab is on, 2 a resize is on
    private int _s3_text = 0;               // ini stereo_screen_text: 0 on the screen in front of the picture, 1 the floating panel, 2 in the picture (cinema-subs)
    private float _s3_text_front = 0.3f;    // ini stereo_screen_text_front: metres in front of the pop-out limit (native s3t::k_front_default)
    private const float k_s3_text_front_max = 2f;   // native s3t::k_front_max
    private float _s3_text_z;               // the distance the text is converged at now (m; native's answer to the push), for F8's note
    private delegate* unmanaged[Cdecl]<int, float, float> _fn_screen3d_text;   // ABI 84

    private const string k_s3_grab_tip =
        "While the 3D cinema screen is up: squeeze a grip and push that hand's stick up / down to move the screen farther / nearer; "
      + "squeeze both grips and move your hands apart / together to make it bigger / smaller. Let go to keep it (saved as the big "
      + "screen's size and distance). A quick squeeze is still LB / RB (at its release); a squeeze that moved the screen sends "
      + "nothing, and the stick you used never reaches the game. Not in blitzball, where the grips and sticks play the game, nor "
      + "while a menu is up.";
    private const string k_s3_depth_tip =
        "How strong the 3D is: 1 = standard, 0 = flat, up to 6. With auto depth on a big screen the width of your eyes holds it "
        + "(the far background never goes wider apart than your eyes on the screen): above 3 the far background comes up to nearly "
        + "parallel eyes, about a fifth stronger than at 3. A smaller screen, or more pop-out (Movies), gives rounder 3D.";

    private const string k_s3_text_tip =
        "Where the game's text (subtitles, text boxes, menus, the battle window) goes on the 3D cinema screen. \"on the screen, in "
      + "front of the picture\": its own layer over the screen, lined up with the picture as in the flat game, a little in front "
      + "of the nearest the picture may come (the pop-out limit in Movies), so nothing in the scene comes in front of it. \"on the "
      + "floating panel\": the panel the 3D view uses (View > Panels: distance, size, height, tilt). \"in the picture\": as "
      + "before, on the screen's surface, the same in both eyes.";
    private const string k_s3_front_tip =
        "How much nearer than the pop-out limit the text sits (metres; 0 = exactly at the limit). The note shows where your eyes "
      + "meet the text now. With auto depth off nothing holds the picture to the limit.";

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

    /// <summary>F8 > View, on the view row: the toggle, and why the screen is on anyway when it is; then the screen's depth
    /// (the same key as Movies' slider: each tab draws its own, one per frame).</summary>
    private void s3_view_ui() {
        bool v = _s3_view;
        if (ui_check("", "3D cinema screen##vm", ref v, UiTag.None, k_s3_view_tip)) s3_view_set(v, "F8");
        string? anyway = s3_on_anyway();
        if (anyway != null) ui_same_note($"(on now anyway: {anyway})");
        ui_same(); s3_depth_slider("depth##s3v", 120f);
        s3_text_ui(true);   // cinema-subs: where its text goes, on a line of its own
    }

    /// <summary>cinema-subs: "Cinema text" (F8 > View under the toggle, and Movies; each tab draws its own, one per frame): where
    /// the game's text goes on the 3D cinema screen, and how far in front of the picture.</summary>
    private void s3_text_ui(bool view) {
        ImGui.TextWrapped("Cinema text:"); ui_same();
        ui_radio("stereo_screen_text", view ? "on the screen, in front of the picture##s3tv" : "on the screen, in front of the picture##s3tm", ref _s3_text, 0, UiTag.None, k_s3_text_tip); ui_same();
        ui_radio("stereo_screen_text", view ? "on the floating panel##s3tv" : "on the floating panel##s3tm", ref _s3_text, 1, UiTag.None, k_s3_text_tip); ui_same();
        ui_radio("stereo_screen_text", view ? "in the picture##s3tv" : "in the picture##s3tm", ref _s3_text, 2, UiTag.None, k_s3_text_tip);
        if (_s3_text == 0) {
            ui_same(); ui_slider("stereo_screen_text_front", view ? "in front (m)##s3tfv" : "in front (m)##s3tfm", ref _s3_text_front, 0f, k_s3_text_front_max, "%.2f", UiTag.None, k_s3_front_tip, 100f);
            if (_s3_text_z > 0f) ui_same_note(I($"(the text at {_s3_text_z:F2} m, the screen at {_xr_screen_dist:F2} m)"));
        }
        else if (_s3_text == 1 && !_ui_on) ui_same_note("(the floating panel is off in View > Panels: the text stays in the picture)");
    }

    /// <summary>push_view_rules, every frame after the screen's size and distance: where the cinema's text goes (ffxvr_screen3d_text);
    /// native answers with the distance the text is converged at now.</summary>
    private void cinema_text_push() {
        if (_fn_screen3d_text == null) return;
        float z = _fn_screen3d_text(_s3_text, _s3_text_front);
        _s3_text_z = float.IsFinite(z) ? z : 0f;
    }

    /// <summary>The depth slider (F8 > View and Movies), with the depth the screen really shows when its size holds it.</summary>
    private void s3_depth_slider(string label, float width) {
        ui_slider("stereo_screen_depth", label, ref _s3_depth, 0f, 6f, "%.2f", UiTag.None, k_s3_depth_tip, width);
        if (_fn_screen3d_status == null || _fn_xr_screen_now == null || _fn_xr_screen_now() != 2) return;
        int vis; float nd, sd, pl, sp; _fn_screen3d_status(&vis, &nd, &sd, &pl, &sp);
        float eff = pl > 1f ? sp * 30f / pl : 0f;   // the separation as a depth on the 1/30 rule
        // (cinema-grab review: auto depth off has the background limit too now, native screen3d_fixed: the same note, its one reason)
        if (eff < _s3_depth * 0.95f) ui_same_note(I($"(the screen shows {eff:F2}: held by its width{(_s3_auto ? " and the pop-out limit" : "")})"));
    }

    /// <summary>push_view_rules, every frame after the screen's size: the grab's switch; off in blitzball (2) and while a field
    /// menu, the sphere grid or the save screen is up (4: there the grips are LB / RB at once, the menus' own paging).</summary>
    private void cinema_grab_push() {
        if (_fn_cinema_grab_set == null) return;
        int f = (_s3_grab ? 1 : 0) | (_in_blitz ? 2 : 0);
        if (_s3_grab && s3_want() && cinema_menu_up()) f |= 4;   // (read only while the screen is wanted)
        _fn_cinema_grab_set(f);
    }
    /// <summary>A field menu (the game's menu flag, as the walk gate reads it), the sphere grid or a save / load screen.</summary>
    private bool cinema_menu_up() {
        if (_save_st != 0 || _fh_menu_open) return true;
        if (_fn_safe_read == null) return false;
        if (read(FhUtil.ptr_at<uint>(GameGates.k_menu), out uint menu) && menu != 0) return true;
        return read(FhUtil.ptr_at<byte>(0x1685F70), out byte sg) && sg != 0;   // Fahrenheit Globals.SphereGrid.is_open
    }

    /// <summary>poll_gestures, before the window and push_all: while a grab runs, and once after it ends, the width and the
    /// distance are native's (the sliders follow; push_all sends the same values back, and native ignores the push until this
    /// read anyway); the debounced save writes them.</summary>
    private void cinema_grab_poll() {
        if (_fn_cinema_grab_poll == null) return;
        float* wd = stackalloc float[2];
        int f = _fn_cinema_grab_poll(wd);
        _cg_state = f & 3;
        if ((f & 5) == 0) return;
        if (float.IsFinite(wd[0]) && float.IsFinite(wd[1])) { _xr_screen_width = Math.Clamp(wd[0], 1f, k_screen_w_max); _xr_screen_dist = Math.Clamp(wd[1], 1f, k_screen_d_max); }
        if ((f & 4) != 0) _logger.Info(I($"view: 3D cinema screen grabbed: {_xr_screen_width:F2} m wide at {_xr_screen_dist:F2} m (saved)"));
        if ((f & 1) != 0) _bt_user_ev = true;   // a grab is a view action, as a world grab (an open battle transition window ends)
    }
}
