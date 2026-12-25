# The desktop entry: a native window. Not on the path of the web build.

"""
    BrewQuiverApp.run(path = nothing; backend = Strata.BACKEND_GL, args = String[])

Opens the application, with the quiver in `path` (a `.quiver.json` file), or none. `args` are
those of Strata (`--backend=cpu`, `--headless`, `--frames=20`, ...).
"""
function run(path::Union{Nothing, AbstractString} = nothing; backend::Integer = Strata.BACKEND_GL,
             args::Vector{String} = String[])
    state = AppState(path)
    config = AppConfig(; title = "BrewQuiverApp", width = 1280, height = 800,
                       backend = Int32(backend))
    return run_app!(state, render!; config, args)
end
