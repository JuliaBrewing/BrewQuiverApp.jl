# BrewQuiverApp.jl

The graphical interface of [BrewQuiver.jl](https://github.com/JuliaBrewing/BrewQuiver.jl): a
standalone desktop application and, from the same view code, a static web version that runs the engine
in the browser. Both are built with [Strata.jl](https://github.com/dustinthomas/Strata.jl).

This package is **under development** and not registered. It takes BrewQuiver and
[BrewQuiverUICore.jl](https://github.com/JuliaBrewing/BrewQuiverUICore.jl) from GitHub through the
`[sources]` of `Project.toml` (Julia 1.12 or later, as Strata needs it).

| milestone | |
|---|---|
| 0 | setup, and the [design of the main window](docs/design.md) |
| 1 | a read-only viewer of `.quiver.json` files (this one) |
| 2 | editing, undo and redo |
| 3 | files, preferences, targets, timeline |
| 4 | the web build |
| 5 | a standalone desktop bundle |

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

Opens a `.quiver.json` file and shows the quiver: the graph with a band for each vessel (a card per node
with its volume and gravity, arrows labeled with what they do), the table of the vessels (stages by vessel, the lots
in a collapsed group), the inspector of the selected node or arrow, and the status bar. A click on a card, an arrow
or a row selects it, in the graph, the table and the inspector at once; dragging pans, the wheel and `+`/`-` zoom,
`0` fits the whole quiver, Esc clears the selection. Editing comes in milestone 2, and the file dialog with saving in
milestone 3, so for now the file is the argument of `run`.

## Repository layout

Following [PhasePortraitApp.jl](https://github.com/rmsrosa/PhasePortraitApp.jl): the view code once, a desktop
entry, and (milestone 4) a separate environment for the web build.

```
Project.toml            deps: BrewQuiver, BrewQuiverUICore, Strata, PrecompileTools (and their unregistered siblings)
src/
  BrewQuiverApp.jl      the module
  model.jl              ViewModel: the one place that reads UICore's view types and turns them into concrete,
                        formatted ones the views draw
  state.jl              AppState: the session, the model, the camera of the graph; refresh!, select_node!, ...
  graph.jl              the graph: camera, hit testing, pointer, drawing
  table.jl              the table of the vessels
  inspector.jl          the inspector
  view.jl               render!: the frame
  headless.jl           snapshot: a frame on the CPU, for tests and screenshots
  desktop.jl            run: the native window (not on the web path)
  precompile.jl         the workload compiled with the package
test/                   headless tests; fixtures in test/data
docs/                   design.md and its images
wasm/                   (milestone 4) its own environment: WasmTarget, Strata pinned exactly, build.jl, adapters,
                        host.js, worker.js, index.html, probes and smoke tests
.github/workflows/      ci.yml; pages.yml (milestone 4)
```

The view code is the package itself (`src/`), so that the tests and the web environment `using BrewQuiverApp`.
Only `desktop.jl` is native-only; the web entry (milestone 4) will export a state and a frame function that call
the same `render!`, and a JavaScript host will own the canvas, the files and the browser storage.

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
