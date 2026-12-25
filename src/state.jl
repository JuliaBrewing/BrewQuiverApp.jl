# The state of the application: what the views read and the handlers change. Everything about
# the quiver is in the session of BrewQuiverUICore; the state adds the view model drawn from it
# and what is only about the window (the camera of the graph, the table, the dragging).

"""
    AppState(path = nothing)

The state of the application: the editing session of the quiver in `path` (or none yet), the
`ViewModel` drawn from it, and the state of the window.

The model is rebuilt by [`refresh!`](@ref) after anything that changes the session.
"""
mutable struct AppState
    session::Union{Nothing, Session}
    model::ViewModel
    table::RichTable
    table_nodes::Vector{Int}      # the node (index in `model.nodes`) of each row of the table; 0 for a group
    table_row::Int32              # the row of the table last seen selected
    # the camera of the graph
    zoom::Float32
    cx::Float32                   # the point of the world at the center of the graph
    cy::Float32
    centered::Bool                # false until the camera has been placed for this quiver
    reveal::Bool                  # bring the selection into view (set when it changed outside the graph)
    # the pointer on the graph
    pressing::Bool
    moved::Bool
    press_x::Float32
    press_y::Float32
    last_x::Float32
    last_y::Float32
end

function AppState(session::Union{Nothing, Session})
    st = AppState(session, EMPTY_MODEL, RichTable(TableColumn[], TableRow[]), Int[], Int32(0),
                  1.0f0, 0.0f0, 0.0f0, false, false, false, false, 0.0f0, 0.0f0, 0.0f0, 0.0f0)
    refresh!(st)
    return st
end
AppState() = AppState(nothing)
AppState(path::AbstractString) = AppState(open_session(path))

"""
    refresh!(state)

Rebuilds the view model and the table from the session. Call it after anything that changes
the session (a selection, and from milestone 2 the commands).
"""
function refresh!(st::AppState)::Nothing
    s = st.session
    st.model = s === nothing ? EMPTY_MODEL : build_model(s)
    rebuild_table!(st)
    return nothing
end

"The index in the model of the selected node, or 0."
function selected_node(st::AppState)::Int
    for (i, n) in enumerate(st.model.nodes)
        n.selected && return i
    end
    return 0
end

"The index in the model of the selected arrow, or 0."
function selected_arrow(st::AppState)::Int
    for (i, a) in enumerate(st.model.arrows)
        a.selected && return i
    end
    return 0
end

"Selects the node `i` of the model (0 clears the selection) in the session."
function select_node!(st::AppState, i::Int)::Nothing
    s = st.session
    s === nothing && return nothing
    if i == 0
        clear_selection!(s)
    else
        select!(s, NodeRef(st.model.nodes[i].label))
    end
    refresh!(st)
    return nothing
end

"Selects the arrow `i` of the model (0 clears the selection) in the session."
function select_arrow!(st::AppState, i::Int)::Nothing
    s = st.session
    s === nothing && return nothing
    if i == 0
        clear_selection!(s)
    else
        a = st.model.arrows[i]
        select!(s, ArrowRef(a.source_label, a.destination_label, a.index))
    end
    refresh!(st)
    return nothing
end
