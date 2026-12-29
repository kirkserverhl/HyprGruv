-- conf/windowrules.lua
-- Converted (large subset) from conf/windowrules/default.conf (405 lines original)
-- Uses the modern hl.window_rule({ name, match = {...}, ... }) syntax.

-- Named floating utility preset (can be referenced or just duplicated)
local float_utils = {
    float = true,
    center = true,
    size = {900, 700},
}

-- CALL notes editor — even workspace on the vertical (4), or 2 if 4 is missing.
hl.window_rule({
    name = "call-notes",
    match = { class = "^(call-notes)$" },
    workspace = 4,
})

-- pavucontrol dropdown (waybar volume left-click)
hl.window_rule({
    name = "pavucontrol-dropdown",
    match = { tag = "pavu-dropdown" },
    float = true,
    pin = true,
    animation = "slidevert",
})

-- pavucontrol full panel (waybar volume right-click)
hl.window_rule({
    name = "pavucontrol",
    match = { class = "^(org.pulseaudio.pavucontrol)$", tag = "negative:pavu-dropdown" },
    float = true,
    size = {780, 620},
    move = "100%-w-24 24",
    pin = true,
})

-- Network Manager
hl.window_rule({
    name = "nm-connection-editor",
    match = { class = "^(nm-connection-editor)$" },
    float = true,
    size = {700, 600},
    move = "100%-w-20 20",
})

-- Blueberry Bluetooth manager (launched from Waybar)
hl.window_rule({
    name = "blueberry-float",
    match = { class = "^(blueberry.py)$" },
    float = true,
    size = {780, 680},
    move = "100%-w-20 20",
})

-- System monitors (htop / bpytop / btop)
hl.window_rule({
    name = "htop-float",
    match = { title = "^(htop)$" },
    float = true,
    size = {900, 600},
    move = "100%-w-20 20",
})

hl.window_rule({
    name = "bpytop-float",
    match = { title = "^(btop|bpytop)$" },
    float = true,
    size = {1000, 700},
    move = "100%-w-20 20",
})

-- Common floating apps using the preset idea
hl.window_rule({
    name = "waypaper-float",
    match = { class = "^(waypaper)$" },
    float = true,
    center = true,
    size = {820, 600},
    xray = true,
})
-- Super+W theme chooser: wide left-right wheel (not the 3×3 wallpaper grid).
-- xray: blur the wallpaper (same matte as waypaper), not tiled windows under it.
hl.window_rule({
    name = "theme-picker-float",
    match = { class = "^(theme-picker)$" },
    float = true,
    center = true,
    size = {1200, 320},
    xray = true,
})
-- Super+W source-color: pinned fullscreen wallpaper so hyprpicker can sample it.
-- Dedicated special:sourcepick (not the work scratchpad) + pin so focus steal
-- does not hide the image.
hl.window_rule({
    name = "theme-source-picker",
    match = { class = "^(theme-source-picker)$" },
    float = true,
    fullscreen = true,
    pin = true,
    border_size = 0,
})
-- Hyprland 0.55+ has no windowrule `blur` (only no_blur). Transparent pixels
-- pick up decoration.blur when ignore_opacity is true (decorations.lua).
hl.window_rule({
    name = "wallpaper-picker-float",
    match = { class = "^(wallpaper-picker\\.py)$", title = "^Waypaper$" },
    float = true,
    center = true,
    size = {820, 600},
    xray = true,
})

-- GTK Settings (nwg-look)
hl.window_rule({
    name = "nwg-look-float",
    match = { class = "^(nwg-look)$" },
    float = true,
    center = true,
    size = {820, 500},
})

-- Display configuration (wdisplays)
hl.window_rule({
    name = "wdisplays-float",
    match = { class = "^(wdisplays)$" },
    float = true,
    center = true,
    size = {900, 650},
})
hl.window_rule({ name = "nemo-float",      match = { class = "^(nemo)$" },       float = true })

-- Thunar rename dialogs: same process/class as the file manager, so match title.
-- Single-file Rename "foo" and Bulk Rename would otherwise tile and reshuffle the layout.
hl.window_rule({
    name = "thunar-rename",
    match = { class = "^(thunar)$", title = "^Rename " },
    float = true,
    center = true,
    size = {420, 180},
})
hl.window_rule({
    name = "thunar-bulk-rename",
    match = { class = "^(thunar)$", title = "^Bulk Rename" },
    float = true,
    center = true,
    size = {800, 550},
})
-- Removed: This was too broad and made every kitty window float.
-- The original only floated specific kitty instances (htop, yazi, etc.) via title rules below.
-- hl.window_rule({ name = "kitty-float", match = { class = "^(kitty)$" }, float = true })
-- hl.window_rule({ name = "smile-float",     match = { class = "^(smile)$" },      float = true })  -- replaced by hypremoji

-- Playback uses mpv --vo=null --wayland-app-id=soundsbored (no window). If a
-- window still appears, keep it off the tiling layout.
hl.window_rule({
    name = "soundsbored-mpv",
    match = { class = "^(soundsbored)$" },
    float = true,
    no_initial_focus = true,
    no_anim = true,
    border_size = 0,
})
-- Desk split. Center LG FULL HD is workspace 1 (OBS). The far-left
-- vertical 24CN65 is workspace 3 (soundboard, overlay, Spotify), under
-- the scratchpad stage.
hl.window_rule({
    name = "studio-obs-center",
    match = { class = "^(com\\.obsproject\\.Studio)$" },
    workspace = "1",
})
hl.window_rule({
    name = "studio-spotify-left",
    match = { class = "^(Spotify)$" },
    workspace = "3",
    float = true,
    size = {480, 220},
})
hl.window_rule({
    name = "studio-browser-left",
    match = { class = "^(google-chrome|Google-chrome)$" },
    workspace = "3",
})
hl.window_rule({
    name = "studio-overlay-left",
    match = {
        class = "^(google-chrome|Google-chrome)$",
        title = "^GTA Overlay Control",
    },
    workspace = "3",
})
-- The board is a real toplevel (not rofi).
hl.window_rule({
    name = "soundsbored-board",
    match = { class = "^(soundsbored-board)$" },
    float = false,
    workspace = "3",
})
hl.window_rule({ name = "rofi-float",      match = { class = "^(rofi|Rofi)$" },  float = true })

-- GTA note "this monitor is the workstation".
-- Workspaces 5 and 6 are the LG Monitor. The TV copy stays tiled.
-- Pixel transparency is an OBS step, not this rule.
hl.window_rule({
    name = "gta-workstation-note-5",
    match = {
        class = "^(md\\.obsidian\\.Obsidian)$",
        title = "^this monitor is the workstation",
        workspace = "5",
    },
    float = true,
})
hl.window_rule({
    name = "gta-workstation-note-6",
    match = {
        class = "^(md\\.obsidian\\.Obsidian)$",
        title = "^this monitor is the workstation",
        workspace = "6",
    },
    float = true,
})
hl.window_rule({
    name = "gta-scratchpad-note",
    match = {
        class = "^(md\\.obsidian\\.Obsidian)$",
        title = "^this monitor is the workstation",
        workspace = "special:scratchpad",
    },
    float = true,
    center = true,
    border_size = 0,
    size = {920, 640},
})
-- These two are also quite broad. Comment them out if you want normal alacritty/ghostty to tile.
-- hl.window_rule({ name = "alacritty-float", match = { class = "^(alacritty)$" },  float = true })
-- hl.window_rule({ name = "ghostty-float",   match = { class = "^(ghostty)$" },    float = true })

-- HyprEmoji (Super+E / MX F6). Centered like Alt+C calculator, same
-- 520px height as config-calc-pad.rasi. Width stays at Hyprland's 640
-- float default — GTK will not shrink this window below that (the 9-wide
-- category row), so requesting 460 only produced the old 640×340 strip.
-- Do not lock min/max size or dispatch a delayed move.
hl.window_rule({
    name = "hypremoji-float",
    match = { class = "^(dev\\.musagy\\.hypremoji)$" },
    float = true,
    center = true,
    pin = true,
    persistent_size = false,
    size = {640, 520},
})

-- Hyprland share picker
hl.window_rule({
    name = "hyprland-share-picker",
    match = { class = "(hyprland-share-picker)" },
    float = true,
    pin = true,
    size = {600, 400},
})

-- dotfiles-floating (generic large floating tool)
hl.window_rule({
    name = "dotfiles-floating",
    match = { class = "^(dotfiles-floating)$" },
    float = true,
    center = true,
    size = {1000, 700},
    pin = true,
})

-- HyprGruv first-login welcome (package sync + settings handoff)
hl.window_rule({
    name = "hyprgruv-welcome",
    match = {
        class = "^(dotfiles-floating)$",
        title = "^(HyprGruv Welcome)$",
    },
    float = true,
    center = true,
    size = {760, 420},
    pin = true,
})

-- Color Palette chooser (manual via Ctrl+P → palette.sh)
-- Uses a compact size tuned for the 70c x 24c kitty overrides inside palette.sh
-- plus explicit title match for precision (the script forces the title via OSC).
hl.window_rule({
    name = "color-palette",
    match = {
        class = "^(dotfiles-floating)$",
        title = "^(Color Palette)$",
    },
    float = true,
    center = true,
    size = {880, 540},
    pin = true,
})

-- Root Unlock tool (very wide)
hl.window_rule({
    name = "unlockroot",
    match = {
        class = "^(dotfiles-floating)$",
        title = "^(Root Unlock)$",
    },
    float = true,
    center = true,
    size = {1380, 860},
})

-- System updates terminal
hl.window_rule({
    name = "hypr-updates",
    match = { class = "^(hypr-updates)$" },
    float = true,
    center = true,
    size = {1100, 800},
})

-- Picture-in-Picture
hl.window_rule({
    name = "pip",
    match = { title = "^(Picture-in-Picture)$" },
    float = true,
    pin = true,
    move = { "(monitor_w*0.695)", "(monitor_h*0.04)" },
})

-- yazi floating (launch with kitty --class yazi, etc.)
hl.window_rule({
    name = "yazi-float",
    match = { class = "^(yazi)$" },
    float = true,
    center = true,
    size = {1000, 700},
})

-- pacseek floating (launch with kitty --class pacseek, etc.)
hl.window_rule({
    name = "pacseek-float",
    match = { class = "^(pacseek)$" },
    float = true,
    center = true,
    size = {1000, 700},
})

-- GPU Screen Recorder overlay (gsr-ui — Alt+Z)
hl.window_rule({
    name = "gpu-screen-recorder-overlay",
    match = { class = "^(gpu-screen-recorder|gsr-ui|Gsr-ui)$" },
    float = true,
    pin = true,
    fullscreen = true,
    border_size = 0,
})

-- Basic cmatrix (F5): fullscreen on the focused monitor
hl.window_rule({
    name = "cmatrix",
    match = { class = "^(cmatrix)$" },
    float = true,
    border_size = 0,
    fullscreen = true,
})

-- Generic floating utility windows (example of using the preset pattern)
hl.window_rule({
    name = "generic-util-1",
    match = { class = "^(pavucontrol|blueman-manager|blueberry.py)$" },
    float = true,
    center = true,
    size = {900, 700},
})

-- Suppress maximize for everything (very useful)
hl.window_rule({
    name = "suppress-maximize",
    match = { class = ".*" },
    suppress_event = "maximize",
})

-- Fix some XWayland drag issues
hl.window_rule({
    name = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

-- Extra polish for cmatrix (pure look, no wallpaper blur bleeding through)
hl.exec_cmd("hyprctl keyword windowrulev2 'noblur,class:^(cmatrix)$'")
hl.exec_cmd("hyprctl keyword windowrulev2 'animation fade,class:^(cmatrix)$'")

-- =============================================
-- TODO / REMAINING
-- The original had many more specific title+class combinations for htop/bpytop/yazi
-- inside kitty, plus several duplicates and "windowrule = match:..." old syntax lines.
-- Add any you still need using the hl.window_rule table form above.
-- Named rules can later be toggled with :set_enabled(false)
-- =============================================
