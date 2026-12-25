# The main window: a proposal

**Status: reviewed; layout approved, with one addition (the style comparison below).** Nothing of this is built. The screenshots come from a throwaway spike (a
real session of BrewQuiverUICore, drawn with Strata on the CPU) that is not in the repository.

![The single batch of BrewQuiver, with :pale edited to 4.8 kg and :kettle selected](images/main-window-single-batch.png)

*The single batch of BrewQuiver after `SetAmount(:pale, 4.8u"kg")`, `kettle` selected. `✱` and the
orange dots mark the nodes whose results changed in the last step; `⚠` marks a node with a warning.*

## Regions

| | Region | Shows | Reads from UICore |
|---|---|---|---|
| 1 | **Menu bar and toolbar** | File, Edit, View, Brew, Help. Open, Save, Undo, Redo, Arrange, Zoom, Fit. The Undo item reads "Undo Set :pale to 4.8 kg". | `undo_description`, `redo_description`, `canundo`, `canredo` |
| 2 | **Graph** (centre) | The quiver as a layered graph. A card per node: swatch of the beer's color, label, volume and gravity (a lot shows its contents). A band per vessel. Arrows between cards, labelled when the label says something (`Boil 60 min`, `30 g`); a plain transfer has none. | `positions`, `node_summaries`, `arrow_summaries`, `vessel_groups` |
| 3 | **Dock** (bottom) | Tabs. *Vessels* (M1): a table grouped by vessel, with the results of each stage: volume, gravity, ABV, IBU, color swatch, temperature, pH. The lots are a collapsed group, since they have no results. *History* (M2), *Timeline* and *Targets* (M3), and *Style* (see below). | `node_summaries`, `vessel_groups`; `history`; `vessel_bookings`; `Solve`, `solution_rows` |
| 4 | **Inspector** (right) | The selected node or arrow: results, arrows in and out, contents. From M2 the same panel holds the forms (amounts, arrow fields, with units). | `node_detail`, `fields`, `parse_value` |
| 5 | **Status bar** | Brew status, counts of nodes, arrows, warnings and changed nodes, what Undo would undo, saved or unsaved. | `status`, `changed`, `warnings`, `isdirty` |

## How the graph and the vessel panels share the window

- **One selection: the session's.** Clicking a card, a table row or a vessel's title calls `select!`, and all of
  them draw `NodeSummary.selected`. Selecting in the table pans the graph to the node if it is off screen.
- **One set of marks.** `✱` (changed) and `⚠` (warnings) come from the same `NodeSummary` in the graph and
  in the table, so they never disagree.
- **One grouping.** The title of a vessel's band and the table's group header are the same
  `vessel_groups` entry.
- **Division of labor.** The graph is for structure and editing (move, connect, delete) and shows two numbers per
  node. The table is for reading all the numbers, as in the terminal's overview.

## The graph, from what the spike showed

- **Positions come from UICore** (`x` is the layer, `y` the slot) and are scaled by the app: 232 × 84 px at 100%,
  with extra space between vessels, because bands in adjacent rows touch otherwise
  ([parti-gyle](images/main-window-parti-gyle.png)).
- **Default zoom is 100%, centered on the selection**; the wheel zooms, dragging empty space pans, *Fit* fits.
  A fitted 45-node quiver is unreadable ([screenshot](images/main-window-parti-gyle-fit.png)), and so is even the
  17-node batch (an 11-layer chain, about 0.5×). So below about 60% the cards become swatch pills without text, and
  large quivers get a minimap (M2/M3).
- **Interaction (M2):** dragging a card is a transaction of `MoveNode` frames (Esc aborts); dragging from a card's right
  edge to another is `Connect`; a right-click menu; Delete. Checked on the core: 30 drag frames are one undo step,
  and the changed set survives undo and redo.

## The style comparison (requested in review)

For the end beer, the numbers set against a BJCP style: **OG, FG, ABV, IBU and color**, next to a **glass filled with
the beer's color**.

- **Where:** a *Style* tab in the dock, for the selected product (the last product when none is selected), and a small
  version (glass and a one-line verdict) at the top of the inspector when a product is selected.
- **Horizontal range bars**, not dials. Five parameters in a row share one scale of reading, the labels and values fit
  at the ends of each bar, and it is cheap to draw on the CPU and on the web. Each row is the style's range as a
  band, with the beer's value as a marker: green inside, amber just outside (within 10% of the range's width), red
  beyond; the number and the range are written out, so color is never the only signal. A dial wastes space and is
  harder to compare across five rows.
- **The glass** is a vector path (a pint shape with a head), filled with UICore's `color` of the product (`#rrggbb`),
  so it needs nothing beyond what the node summary already gives. The color bar can also show the SRM scale as a gradient
  behind the band.
- **Choosing the style:** a drop-down in the tab (a style category and name), kept with the quiver in the nodeview
  `"note"`/`app.` keys, so no change to the `.quiver.json` format is needed; to be confirmed when I build it.

```
 ┌ Style: 21A American IPA ───────────────────────────────┐
 │   ___      OG   1.056 ├────▇▇▇▇▇▇▇▇──●───┤  1.056-1.070 │
 │  |~~~|     FG   1.010 ├────▇▇▇▇▇▇──●─────┤  1.008-1.014 │
 │  |###|     ABV  6.0 % ├──▇▇▇▇▇▇▇▇▇──●────┤  5.5-7.5 %   │
 │  |###|     IBU  52    ├──▇▇▇▇▇▇▇▇▇▇▇──●──┤  40-70       │
 │   \_/      SRM  6.8   ├─▇▇▇▇▇▇▇▇──●───────┤  6-14        │
 └─────────────────────────────────────────────────────────┘
```

**What it needs from outside the app** (the app does not hold brewing data or the comparison rule): the BJCP style
data (names, and ranges of OG, FG, ABV, IBU, SRM) and a way to ask whether a value is in range. BeerJSON has the schema
for a style (`StyleType`), but none of these packages has the BJCP data. Proposal: UICore's catalog (or BrewQuiver) provides
`styles()` and a `StyleCheck` for a product's summary, and the app only draws it. Until then the spike can use a small
hard-coded table, never committed. *The BJCP guidelines' license needs checking before the data is bundled.*

## Alternatives considered

- **Terminal-style overview or drawing, toggled.** Loses the link between the picture and the numbers.
- **Docking** (Strata's `DockSpace`: tabs, splits, saved layouts). More flexible; I propose fixed, draggable splits
  for M1 and docking only if you want it.
- **Standard density** (19 px text) instead of compact (16 px). Compact shows more of the quiver; the density is a
  Strata setting and can be a preference.

## Measured on the spike

On the CPU renderer, 1440 × 900, no GPU; Strata reports 0 B allocated per frame.

| | |
|---|---|
| warm frame, 17 / 45 nodes | 1.5 / 2.6 ms to build, 3.4 / 4.0 ms to rasterize |
| `using Strata, BrewQuiverUICore` | 1.2 s |
| first `open_session` (read and brew) | 9.0 s |
| first `positions`, `node_summaries`, `arrow_summaries` | 2.8 s, 1.7 s, 1.8 s |
| first edit, first **undo** | 2.5 s, **4.1 s** |
| warm edit with rebrew | 0.08 ms |

Frames are cheap; what is slow is the first use of each code path. Without a precompile workload, the first Ctrl+Z
freezes the window for 4 s.

## Decisions

Answered in review: the layout as proposed (fixed splits first, docking later); compact density by default; lots as a
collapsed group; `PrecompileTools` as a dependency with a workload in M1; and the issues in UICore and BrewQuiver.

Still open:

- **Bars or dials** for the style comparison: bars proposed above; say if you prefer a dial.
- **Where the BJCP data lives** (UICore's catalog, BrewQuiver, or a new package), and its license.
- **Access to BrewQuiverUICore.jl and BrewQuiver.jl** for this session: the issues below still have to be opened,
  and this session reaches only this repository.
  *(a)* `warnings(s)` omits the pH warnings that `NodeSummary.warnings` carries; *(b)* a precompile workload for sessions,
  views and commands; *(c)* the abstract view types, if the WebAssembly work does not already cover them;
  *(d)* BJCP styles and a style check (above).
