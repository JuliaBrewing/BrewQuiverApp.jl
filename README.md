# BrewQuiverApp.jl

[![App](https://img.shields.io/badge/App-online-orange.svg)](https://juliabrewing.github.io/BrewQuiverApp.jl/) [![CI](https://github.com/JuliaBrewing/BrewQuiverApp.jl/actions/workflows/ci.yml/badge.svg)](https://github.com/JuliaBrewing/BrewQuiverApp.jl/actions/workflows/ci.yml) [![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT) ![GitHub repo size](https://img.shields.io/github/repo-size/JuliaBrewing/BrewQuiverApp.jl)

The graphical interface of [BrewQuiver.jl](https://github.com/JuliaBrewing/BrewQuiver.jl): a
standalone desktop application and, from the same view code, a static web version that runs the engine
in the browser. Both are built with [Strata.jl](https://github.com/dustinthomas/Strata.jl).

This package is **under development** and not registered. It takes BrewQuiver and
[BrewQuiverUICore.jl](https://github.com/JuliaBrewing/BrewQuiverUICore.jl) from GitHub through the
`[sources]` of `Project.toml` (Julia 1.12 or later, as Strata needs it).

| milestone | |
|---|---|
| 0 | setup, and the [design of the main window](docs/design.md) |
| 1 | a read-only viewer of `.quiver.json` files |
| 2 | editing, undo and redo |
| 3 | files, preferences, targets, timeline |
| 4 | the web build (done) |
| 5 | a standalone desktop bundle (not started) |

## Layers

```
BrewQuiver          the engine: quivers, brewing, files
BrewQuiverUICore    sessions, commands, undo and redo, view data, parse and format, layout
BrewQuiverApp       the Strata views of that view data, and the entry points
```

All the brewing and all the editing are in the layers below: the app displays the view data of a UICore
session and sends it commands.

## The viewer (milestone 1)

![The single batch of BrewQuiver in the viewer, kettle selected](docs/images/viewer-single-batch.png)

Opens a `.quiver.json` file and shows the quiver: the tabs of the dock over the graph, which has a band for each
vessel (a card per node with its volume and gravity, arrows labeled with what they do), the glass and the dials
beside the tabs, and the inspector along the foot. The *Lots* tab lists the ingredients with their type, their
amount, what each feeds and what each gives to the beer — its share of the colour, of the gravity and of the
bitterness; the *Vessels* tab the stages of each vessel with their results. A click on a card, an arrow or a row selects it, in the graph, the tables
and the inspector at once; dragging pans, the wheel and `+`/`-` zoom, `0` fits the whole quiver, Esc clears the
selection. The split between the tabs and the graph is dragged, and each tab keeps where the user left it. Editing comes in milestone 2, and the file dialog with saving in
milestone 3, so for now the file is the argument of `run`.

## Editing (milestone 2)

![Editing the amount of a lot: the changed nodes are marked](docs/images/editor-amount.png)

Everything goes through the commands of BrewQuiverUICore, so every edit is undone and redone with the rest.

- **Amounts and fields**: the amount of a lot, and the fields of an arrow, are text fields in the inspector. Enter
  applies, Esc gives the old text back. A number without a unit is read in the unit shown (`5` in place of `4.8 kg` is
  5 kg); `5 lb` works too. A refused edit (a negative amount, a fraction above 1, a number that is not one) leaves the
  quiver as it was and says why in the status bar. The nodes whose results changed are marked `✱` in the graph and the table.
- **Ingredients**: *Add lot* (the toolbar, the Edit menu, Ctrl+N) opens a picker with a search over the catalog, the starter
  library and what the quiver already uses; so does *Change the ingredient…* for the selected lot. Water and an empty stage
  are added from the same place.
- **Moving**: dragging a card moves it, and the whole drag is one step of the history; Esc in the middle drops it. *Arrange*
  lays the quiver out again, as one step.
- **Connecting and deleting**: dragging from the dot on the right of the selected card to another card connects them with a
  plain transfer; Delete removes the selected node or arrow (a node the quiver cannot brew without is refused, and says so).
- **Undo and redo**: the toolbar, the Edit menu (which names the step), Ctrl+Z, Ctrl+Y or Ctrl+Shift+Z. The *History* tab lists
  the steps, the undone ones dimmed.

![The ingredient picker](docs/images/editor-picker.png)

## Files, preferences, targets and the timeline (milestone 3)

![The timeline of the parti-gyle](docs/images/timeline.png)

- **Files** (File menu; Ctrl+O, Ctrl+S, Ctrl+Shift+S, Ctrl+Q): new from one of UICore's templates, open, save, save as,
  and import of a BeerJSON recipe (a document with several recipes asks which one). The desktop asks for files with the operating system's dialog (`zenity` or `kdialog` on Linux, `osascript`
  on macOS, PowerShell on Windows), and with Strata's own dialog in the window where there is none; a file that is missing, not a quiver or not writable is a message in the status bar and the open quiver
  stays. Starting a new quiver, opening, importing, quitting or closing the window with unsaved changes asks to save,
  discard or cancel.
- **Preferences** (View menu, Ctrl+,): the units quantities are shown and typed in, kept in UICore's configuration file
  (`units_path()`, shared with the other frontends), and the models the quiver is brewed with (bitterness, color,
  alcohol, gravity), each change a step of the history. A bare number typed in a field is read in the unit of its role:
  `10` over `9.92 lb` of malt is 10 lb.
- **Solve for a target** (Edit menu): reach an original gravity, volume, bitterness, color, ... at a node by changing all
  the fermentables together (every lot UICore calls a fermentable, the priming sugar too, for now), one lot, or a field
  of an arrow; one undoable step, and the report says what was reached.
- **Carbonation** is in `volsCO2` (UnitfulBrewing 0.2.0 split the dissolved gases: plain `vols` is now a volume of
  dissolved gas of any kind, and the engine refuses a carbonation level in it). The unit strings do not change: the app
  shows `vols`, reads `2.4 vols`, `2.4 vol` or `2.4 volsCO2` as the same level, and the solver's goal `vols` (or `g/l`)
  is that unit; BeerJSON files and quivers keep writing `"vols"`, which means volumes of CO₂.
- **Timeline** (the third tab): when each vessel is busy, a bar per node on a time axis; clashes in red; clicking a bar
  selects the node.
- **The glass and the dials** (the column beside the tabs, always shown): a glass of the liquid, and OG, FG and
  ABV over the bitterness and the colour, comparing one compartment with one of the 110 BJCP styles. It is not
  about the selection: it opens on the last compartment that holds a liquid and follows you when you select
  another, so looking at a lot does not empty it; its own selector lists the compartments that hold a liquid.
  With no style chosen, the closest to the beer is shown and marked *closest match — not saved*; a search chooses
  one, kept in the file (`app.style` in that node's view, no change to the format). The colour is read in EBC.
- **The inspector** (along the foot, always shown): a drawing of what the selected lot holds — grains in the
  colour of the malt, a pile for a sugar or a salt, cones or pellets for a hop, cells for a liquid culture,
  berries for a fruit, droplets for a liquor or an acid — then its name and the fields that can be typed, then
  its results, its arrows and its contents, each in a column of its own.
- **Help** (F1): the keyboard shortcuts.

![Solving for a gravity](docs/images/solve.png)

![The kettle in the glass, and its detail at the foot](docs/images/layout-selected.png)

## The web version (milestone 4)

Online at <https://juliabrewing.github.io/BrewQuiverApp.jl/> (Chrome or Edge, a phone too); built and deployed by
`.github/workflows/pages.yml`, which also builds it — without deploying — for a pull request that touches
`src/`, `wasm/` or `Project.toml`, because the tests of `ci.yml` run on the CPU and never compile for
WebAssembly. To build it here:

```bash
julia --project=wasm wasm/build.jl      # about 20 minutes: the whole frame to WebAssembly (Julia 1.12)
bash wasm/make_site.sh                  # wasm/build/web/index.html, the atlas and the sample quiver
node wasm/test/smoke_chrome.js          # opens it in Chromium, selects a lot and edits its amount
```

Serve `wasm/build/web` over HTTP (Chrome or Edge: WasmGC). The same views run in the browser, with the engine
compiled alongside; opening a quiver or importing a BeerJSON recipe is a file chooser (a document with several recipes asks which one),
saving downloads the file, and the preferences are kept in the browser's storage. What differs from the desktop: no
file dialogs of the operating system (the browser's own), no ingredient library for an imported recipe, and the
warnings of an import are not kept.

![The web version, editing the amount of a lot](docs/images/web-edit.png)

On a narrow screen (a phone) the window keeps the same two regions, with shorter labels and fewer columns, and the
glass and the dials are a tab of their own; see [docs/design.md](docs/design.md).

![The web version on a phone, the Vessels tab](docs/images/web-phone-table.png) ![The Inspect tab](docs/images/web-phone-inspect.png)

## Repository layout

The view code once, a desktop entry, and a separate environment for the web build.

```
Project.toml            deps: BrewQuiver, BrewQuiverUICore, Strata, PrecompileTools (and their unregistered siblings)
src/
  BrewQuiverApp.jl      the module
  model.jl              ViewModel: the one place that reads UICore's view types and turns them into concrete,
                        formatted ones the views draw
  state.jl              AppState: the session, the model, the camera of the graph; refresh!, select_node!, ...
  edit.jl               the edits: what the user does, as UICore commands (the other boundary with UICore)
  graph.jl              the graph: camera, hit testing, pointer (pan, move, connect), drawing
  table.jl              the Lots tab and the table of the vessels
  inspector.jl          the inspector along the foot, with the text fields and the still life of the ingredient
  ingredient_art.jl     what a lot holds, drawn: grains, cones, cells, a pile of powder, droplets
  shapes.jl             the flat scanline fill the still lifes and the glass share
  picker.jl             the ingredient picker
  history_view.jl       the History tab
  timeline_view.jl      the Timeline tab
  style_view.jl         the glass and the dials beside the tabs, their selector and the style chooser;
                        glass_data.jl: the glass (generated)
  logo.jl               the logo of BrewQuiver, its scanlines kept per size; logo_data.jl: it (generated)
  brand.jl              the logo panel in the corner, with the version (that of Project.toml), and the GitHub mark;
                        github_mark.jl: the mark (generated from Octicons)
  files_view.jl         the windows of the files: unsaved changes, which recipe, the file dialog
  theme.jl              the dark and the light themes
  solve.jl, preferences.jl, help_view.jl   the windows of the solver, the units and models, the shortcuts
  view.jl               render!: the frame
  headless.jl           snapshot: a frame on the CPU, for tests and screenshots
  desktop.jl            the file system (open, save, import, the units file) and run: the native window (the web
                        build replaces what needs the system, see wasm/src/overlays.jl)
  precompile.jl         the workload compiled with the package
tools/                  flatten_glass.jl and flatten_logo.jl: the drawings to polygons; screenshots.jl: the
                        pictures of docs/images that come from the application
test/                   headless tests; fixtures in test/data
docs/                   design.md and its images
wasm/                   the web build, with its own environment (WasmTarget): src/ (the web entry, the overlays of what
                        the browser cannot do), host/ (the JavaScript host), build.jl, make_site.sh, test/smoke_chrome.js
.github/workflows/      ci.yml (the tests); pages.yml (builds the web version for a pull request that
                        touches it, and on main deploys it)
```

The view code is the package itself (`src/`), so that the tests and the web environment `using BrewQuiverApp`.
`desktop.jl` is the part that needs the operating system (files, dialogs, the window); the web build replaces those
functions with overlays (`wasm/src/overlays.jl`). The web entry (`wasm/src/BrewQuiverAppWeb.jl`) keeps a state and a frame function that
call the same `render!`; a JavaScript host owns the canvas, the input and the files (the file to open or to import comes
from a file input, through `bq_open` and `bq_import`).

## Install

Not registered, and it needs Julia 1.12 or later. With Julia 1.13 or later:

```julia
using Pkg
Pkg.add(url = "https://github.com/JuliaBrewing/BrewQuiverApp.jl")      # rev = "v0.0.1" for a release
```

Julia 1.12 does not apply the `[sources]` of a dependency, so there clone the repository and instantiate its own
environment (this works with both versions):

```bash
git clone https://github.com/JuliaBrewing/BrewQuiverApp.jl
cd BrewQuiverApp.jl
julia --project -e 'using Pkg; Pkg.instantiate()'
```

## Use

```julia
using BrewQuiverApp
BrewQuiverApp.run("bitter.quiver.json")      # a window; or BrewQuiverApp.run() with none open
```

Headless, as in the tests and CI (no display, no GPU):

```julia
BrewQuiverApp.run("bitter.quiver.json"; backend = BrewQuiverApp.Strata.BACKEND_CPU,
                  args = ["--headless", "--backend=cpu", "--frames=5"])
```

and a picture of a frame, without a window:

```julia
using Strata
st = BrewQuiverApp.AppState("bitter.quiver.json")
export_png("bitter.png", BrewQuiverApp.snapshot(st; width = 1440, height = 900))
```

## Development

```bash
julia --project -e 'using Pkg; Pkg.test()'
```

See [CLAUDE.md](CLAUDE.md) for the conventions, including the rules for code that compiles to WebAssembly.

## License

MIT.
