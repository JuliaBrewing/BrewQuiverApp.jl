# The state of the application: what the views read and the handlers change. Everything about
# the quiver is in the session of BrewQuiverUICore; the state only adds what is about the
# window (nothing yet).

"""
    AppState(path = nothing)

The state of the application: the editing session of the quiver in `path` (or none yet).
"""
mutable struct AppState
    session::Union{Nothing, Session}
end

AppState() = AppState(nothing)
AppState(path::AbstractString) = AppState(open_session(path))
