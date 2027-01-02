# The state of the application: what the views read and the handlers change. Everything about
# the quiver is in the session of BrewQuiverUICore; the state adds the view model drawn from it
# and what is only about the window (the camera of the graph, the table, the dragging).

"""
The units the application starts with: UICore's own, with the color in EBC rather than in SRM. Everything
else here is metric, and so is the brewing the application is for; a user who wants SRM, or degrees Lovibond,
picks it in the preferences and it is kept with the rest.
"""
const DEFAULT_PREFS = with_unit(UnitPreferences(), :color, UNIT_CHOICES.color[2])

"""
    AppState(path = nothing)

The state of the application: the editing session of the quiver in `path` (or none yet), the
`ViewModel` drawn from it, and the state of the window.

The model is rebuilt by [`refresh!`](@ref) after anything that changes the session.
"""
Base.@kwdef mutable struct AppState
    session::Union{Nothing, AppSession} = nothing
    model::ViewModel = EMPTY_MODEL
    table::RichTable = RichTable(TableColumn[], TableRow[])     # the vessels
    table_nodes::Vector{Int} = Int[]  # the node (index in `model.nodes`) of each row of the table; 0 for a group
    table_row::Int32 = Int32(0)       # the row of the table last seen selected
    lots::RichTable = RichTable(TableColumn[], TableRow[])       # the lots, on their own tab
    lot_nodes::Vector{Int} = Int[]
    lot_row::Int32 = Int32(0)
    tab::Int32 = Int32(1)             # the tab of the dock: 1 lots, 2 vessels, 3 history, 4 timeline
    narrow::Bool = false              # a narrow window (a phone): shorter labels and fewer columns
    ntab::Int32 = Int32(1)            # its tab: 1 lots, 2 vessels, 3 history, 4 timeline, 5 inspect
    logo::LogoSpans = LogoSpans()     # the scanlines of the logo at the size it is drawn
    dial_node::Symbol = Symbol("")    # the node the glass and the dials are about; "" until one is picked
    node_pick_open::Bool = false      # its selector
    light::Bool = false               # the light theme, rather than the dark one (see theme.jl)
    message::String = ""              # what the last command refused, for the status bar
    # the camera of the graph
    zoom::Float32 = 1.0f0
    cx::Float32 = 0.0f0               # the point of the world at the center of the graph
    cy::Float32 = 0.0f0
    centered::Bool = false            # false until the camera has been placed for this quiver
    reveal::Bool = false              # bring the selection into view (set when it changed outside the graph)
    # the pointer on the graph
    pressing::Bool = false
    moved::Bool = false
    press_x::Float32 = 0.0f0
    press_y::Float32 = 0.0f0
    last_x::Float32 = 0.0f0
    last_y::Float32 = 0.0f0
    press_node::Int = 0               # the card the press began on, or 0
    press_port::Bool = false          # ... on its output port: dragging from it connects
    dragging::Bool = false            # a transaction of moves is open
    grab_x::Float32 = 0.0f0           # where on the card the drag took hold, in world units
    grab_y::Float32 = 0.0f0
    connect_x::Float32 = 0.0f0        # where the pointer is, while connecting
    connect_y::Float32 = 0.0f0
    # the text fields of the inspector
    edit_bufs::Vector{TextBuffer} = TextBuffer[]
    edit_texts::Vector{String} = String[]
    edit_item::String = ""            # what the buffers are of (the selection), to reset them on another
    # the ingredient picker
    picker_open::Bool = false
    picker_change::Bool = false       # change the ingredient of the selected lot, rather than add a lot
    picker_buf::TextBuffer = TextBuffer("")
    picker_query::String = ""
    picker_hits::Vector{String} = String[]
    # the files (see desktop.jl)
    dialog::FileDialogState = FileDialogState()
    dialog_action::Symbol = :none     # what the file dialog is for: :open, :save or :import
    confirm_action::Symbol = :none    # what waits for the answer about unsaved changes: :new, :open, :import, :quit
    confirm_arg::String = ""          # ... and its argument (the template)
    import_path::String = ""          # the BeerJSON document being imported, and the names of its recipes
    import_names::Vector{String} = String[]
    import_text::String = ""         # ... or its text, in the web version, which has no file
    prefs::UnitPreferences = DEFAULT_PREFS       # the units shown and typed, given to every session
    prefs_path::String = ""           # where they are saved; "" is UICore's units_path()
    last_dir::String = "."            # where the file dialog opens
    open_links::Bool = true           # whether a link opens the browser (tests turn it off)
    link::String = ""                 # the last link opened
    file_request::Symbol = :none      # on the web: the file the user asked for (:open, :save, :import), for the host to take (see wasm/)
    native::Bool = false              # ask for files with the operating system's dialog, if it has one (set by `run`)
    prefs_open::Bool = false          # the preferences window
    help_open::Bool = false           # the keyboard shortcuts
    # the style chooser
    style_open::Bool = false
    style_buf::TextBuffer = TextBuffer("")
    style_query::String = ""
    style_hits::Vector{String} = String[]      # what the user reads: "21A  American IPA"
    style_hit_ids::Vector{String} = String[]   # the ids, in the same order
    style_fits::Vector{String} = String[]      # the ids the beer in the glass fits, marked in the list
    style_fits_only::Bool = false              # show only those
    # The brew's own line. BrewQuiver keeps free data per node and nothing on the quiver itself, so these
    # three are the window's for as long as it is open: they are not written to the `.quiver.json`, and a
    # quiver that is opened, started or imported comes with them empty.
    brew_name::TextBuffer = TextBuffer("")
    brew_author::TextBuffer = TextBuffer("")
    brew_date::TextBuffer = TextBuffer("")
    # the Timeline tab: the window of time it shows, in minutes from the start of the brew
    tl_from::Float32 = 0.0f0          # the minute at the left edge
    tl_span::Float32 = 0.0f0          # how many minutes are across the panel; 0 means the whole brew
    tl_drag::Bool = false             # a frame is being drawn on the axis
    tl_drag_x0::Float32 = 0.0f0       # where that drag began, in pixels
    tl_drag_x1::Float32 = 0.0f0
    # editing a cell of the Lots tab in place: the row being edited, 0 for none
    lot_amount_row::Int = 0
    lot_amount_buf::TextBuffer = TextBuffer("")
    lot_amount_at::Rect = Rect(0.0f0, 0.0f0, 0.0f0, 0.0f0)
    lot_goes_row::Int = 0
    lot_goes_at::Rect = Rect(0.0f0, 0.0f0, 0.0f0, 0.0f0)
    # the solver window: a target at a node, and what to change to meet it
    solve_open::Bool = false
    solve_node::Int32 = Int32(1)      # the node of the target (index in `model.nodes`)
    solve_measure::Int32 = Int32(1)   # index in SOLVE_MEASURES
    solve_unit::Int32 = Int32(1)      # index in the units of that measure
    solve_goal::TextBuffer = TextBuffer("")
    solve_vary::Int32 = Int32(1)      # index in the options of `solve_options`
    solve_report::Vector{String} = String[]   # what the last run did, line by line
    quit::Bool = false                # set when the user confirmed leaving
end

function AppState(session::Union{Nothing, AppSession})
    st = AppState(; session)
    session === nothing || set_units!(session, st.prefs)
    refresh!(st)
    return st
end
AppState(path::AbstractString) = AppState(open_session(path))

"""
    refresh!(state)

Rebuilds the view model and the table from the session. Call it after anything that changes
the session (a selection, a command, an undo).
"""
function refresh!(st::AppState)::Nothing
    s = st.session
    st.model = s === nothing ? EMPTY_MODEL : build_model(s, st.dial_node)
    st.dial_node = st.model.style.label     # it fell back to another node: stay on that one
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

"The tab of the dock the window is on: a narrow window has its own, with the inspector as the fifth."
dock_tab(st::AppState)::Int32 = st.narrow ? st.ntab : st.tab

"Selects the node `i` of the model (0 clears the selection) in the session."
function select_node!(st::AppState, i::Int)::Nothing
    s = st.session
    s === nothing && return nothing
    if i == 0
        clear_selection!(s)
    else
        n = st.model.nodes[i]
        select!(s, NodeRef(n.label))
        # the glass and the dials follow a compartment that holds a liquid, and stay where they are for
        # anything else: a lot, or a vessel still empty, has no vital statistics to compare
        n.kind != KIND_LOT && n.has_liquid && (st.dial_node = n.label)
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
