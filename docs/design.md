# The main window: a proposal

**Status: for review.** Nothing of this is built. The screenshots come from a throwaway spike (a
real session of BrewQuiverUICore, drawn with Strata on the CPU) that is not in the repository.

![The single batch of BrewQuiver, with :pale edited to 4.8 kg and :kettle selected](images/main-window-single-batch.png)

*The single batch of BrewQuiver after `SetAmount(:pale, 4.8u"kg")`, `kettle` selected. `✱` and the
orange dots mark the nodes whose results changed in the last step; `⚠` marks a node with a warning.*

## Regions

| | Region | Shows | Reads from UICore |
|---|---|---|---|
| 1 | **Menu bar and toolbar** | File, Edit, View, Brew, Help. Open, Save, Undo, Redo, Arrange, Zoom, Fit. The Undo item reads "Undo Set :pale to 4.8 kg". | `undo_description`, `redo_description`, `canundo`, `canredo` |
| 2 | **Graph** (centre) | The quiver as a layered graph. A card per node: swatch of the beer's color, label, volume and gravity (a lot shows its contents). A band per vessel. Arrows between cards, labelled when the label says something (`Boil 60 min`, `30 g`); a plain transfer has none. | `positions`, `node_summaries`, `arrow_summaries`, `vessel_groups` |
| 3 | **Dock** (bottom) | Tabs. *Vessels* (M1): a table grouped by vessel, with the results of each stage: volume, gravity, ABV, IBU, color swatch, temperature, pH. The lots are a collapsed group, since they have no results. *History* (M2), *Timeline* and *Targets* (M3). | `node_summaries`, `vessel_groups`; `history`; `vessel_bookings`; `Solve`, `solution_rows` |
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

## Decisions for you

1. **The layout above**, with fixed splits first and docking later?
2. **Compact density** by default?
3. **Lots out of the vessels table** (a collapsed group)?
4. **A PrecompileTools workload in M1, not M5**, since the first undo costs 4 s. It needs `PrecompileTools` as a
   dependency, beyond Strata and the BrewQuiver packages, so it needs your OK.
5. **Access to BrewQuiverUICore.jl and BrewQuiver.jl for issues.** This session can reach only this repository.
   The issues I would open: *(a)* `warnings(s)` omits the pH warnings that `NodeSummary.warnings` carries (the status bar
   would say 0 warnings above two `⚠` nodes); *(b)* a precompile workload for sessions, views and commands; *(c)* the
   abstract view types (`Union{Missing, Unitful.Quantity}` fields, `Any` rows in `results_table`), if the WebAssembly work
   does not already cover them. The views will not use `results_table`.
