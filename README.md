# Better display for Omarchy

A redesigned display panel for Omarchy. It replaces the built-in Display panel in the bar and on `Super + Ctrl + D`, keeps everything the built-in panel does, and adds the monitor popup design from [imperative-dots](https://github.com/ilyamiro/imperative-dots):

- a monitor preview that follows the resolution and rotation you pick
- a layout map with every connected display, which you can drag to arrange
- a resolution grid, a refresh rate slider and a rotation dial
- brightness, text size and scale, like the built-in panel
- turning displays on and off

It follows your Omarchy theme and language, and works with horizontal and vertical bars.

![Better display](preview.png)

## Install

```bash
omarchy plugin add https://github.com/ilyamiro/better-display.git --enable
```

Enabling it swaps Omarchy's Display widget for this one in the same bar slot, and `Super + Ctrl + D` opens it.

## Use

Click the display icon in the bar, or press `Super + Ctrl + D`. Scrolling over the icon changes the brightness.

Resolution, refresh rate, rotation and the arrangement of displays wait until you press Apply, so you can try a few before committing. Reset drops them. Brightness, text size and scale change right away.

On the keyboard, the arrow keys or `h` `j` `k` `l` move between controls, Enter picks, `r` rotates, `a` applies, Tab switches to the next bar panel and Esc closes.

## How changes are kept

On Omarchy 4.6 and newer, Apply goes through Omarchy's own monitor commands (`omarchy-hyprland-monitor-resolution`, `-rotate` and `-layout`), which save the change for later sessions.

Omarchy 4.5 has no such commands. There, Apply changes the running Hyprland session only, and the change lasts until Hyprland reloads its config. The plugin never edits your `~/.config/hypr/monitors.lua`.

Brightness, text size and scale use the same Omarchy commands as the built-in panel (`omarchy-brightness-display`, `omarchy-display-text-size` and `omarchy-hyprland-monitor-scaling`), so they are kept the same way.

## Remove

```bash
omarchy plugin remove ilyamiro.better-display
```

Omarchy's built-in Display panel comes back in the same place.

## Dependencies and network use

None beyond Omarchy itself. The plugin reads display state with `hyprctl` and makes no network requests.

## License

MIT. See [LICENSE](LICENSE).
