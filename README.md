# BrewQuiverApp.jl

The graphical interface of [BrewQuiver.jl](https://github.com/JuliaBrewing/BrewQuiver.jl): a
standalone desktop application and, from the same view code, a static web version that runs the engine
in the browser. Both are built with [Strata.jl](https://github.com/dustinthomas/Strata.jl).

This package is **under development** and not registered. It takes BrewQuiver and
[BrewQuiverUICore.jl](https://github.com/JuliaBrewing/BrewQuiverUICore.jl) from GitHub through the
`[sources]` of `Project.toml` (Julia 1.12 or later, as Strata needs it).

| milestone | |
|---|---|
| 0 | setup, and the [design of the main window](docs/design.md) (this one) |
| 1 | a read-only viewer of `.quiver.json` files |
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

## Repository layout (proposal)

Following [PhasePortraitApp.jl](https://github.com/rmsrosa/PhasePortraitApp.jl): the view code once, a desktop
entry, and a separate environment for the web build.

```
Project.toml            deps: BrewQuiver, BrewQuiverUICore, Strata
src/
  BrewQuiverApp.jl      the module
  state.jl              AppState: the session, and what is only about the window
  view.jl               render!: the frame (from M1, one file per region: graph, vessels, inspector, ...)
  headless.jl           snapshot: a frame on the CPU, for tests and screenshots
  desktop.jl            run: the native window (not on the web path)
test/                   headless tests; fixtures in test/data (M1)
docs/                   design.md and its images
wasm/                   (M4) its own environment: WasmTarget, Strata pinned exactly, build.jl, adapters,
                        host.js, worker.js, index.html, probes and smoke tests
.github/workflows/      ci.yml; pages.yml (M4)
```

Unlike PhasePortraitApp, the view code is the package itself (`src/`), so that the tests and the web
environment `using BrewQuiverApp`. Only `desktop.jl` is native-only; the web entry (M4) will export a state and a frame
function that call the same `render!`, and a JavaScript host will own the canvas, the files and the browser storage.

## Use

```julia
using BrewQuiverApp
BrewQuiverApp.run("bitter.quiver.json")      # a window; or BrewQuiverApp.run() for none open
```

Headless, as in the tests and CI (no display, no GPU):

```julia
BrewQuiverApp.run(; backend = BrewQuiverApp.Strata.BACKEND_CPU, args = ["--headless", "--backend=cpu", "--frames=5"])
```

## Development

```bash
julia --project -e 'using Pkg; Pkg.test()'
```

See [CLAUDE.md](CLAUDE.md) for the conventions, including the rules for code that compiles to WebAssembly.

## License

MIT.
