# Upstream provenance

- Upstream: https://github.com/hyprwm/hyprland-plugins
- Path: hyprbars/
- Vendored from tag: v0.57.0 (d2427d4d15b36df40468f5a58bbd67cdba19835d)
- Date: 2026-10-20
- Built against installed Hyprland 0.57.2 headers (commit 11cbc6c577b84ffb1edf4df3fc5b6128c3ae6947)

## Why this pin

Hyprland 0.57 changed `IPassElement::discard()` to take a `Render::CRenderContext`. The v0.56.0
hyprbars binary still referenced the old no-argument symbol, so `hyprctl plugin load` failed
and Alt+W could not enter hyprbars mode.

v0.57.0 compiles cleanly against the system 0.57.2 headers and loads in this session.
Later hyprland-plugins commits ("chase hyprland", Nov 28 2026 and after) target newer
Hyprland than 0.57.2. Do not vendor `main` until Hyprland itself moves.

When upgrading Hyprland, re-vendor from the matching hyprland-plugins tag and rebuild
`/var/cache/hyprpm/$USER/hyprplug/hyprbars.so`. `hyprpm` is a separate package as of
Hyprland 0.57 (`sudo pacman -S hyprpm`); without it, login cannot rebuild the plugin.
