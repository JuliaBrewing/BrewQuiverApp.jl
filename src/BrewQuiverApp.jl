"""
    BrewQuiverApp

The graphical interface of [BrewQuiver.jl](https://github.com/JuliaBrewing/BrewQuiver.jl),
built with [Strata.jl](https://github.com/dustinthomas/Strata.jl) on
[BrewQuiverUICore.jl](https://github.com/JuliaBrewing/BrewQuiverUICore.jl).

The package has three layers, and this is the last one:

- BrewQuiver: the engine;
- BrewQuiverUICore: sessions, commands, undo and redo, view data, parsing and formatting,
  layout;
- BrewQuiverApp: the Strata views of the view data of a session, and the entry points.

All the brewing and all the editing go through the core: the views only display what it
gives them and turn what the user does into its commands.

The views are written under the rules of code that compiles to WebAssembly (concrete types,
no `Any` containers, no regular expressions, logging, `Printf`, `eval` or `repr` on the paths
of the views), so that the web version is a build of the same views, not a port. The
parts that are only for the desktop (`desktop.jl`) are not on those paths.
"""
module BrewQuiverApp

using Strata
using BrewQuiverUICore: Session, open_session

include("state.jl")
include("view.jl")
include("headless.jl")
include("desktop.jl")

end # module
