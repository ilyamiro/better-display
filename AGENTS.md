# better-display — agent guide

An Omarchy shell plugin (`ilyamiro.better-display`) that replaces Omarchy's built-in Display panel (`omarchy.monitor`) through `omarchy.clonedFrom` in `manifest.json`. The visual design comes from the monitor popup in imperative-dots (`ilyamiro/imperative-dots`).

## Layout

- `BarWidget.qml`: the bar button, panel state, Omarchy and Hyprland commands, keyboard model and layout
- `display/Model.js`: pure helpers for parsing `hyprctl monitors all -j`, picking resolutions, refresh rates and scales, arranging displays, and building `hl.monitor` rules. Tested by `tests/model.test.js` (`node --test tests/model.test.js`)
- `display/*.qml`: the preview, layout map, rotation dial, slider, pill and dot grid
- `i18n/<lang>.json`: one catalog per Omarchy language

## Rules

- Follow Omarchy's plugin rules (`default/agents/skills/omarchy-make-plugin/SKILL.md` in Omarchy):
  - strings in `i18n/<lang>.json` via `Commons.Translations`
  - `Text.PlainText` for any untrusted text
  - durations via `Style.duration()`
  - `Commons.Color` for theme colours
- Keep 4.5 and 4.6 working: on 4.6 Apply uses `omarchy-hyprland-monitor-resolution`, `-rotate` and `-layout`. On 4.5 it sends `hl.monitor` rules through `hyprctl eval` and never writes `monitors.lua`.
- Every value that reaches `hyprctl eval` goes through `Model.monitorExpr`, which validates each field.
- No symlinks anywhere in the repo, because `omarchy plugin validate` rejects them.
- Never hardcode visible text. UI strings use sentence case.
- Never leave explanatory comments or change markers in edited files.
- Conventional one-line commit messages (`feat:`, `fix:`, `refactor:`, …) with no AI attribution.
- Test in the Omarchy VM, never on the host session.

## Plans

`.agents/plans/` holds implementation plans with their baseline commits. Re-verify referenced paths against the current Omarchy sources before acting on one.
