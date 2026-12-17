# CSS review (2026-12-17)

Two style engines are in the platform. The IDE's style sheet reaches both, through a bridge.

| | Engine A: `Vcl.Styles` | Engine B: `Vcl.Style` (`TStyleManager`) |
|---|---|---|
| Sheets | `RegisterAppStyle`, `SetAppStyleText` (the IDE's `data\ide.css`), form sheets | `TStyleManager.LoadFromText`, presets, the built-in `Vcl.StyleDefaults`; the application's sheet by the bridge |
| Language | CSS cascade: `var()`, `light-dark()`, `:root`, `::part`, combinators, `transition`, `opacity`, CSS Color 4/5 | simpler: type (`TButton`), `.class`, `::part`, state; tokens `token()` and `Theme()` |
| Used by | `Vcl.Base.*` (forms, title bar, image, the designer) | 84 units: Button, Label, Edit, ListBox, Panel, PageControl, Grid, ... |

## The bridge

`Vcl.Themes.ApplyPlatformTheme` takes `Vcl.Styles.ForeignStyleText('SC')` - the application sheet's rules whose type is an SC
control (`Button`, `Label`, ... registered by `RegisterForeignStyleTypeNames`), or a class alone - and loads them into engine B
with the type written `TButton`. So `Button.update-now { ... }` in `ide.css` does apply to the SC button.

What the bridge does not carry: rules with more than one class, more than one state, an `#id`, a combinator, or a compound
selector. `:root` rules are not rules either; the font of `:root` goes by `AppRootFont` (below).

## What did not work, and now does

- **Parser** (engine B): `font-weight` (bold, 100-900), `text-decoration`, `border` (shorthand), `border-style`, `opacity`
  (number or percent), `text-align`, `caret-color`, `cursor`, `transition` (accepted; the controls fade states themselves),
  `padding` with one to four values. `height`/`width` are not style: they say so in the log.
- **`font-family`** took the whole list as one name (`"Segoe UI", sans-serif` is no font, the default came instead). Now the
  first family, quotes off; `sans-serif`, `serif`, `monospace` become Segoe UI, Times New Roman, Consolas.
- **Fonts in the controls**: only 8 of the 84 units read the style's font. Now the canvas is given the style's font before
  each paint (`TD2DCanvas.SetStyleFont`) and every `SetFont` call of the control yields to it.
- **`:root` font** (`font-family`, `font-size` of the application's sheet) reaches the controls whose `Font` is untouched (name
  the system font, size the control's default). The built-in sheet's 13px is not carried: it would grow every SC control
  from 9pt to 10pt.
- **Drawing**: the button reads the style's radius (order: `Radius` property, the style, the size preset), bold and padding; the
  label reads underline, strike-out, `text-align` (when `Alignment` is the default) and left/right padding; the edit reads
  `caret-color`; every control is painted in a layer when `opacity` < 1; `cursor` is the pointer shape when `Cursor` is not set.
- **Units**: `font-size` is px in both engines: engine B converts to points (px x 72 / 96; a bare number is px; `pt` is kept).
  `.text-sm` and the other utility classes now have their true size.
- **Grid**: `TGrid::header` and `TGrid::item` set the part font (family, size, bold, italic) for the header and filter row, and the rows, group rows, footer and filter panel; `TGrid::line` `border-width` is the width of the cell lines.
- **Edit**: `padding` (left/right) and `text-align` (when `Alignment` is the default) are drawn.

## Still open

- The IDE sets `--sc-radius-*: 0` and `GD2DSquareCorners`: the look is flat by decision, so `border-radius` has no effect there.
- The button's `text-align` and underline are read but not drawn (the icon and text share one layout).
- The tree, list, tabs, scheduler and other complex controls: whether each one reads its part fonts is not checked one by one.
- The chart takes its colors from the theme tokens (`--sc-chart-*`) and its fonts from `layout.Css`; the series palette stays out of the theme on purpose (see `TChart.ThemeColors`).
- The `TGraphicControl` takes the normal state's font only (no hover/pressed font).
- Tests: `IdeSelfTest` checks that the properties are parsed (`css reaches SC controls: ...`); nothing compares a picture.
