# ~/.config/hypr — Hyprland Lua Config (Daily Driver)

This is now your primary Hyprland configuration using the native Lua format (Hyprland 0.55+).

## Structure
- `hyprland.lua` — Main entry point
- `conf/` — Split modules (monitors, keybinds, autostart, etc.)
- `colors/` — Dynamic color loading (matugen + wal + fallback)
- `scripts/` — All your custom scripts (still used by the config)
- `hyprlock/`, `shaders/`, `effects/`, etc. — Supporting assets

## Session at Login
- **Hyprland (Lua)** — Uses this directory (`~/.config/hypr/hyprland.lua`)

Legacy conf backups were removed; the old setup lives in the separate GitHub history if needed.

## Testing / Reloading
From inside Hyprland you can usually just save the file — it should hot reload.
For a full restart with this config:
`Hyprland --config ~/.config/hypr/hyprland.lua`

## LSP
Add this to your editor settings for good completion:
```json
{
  "Lua.workspace.library": ["/usr/share/hypr/stubs"]
}
```

This setup was migrated on 2026-05-29. Lua is now the one true config.

## GTA stream stage

Super+S toggles `special:scratchpad` on the right LG (the workstation monitor) only. It does not open on the 55-inch. The stage can be empty. That empty field is the background. Super+Shift+S moves the focused window onto it. Usually that window is the floating Obsidian note. Soundboard, the overlay, and Spotify stay on workspace 6 underneath unless you move them up.

Super+Alt+S runs `studio-desk.sh`. It checks OBS, Spotify, the soundboard, the overlay, and the note, starts any that are down, then puts OBS on workspace 1 (left LG) and the utilities on workspace 6 (right LG). If the note is open, it moves that one window onto the stage.

Waybar is not hidden for you. The 55-inch (LG TV, HDMI) is not turned off for you. Both are reminders. Driving the TV while a stream is up is an extra framebuffer on this APU.

```bash
~/.config/hyprgruv/scripts/stream-check.sh
```

Exit 1 means there is a reminder (TV still scanning out, or Waybar still on the workstation panel). Exit 0 means the checklist is clear. An empty scratchpad is fine. The show itself, including the vault and the soundboard, is the separate project `~/Documents/HorrorShowGTA`. Desk notes are `stream-desk.md` in that repo. The checklist script there is `scripts/stream-check.sh`.

Rules: `conf/windowrules.lua` (`gta-scratchpad-note`, soundboard on workspace 6). Workspace: `conf/workspaces.lua`. Toggle: `conf/keybinds.lua` Super+S.
