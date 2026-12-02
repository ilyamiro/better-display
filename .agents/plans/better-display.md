# Better display

Baselines: Omarchy 4.5.0-3 (VM), Omarchy `quattro` at `874548a`, imperative-dots `.config/hypr/scripts/quickshell/monitors/MonitorPopup.qml` as of `ac28000` (removed from the repo later).

## Goal

Replace Omarchy's Display panel (`omarchy.monitor`) with a plugin that keeps its features (brightness, text size, scale, turning displays on and off, wheel brightness with the OSD, keyboard navigation) and takes the imperative-dots monitor popup design, simplified and about 0.8 times its size.

## Decisions

- `omarchy.clonedFrom: "omarchy.monitor"` in the manifest. Enabling swaps the plugin into the built-in's bar slot, routes the `Super + Ctrl + D` panel binding to it, lets it summon `omarchy.osd`, and removing it restores the built-in.
- Resolution, refresh rate, rotation and arrangement are staged until Apply. Brightness, text size and scale apply immediately, like the built-in panel.
- On 4.6+ (detected with `command -v omarchy-hyprland-monitor-resolution`, `-rotate` and `-layout`), Apply runs those commands, which persist to `$XDG_STATE_HOME/omarchy/monitors/settings`. Scale uses `omarchy-hyprland-monitor-scaling --monitor NAME`.
- On 4.5, Apply sends `hl.monitor` rules through `hyprctl eval` with explicit positions for every display, so displays with `position = "auto"` rules are not re-placed. Changes last until Hyprland reloads, and `monitors.lua` is never written. Scale on the focused display uses `omarchy-hyprland-monitor-scaling`, as the built-in panel does.
- One theme accent, with surfaces mixed from the popup background and text colours instead of the imperative-dots palette roles.
- Mirroring is left out, as it is in the built-in panel.

## Testing

In the VM: a second display comes from `hyprctl output create headless NAME`; a brightness shim in `~/.local/bin` needs the shell launched with that folder first on `PATH`; the 4.6 path is tested by putting the 4.6 `omarchy-hyprland-monitor-*` scripts first on the shell's `PATH`. Remove the headless output, shim and test state afterwards.
