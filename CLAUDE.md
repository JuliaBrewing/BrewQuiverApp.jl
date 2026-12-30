# BrewQuiverApp.jl

The graphical interface of [BrewQuiver.jl](https://github.com/JuliaBrewing/BrewQuiver.jl), built
with [Strata.jl](https://github.com/dustinthomas/Strata.jl): a standalone desktop application and,
from the same view code, a static web version (Strata and WasmTarget, the engine running in the
browser, no server). Read [README.md](README.md) for the layout of the repository and
[docs/design.md](docs/design.md) for the design of the main window.

## The three layers

BrewQuiver (the engine) → BrewQuiverUICore (sessions, commands, undo and redo, view data, parsing and
formatting, layout, catalog and templates; no GUI code) → BrewQuiverApp (the Strata views and the two
entry points).

- **All the editing goes through UICore.** The app displays the view data of a `Session` and turns what the
  user does into UICore commands (`apply!`), transactions (`begin_transaction!`, `commit!`, `abort!`) and
  `select!`. It never changes the quiver, keeps an undo history or computes a result of its own.
- **No brewing logic here.** If a number or a rule is not in UICore's views, open an issue in
  BrewQuiverUICore.jl (or BrewQuiver.jl) describing the need and the API wanted, and work around it
  meanwhile. Do not edit UICore or BrewQuiver from this repository.
- Quantities are shown with UICore's `format` and read with its `parse_value`.

## Code that compiles to WebAssembly

The views are written under the rules of BrewQuiver's CONTRIBUTING.md ("WebAssembly") from the start, so
that the web version is a build and not a rewrite. On the paths of the views:

- concrete types in the fields of the state and in return types; no `Any`, no `Vector{Any}` or
  `Dict{String, Any}`; closed sets tested with a chain of `isa`, not calls on abstract types;
- no regular expressions, `Logging`, `Printf`, `eval`, `invokelatest` or `repr`;
- from Strata's guide to WebAssembly: no fractional powers (`x^1.5`), no `round(x; digits = n)`, no `10.0^n`
  with a runtime `n`;
- Strata's text functions take a `String`, not a `SubString`.

Code that is only for the desktop (windows, file dialogs, the real file system) is in `src/desktop.jl`.

## Tests

Tests are headless: no display, no GPU. They render into a Strata `Framebuffer` on the CPU
(`BrewQuiverApp.snapshot`) or run the entry point with `--headless --backend=cpu`.

```bash
julia --project -e 'using Pkg; Pkg.test()'
```

## Dependencies

BrewQuiver, BrewQuiverUICore and the unregistered packages they need (BeerJSON, BrewingFormulas,
UnitfulBrewing) come from GitHub through `[sources]` in `Project.toml` (`rev = "main"`) while they are
unregistered. They are all listed here because Julia 1.12 does not apply the `[sources]` of a dependency (1.13
does): check changes to `Project.toml` with Julia 1.12 as well as the latest. Do not add a
dependency beyond Strata and the BrewQuiver packages without asking.

## Versions and releases

The version in `Project.toml` is that of the next release. The first change after a release (the maintainer's
tag) bumps it, by one in the patch number (the whole development phase stays in `0.0.x`; `0.1.0` is the maintainer's
decision); the changes after it, up to the next release, keep it as it is. The first change also starts the
CHANGELOG entry of that version, which describes the difference from the previous version as a user sees it. The
maintainer creates the tag and the release, never do. Do not commit `Manifest.toml`, `.wasm` files or other build
output.

## Changes

Work on a branch, one per milestone, and open a pull request against `main`; the maintainer merges it.
Stop for review at the end of each milestone, and before: the design of the main window, any change to the
`.quiver.json` format, a new dependency, and the start of the web build or of the standalone bundle.
