# The main window: a proposal

**Status: reviewed; layout approved, with one addition (the style comparison below), built after milestone 3.** The screenshots come from a throwaway spike (a
real session of BrewQuiverUICore, drawn with Strata on the CPU) that is not in the repository.

![The single batch of BrewQuiver, with :pale edited to 4.8 kg and :kettle selected](images/main-window-single-batch.png)

*The single batch of BrewQuiver after `SetAmount(:pale, 4.8u"kg")`, `kettle` selected. `✱` and the
orange dots mark the nodes whose results changed in the last step; `⚠` marks a node with a warning.*

## Regions

| | Region | Shows | Reads from UICore |
|---|---|---|---|
| 1 | **Menu bar and toolbar** | File, Edit, View, Brew, Help; at the right end of the menu bar, the name (BrewQuiver), the version (that of `Project.toml`) and the GitHub mark, a link to the repository (the mark alone in a narrow window). Open, Save, Undo, Redo, Arrange, Zoom, Fit. The Undo item reads "Undo Set :pale to 4.8 kg". | `undo_description`, `redo_description`, `canundo`, `canredo` |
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
the beer's color**. Dials were asked for; this is a spike of them, drawn with Strata on the CPU from the real
`bottles` node of the single batch against *illustrative* pale-ale ranges (not data to ship):

![A glass of the beer and five dials: OG, FG, ABV and color inside the style, IBU below it](images/style-dials.png)

- **Where:** a *Style* panel under the tabs of the dock (always shown; first drawn as a fourth tab, moved on review) for the selected product (the last product when none is selected), and a small
  version (glass and a one-line verdict) at the top of the inspector when a product is selected.
- **Each dial** is a 270° gauge: the grey track is the scale, the colored arc is the style's range, the marker is the
  beer. Green inside, amber within 10% of the range's width outside, red beyond; the number and the range are written
  out, so color is never the only signal. The line under the title says which are out of range, in words.
- **The glass** is the maintainer's own drawing ([`images/glass.svg`](images/glass.svg)): its four paths (the glass,
  the foot, the beer, the foam) are flattened to polygons and filled by scanline, since the shapes are not convex
  and Strata's path fill takes convex ones only. The beer is filled with UICore's `color` of the product
  (`#rrggbb`), so the drawing's two fixed beers (amber and pale) are not needed, and nothing beyond the node summary
  is required. The path data becomes constants in the code, so the web build needs no SVG parser.
- **What the spike showed:**
  - It reads well, and the glass next to it makes the color dial almost redundant for a first look.
  - A fixed scale squeezes narrow ranges: the IBU and color arcs are slivers, and their markers sit on the track's
    end. Proposal: the scale of each dial is the style's range with half its width on each side, not an absolute axis
    (the scale's ends are labeled anyway).
  - Five dials need about 200 px of height, so the *Style* tab is taller than the Vessels table (a dock the user can
    resize, or the tab opening as a panel over the graph). Horizontal range bars would need about 150 px and are the
    fallback if that is too much.
- **Choosing the style:** a drop-down in the tab (a style category and name), kept with the quiver in the nodeview
  `app.` keys, so no change to the `.quiver.json` format is needed; to be confirmed when I build it.

**As built in 0.0.1** (the Style panel, under the tabs of the dock). *In 0.0.2 this panel became
[the inspector](#the-inspector-at-the-foot) at the foot of the window, with the detail of the selection beside the dials, and it compares any node, not only the
end beer — see [the revised layout](#the-desktop-layout-revised-002) below; the rest of what follows still holds.*

- The data and the rule come from UICore (`BJCP_STYLES`, 110 styles of the BJCP 2021 guidelines, and `style_check`); the app
  only draws. The style chosen for a product is kept in its view under `app.style` (the id, e.g. `"18B"`), the
  convention UICore documents for a frontend's own keys, so the `.quiver.json` format does not change; it is a step of
  the history and is saved with the file.
- The product is the selected one, else the last. The tab says which style, "for bottles", and in words what is outside
  it ("Outside the style: IBU low."). A style with no fixed ranges (the specialty ones, 28 to 34) shows the numbers and
  says so. The chooser is a popover with a search over names, categories and ids.
- The dials are as proposed, with the scale of the style's range plus half its width on each side, stretched to hold the
  beer; smaller than the spike (the glass 132 px, a dial about 165 px wide) so the panel takes about 190 px and
  the graph keeps its room. The name and the range are under each dial, not inside it. The glass is the
  maintainer's drawing, flattened to polygons by `tools/flatten_glass.jl` into `src/glass_data.jl` (so the code that
  draws it needs no SVG parser) and filled by scanline with the product's color.
- OG and FG are shown in the gravity unit of the preferences (sg, °P or Brix) and the color in theirs (SRM, EBC or °L), the
  style ranges converted with the same equivalence as the rest of the app; ABV is in % and IBU as they are.

## A narrow window (a phone)

*0.0.2 replaced one panel at a time with the two regions of a wide window; see
[the revised layout](#the-desktop-layout-revised-002). What a narrow window drops is still as follows.*

Under 900 logical pixels of width the window shows one panel at a time, so that nothing is squeezed:

- the toolbar keeps its icons and drops the labels and the file name;
- under it, tabs choose the panel: **Graph** (the default), **Table** (the vessels), **History**, **Timeline** and
  **Style** (the comparison with a BJCP style, with its dials);
- with something selected, the inspector is a sheet under the graph or the table (45% of the height), with a Close
  button that clears the selection; nothing else of the wide layout changes (the menus, the status bar, the dialogs);
- in the browser, one finger is the mouse (a tap clicks, a drag pans the graph or moves a card) and two fingers moving
  up or down are the wheel (they scroll a list and zoom the graph).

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

Answered in review: dials for the style comparison (tried above); the layout as proposed (fixed splits first, docking later); compact density by default; lots as a
collapsed group; `PrecompileTools` as a dependency with a workload in M1; and the issues in UICore and BrewQuiver.

Still open:

- **Where the BJCP data lives** (UICore's catalog, BrewQuiver, or a new package), and its license.
- **Access to BrewQuiverUICore.jl and BrewQuiver.jl** for this session: the issues below still have to be opened,
  and this session reaches only this repository.
  *(a)* `warnings(s)` omits the pH warnings that `NodeSummary.warnings` carries; *(b)* a precompile workload for sessions,
  views and commands; *(c)* the abstract view types, if the WebAssembly work does not already cover them;
  *(d)* BJCP styles and a style check (above).


# The desktop layout, revised (0.0.2)

**Status: built.** The screenshots are of the application, made with `julia --project tools/screenshots.jl`.

Asked for after v0.0.1 and revised in several rounds of review. What it comes to: the lots get a tab of their
own, first, with what each gives to the beer; the quiver moves under the tabs; **the glass and the dials get a
column of their own** beside the tabs, about a compartment rather than about the selection; and the foot of the
window becomes **the inspector**, spread across the width, with a drawing of what the selected lot holds.

![The layout, wide](images/layout-wide.png)

*1440 × 900, the single batch, nothing selected: the glass is on the bottles and the inspector says so.*

## The regions, top to bottom

| | Region | Height (1440 × 900) |
|---|---|---|
| 1 | **Menu bar**: File, Edit, View, Help, the theme button and the GitHub mark at its right end | 34 |
| 2 | **The head**, two columns. At the left three rows: the **brew's line**, the **toolbar**, the **tabs**. At the right, beside all three, the **logo** with the version under it | 28 + 46 + 32 = 106 |
| 3 | **The panel of the tab**, and **the glass and the dials** in a column beside it | 248, dragged |
| 4 | **The quiver**, under a `QUIVER` rule | the rest, about 270 |
| 5 | **The inspector** along the foot | about 190 |
| 6 | **Status bar**, unchanged | 26 |

The boundary between 3 and 4 is a **draggable split** (`begin_split!` of Strata), so a long table and a large
quiver each get their turn. **Each tab keeps its own split**, and opens where it suits: a table or the history
wants less room (0.46 of the body, about five rows) than the timeline (0.66), which is drawn row by row and has
nowhere to put what does not fit.

The **toolbar does not repeat the menus**: Save is File → Save, Undo and Redo are Edit → Undo and Edit → Redo.
What is left acts on the quiver and on the camera, where a button saves a trip to a menu: *Add lot*, *Delete*,
*Add a stage*, *Arrange*, *Zoom in*, *Zoom out*, *Fit*, and then the file name.

## The glass and the dials

A column 436 wide beside the panel of the tabs: the compartment and its style above, the verdict and the
chooser under it, and below them the glass with **OG, FG and ABV over the bitterness and the colour**. Five
dials in a row would be too thin to read in a column, so they go three and two.

![The kettle in the glass, and its detail at the foot](images/layout-selected.png)

**It is not about the selection.** It opens on the **topmost of the last compartments that hold a liquid** — the
first bottling of a parti-gyle rather than the last — and it moves only when the user picks another in its own
selector, or selects a compartment that holds a liquid anywhere in the window. Selecting a lot, or a vessel still
empty, leaves it where it was: a malt has no vital statistics, and emptying the glass every time one is inspected
would be a worse reading of the brew than keeping the last good one.

Its **selector** lists only the compartments that hold a liquid, each under its vessel. A lot is left out even
when it is a liquor, and so is a compartment that is still empty. Picking one moves the glass and nothing else:
the selection, and so the inspector at the foot, stays where it was.

![The selector: the compartments that hold a liquid](images/layout-nodes.png)

`style_check` reads a node summary, so it takes any compartment, and **a measure the brew leaves without a number
shows `–` on that dial alone**. A vessel in the middle of the brew answers honestly: the kettle above has not
fermented, so its final gravity is its original gravity and its ABV is zero, and the dials say so in red.

The **colour is read in EBC**. Everything else in the application is metric, and so is the brewing it is for; the
preferences still offer SRM and degrees Lovibond, and the dial, the table and the ranges follow whichever is
chosen.

## The style, from the start

The panel is never empty for want of a style. The app runs UICore's `style_check` over the 110 BJCP styles and
shows the **closest**: the least average distance outside the ranges, counting only the measures the style fixes.
It is worked out **for the beer of the quiver**, not for the compartment on show, and then used for whatever
compartment the user looks at. That way a vessel in the middle of the brew is read against where the beer is
going — the kettle against the target of the beer, not against the style its unfermented wort happens to sit
nearest — and the dials do not change style as the user looks around. It is marked *closest match — not saved*:
nothing is written to the file and no step goes into the history until a style is chosen in the chooser, which
works as before. A style chosen for a node is kept in that node's own view (`app.style`), the convention that key
already follows, so the `.quiver.json` format does not change.

## The inspector at the foot

What is selected, spread across the width instead of stacked in a column: a **drawing of what a lot holds**, then
its name and the fields that can be typed, then its results, its arrows and its contents, each in a column that
scrolls on its own. Nothing is selected means it says so. It is always there, so there is nothing to open: a
single click selects, and the graph, the tables and the inspector all follow the session's one selection.

![A lot of malt: grains in its own colour](images/layout-dry.png)

The drawing is a small still life, 120 wide, in `src/ingredient_art.jl`, built from Strata's paths and circles at
any size — nothing to flatten and nothing to load:

![Every form, drawn](images/ingredient-forms.png)

*`grain`, `sugar`, `extract`, `fruit`, `cone`, `pellet`, `extract_hop`, `dry`, `slurry`, `salt`, `acid`,
`water`, each in the box the inspector gives it (`julia --project tools/screenshots.jl ingredient-forms`).*

The drawing comes from UICore's `lot_form` (0.0.13), one of a closed set of symbols the views can switch on:

| `lot_form` | Drawn as | Colour |
|---|---|---|
| `grain`, `fermentable` | a handful of grains | **the one UICore gives the lot** |
| `sugar` (a sugar or a dry extract) | a pile of powder | the lot's, else cream |
| `extract` (a syrup, a honey, a juice) | droplets | the lot's, else cream |
| `fruit` | berries on their stalks | the lot's, else berry red |
| `cone` (whole, wet or a plug) | cones, with their scales | hop green |
| `pellet` (pellets or powder) | stubby cylinders, with their grain | hop green |
| `extract_hop` | droplets | a darker hop green |
| `dry` (dry yeast) | a pile of powder | cream |
| `slurry` (liquid, a slant, the dregs) | cells, budding | cream |
| `salt` | a pile of powder | white |
| `acid` | droplets | pale yellow |
| `water` | droplets | blue |
| `none` | nothing | |

Several forms share a drawing and are told apart by their colour — a sugar and a salt are both a pile, an acid
and a liquor both droplets — so the still lifes stay few while the reading stays honest. A lot of a fermentable
is drawn in the colour of its card in the graph, which is how a pale malt and a crystal read apart at a glance.

`none` covers a stage, a product, an arrow and a lot of several things: no ingredient, so nothing is drawn and
the room goes back to the text.

Strata fills a path as a fan of triangles from its first point, which refuses an outline that is not strictly
convex and leaves a seam along every triangle's edge where it accepts one. The still lifes and the glass fill by
scanlines instead (`src/shapes.jl`), in one flat colour.

## The Lots tab

First of the tabs, and the lots no longer appear as a collapsed group at the end of the vessels table.

| Lot | Type | Quantity | Goes to | Color | Gravity | Bitterness |
|---|---|---|---|---|---|---|
| `pale` — 4.50 kg Pale ale malt | Fermentable | 4.50 kg | mash | 43% | 91% · 50.3 points | |
| `crystal` — 300 g Crystal 60 | Fermentable | 300 g | mash | 57% | 6% · 3.1 points | |
| `goldings` — 50 g East Kent Goldings | Hop | 50 g | kettle, kettle | | | 100% · 20.6 IBU |
| `yeast` — 1 × English ale | Culture | 1 | fermentor | | | |
| `strike_water` — 16.0 L | Water | 16.0 L | mash | | | |

- **Type** is UICore's `amount_role` of the lot's contents: `Fermentable`, `Hop`, `Culture`, `Agent` (a salt or an
  acid), `Water` for a liquor, `Mixed` for a lot of several things. `Culture` is BrewQuiver's own word for a yeast
  or a bacterium, and the one to use.
- **Quantity** is the amount in the unit of its role, as the inspector shows it; a liquor is shown by its volume.
- **Goes to** is what the lot feeds, from the arrows.
- **Color**, **Gravity** and **Bitterness** are what the lot gives to the beer, from UICore's `lot_contributions`
  (0.0.12): its share of the colour units, of the extract behind the original gravity with the points it carries,
  and of the iso-alpha acids with the IBU it carries. **A cell is blank where the measure does not apply** — the
  bitterness of a malt, the gravity and the colour of a hop, all three for water and for yeast — so that nothing
  reads as a zero that is really a silence. A fermentable that reaches the beer and gives it nothing does show
  `0%`: the priming sugar against the colour of the bottles.

The beer the shares are of is the same compartment the glass opens on, the topmost of the last ones that hold a
liquid, so that an empty stage added at the end of the quiver does not become the beer and take every share to
nothing. In a parti-gyle each beer has its own shares and the table shows that one's.

![The parti-gyle: the lots of a 45-node quiver](images/layout-parti-gyle.png)

## The logo panel

The logo is [`images/logo.svg`](images/logo.svg), flattened to coloured polygons by `tools/flatten_logo.jl` beside
`tools/flatten_glass.jl` into `src/logo_data.jl`, so that the web build needs no SVG parser and the standalone
bundle no file. The drawing's nine paths become nine polygon sets — 52 subpaths, 5132 vertices — each filled
even-odd over its subpaths (the counters of the letters and the hole of the Q are holes), with the colours of the
drawing. The spans of the scanlines are worked out once per size and kept (`LogoSpans` in `src/logo.jl`): five
thousand vertices are too many to scan on every frame.

Its column is 190 wide and stands beside all three rows of the head — the brew's line, the toolbar and the tabs —
with the version of the package under the drawing. The name and the version leave the menu bar, which keeps the
theme button and the GitHub mark.

## The brew's line

The brew, the author and the date, each beside its name, on one line, and **still empty**. BrewQuiver 0.0.23
gave a quiver somewhere to keep them (`brewname!`, `brewauthor!`, `brewdate!`), but UICore does not surface
them yet: the app has no view to read and no command to write, and reaching into BrewQuiver from here is what
CLAUDE.md rules out. [BrewQuiverUICore.jl#53](https://github.com/JuliaBrewing/BrewQuiverUICore.jl/issues/53)
asks for the view, the commands and for the import to keep what BeerJSON already carries; the line fills when
it answers.

## A narrow window

![The Lots tab over the quiver, 412 × 915](images/phone-lots.png) ![The Inspect tab](images/phone-inspect.png)

Putting the quiver under the tabs leaves a narrow window with six panels and five tabs' worth of room, so **a
narrow window takes the same two regions as a wide one** — the tabs above, the quiver below — instead of one panel
at a time. The tabs are the five there were, with *Inspect* in the place of *Style*. The structure is then the
same code for both.

There is no room for a second column, so on a phone the glass and the dials live on the *Inspect* tab, which
**takes the whole body**: the glass, the dials and the detail do not fit over the quiver as well, and the quiver
is a tap away on any of the other four tabs.

What a narrow window drops: the labels of the toolbar, the author and the date of the brew's line, the version
under the logo (which keeps only the drawing, beside the toolbar, where the one-line brew's row is too short for
it), the drawing of the ingredient, the last four columns of the Lots tab, and some of the status bar.

## Still open

- The brew's name, author and date, which wait on a view and commands in UICore
  ([BrewQuiverUICore.jl#53](https://github.com/JuliaBrewing/BrewQuiverUICore.jl/issues/53)); and, once they can
  be typed, whether the date is the brew day or the day the file was written.
- Whether a drawing should say how much there is of it — three grains for 300 g and a heap for 5 kg — or stay
  the same whatever the amount, as it does now.
