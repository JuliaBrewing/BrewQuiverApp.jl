# The edits: what the user does, turned into the commands of BrewQuiverUICore.
#
# Like model.jl this is on the boundary with UICore (commands take Unitful quantities and
# symbols, and can refuse), so it is not on the path the web build compiles as it stands. The
# views call these functions and never `apply!` themselves. Every function refreshes the
# model after, and puts what a command refused (a `CommandError`, an `ArgumentError` of the
# parser) in `st.message` instead of throwing: a refused edit is an answer, not a crash.


"The text of what a command or the parser refused."
function refusal_text(e)::String
    e isa CommandError && return sprint(showerror, e)
    e isa ArgumentError && return String(e.msg)
    rethrow(e)
end

"""
    attempt!(f, st) -> Bool

Runs `f()`, an edit of the session, then refreshes. A refusal is put in `st.message` and `false`
returned; a success clears the message.
"""
function attempt!(f, st::AppState)::Bool
    ok = true
    st.message = ""
    try
        f()
    catch e
        st.message = refusal_text(e)
        ok = false
    end
    refresh!(st)
    return ok
end

# ---- undo and redo -----------------------------------------------------------------------------

function undo_edit!(st::AppState)::Bool
    s = st.session
    (s === nothing || !canundo(s)) && return false
    return attempt!(() -> undo!(s), st)
end

function redo_edit!(st::AppState)::Bool
    s = st.session
    (s === nothing || !canredo(s)) && return false
    return attempt!(() -> redo!(s), st)
end

# ---- the values typed in the inspector -----------------------------------------------------------

"""
    commit_field!(state, name, text) -> Bool

Applies what was typed in the field `name` of the selected item: the amount of a lot (`:amount`),
or a field of an arrow. A number without a unit is read in the unit the value is shown in.
"""
function commit_field!(st::AppState, name::Symbol, text::String)::Bool
    s = st.session
    s === nothing && return false
    for r in selection(s)
        if r isa NodeRef && name === :amount
            return attempt!(st) do
                edit_amount!(s, r.label, text)          # UICore reads it in the unit of the ingredient's role
            end
        elseif r isa ArrowRef
            return attempt!(st) do
                edit_arrow_field!(s, r, name, text)
            end
        end
    end
    return false
end

# ---- the cells of the Lots tab that can be changed ------------------------------------------------------

"""
Opens the editor of the quantity of the lot in `row` of the Lots tab, over the cell at `anchor`. The lot is
selected first, so that what is typed goes to it through the same path as the inspector's own field.
"""
function open_lot_amount!(st::AppState, row::Int, node::Int, anchor::Rect)::Nothing
    select_node!(st, node)
    text = ""
    for e in st.model.detail.edits
        e.name === :amount && (text = e.text)
    end
    st.lot_goes_row = 0
    st.lot_amount_row = row
    st.lot_amount_buf = TextBuffer(text)
    st.lot_amount_at = anchor
    return nothing
end

"Opens the chooser of where the lot in `row` of the Lots tab goes, over the cell at `anchor`."
function open_lot_goes!(st::AppState, row::Int, node::Int, anchor::Rect)::Nothing
    select_node!(st, node)
    st.lot_amount_row = 0
    st.lot_goes_row = row
    st.lot_goes_at = anchor
    return nothing
end

"The indices of the compartments the node `a` pours into."
function destinations_of(st::AppState, a::Int)::Vector{Int}
    out = Int[]
    for arr in st.model.arrows
        arr.source == a && arr.destination ∉ out && push!(out, arr.destination)
    end
    return out
end

"Removes every arrow from the node `a` to the node `b`, as one step of the history."
function disconnect_nodes!(st::AppState, a::Int, b::Int)::Bool
    s = st.session
    (s === nothing || a == b) && return false
    src = st.model.nodes[a].label
    dst = st.model.nodes[b].label
    idx = sort!([arr.index for arr in st.model.arrows if arr.source == a && arr.destination == b];
                rev = true)          # the highest first: removing one does not move the others
    isempty(idx) && return false
    return attempt!(st) do
        # one step of the history, however many arrows run between the two
        transaction(s, string("Disconnect :", src, " from :", dst)) do
            for i in idx
                apply!(s, RemoveArrow(src, dst, i))
            end
        end
    end
end

# ---- adding, deleting, connecting ---------------------------------------------------------------------

"""
    add_lot!(state, name) -> Bool

Adds a lot of the ingredient `name` of the catalog (at a typical amount) and selects it.
"""
function add_lot!(st::AppState, name::String)::Bool
    s = st.session
    s === nothing && return false
    into = selected_compartment(st)          # a lot added while a vessel is chosen goes into it
    label = Ref(:node)
    ok = attempt!(st) do
        if into === nothing
            label[] = BrewQuiverUICore.add_lot!(s, name)
        else
            # the lot and the arrow into the vessel are one step: undoing takes both away
            transaction(s, string("Add ", name, " to :", into)) do
                label[] = BrewQuiverUICore.add_lot!(s, name)
                apply!(s, Connect(label[], into))
            end
        end
        select!(s, NodeRef(label[]))
    end
    ok && (st.reveal = true; refresh!(st))
    return ok
end

"""
The label of the selected compartment, if one is selected: a stage or a product, never a lot, because a lot
pours into a vessel and not into another lot. `nothing` when the selection is anything else.
"""
function selected_compartment(st::AppState)::Union{Nothing, Symbol}
    i = findfirst(n -> n.selected, st.model.nodes)
    i === nothing && return nothing
    n = st.model.nodes[i]
    n.kind == KIND_LOT && return nothing
    return n.label
end

"Adds a lot of water of 10 L and selects it."
function add_water!(st::AppState)::Bool
    s = st.session
    s === nothing && return false
    label = fresh_label(s, "water")
    ok = attempt!(st) do
        apply!(s, AddNode(label, Contents(BrewQuiverUICore.water(10 * U.u"L")), nothing))
        select!(s, NodeRef(label))
    end
    ok && (st.reveal = true; refresh!(st))
    return ok
end

"Adds an empty stage and selects it."
function add_stage!(st::AppState)::Bool
    s = st.session
    s === nothing && return false
    label = fresh_label(s, "stage")
    ok = attempt!(st) do
        apply!(s, AddNode(label, Contents(), nothing))
        select!(s, NodeRef(label))
    end
    ok && (st.reveal = true; refresh!(st))
    return ok
end

"Changes the ingredient of the selected lot to `name`, keeping its amount."
function change_ingredient!(st::AppState, name::String)::Bool
    s = st.session
    s === nothing && return false
    for r in selection(s)
        r isa NodeRef || continue
        return attempt!(st) do
            set_ingredient!(s, r.label, name)
        end
    end
    return false
end

"Deletes the selected node or arrow."
function delete_selection!(st::AppState)::Bool
    s = st.session
    s === nothing && return false
    for r in selection(s)
        r isa NodeRef && return attempt!(() -> apply!(s, RemoveNode(r.label)), st)
        r isa ArrowRef && return attempt!(() -> apply!(s, RemoveArrow(r.source, r.destination, r.index)), st)
    end
    return false
end

"Connects the node `a` to the node `b` (indices in the model) with a plain transfer; selects the arrow."
function connect_nodes!(st::AppState, a::Int, b::Int)::Bool
    s = st.session
    (s === nothing || a == b) && return false
    src = st.model.nodes[a].label
    dst = st.model.nodes[b].label
    return attempt!(st) do
        apply!(s, Connect(src, dst))
        select!(s, ArrowRef(src, dst, length(quiver(s)[src => dst])))
    end
end

"Writes the layout of UICore into the quiver, as one undoable step."
function arrange!(st::AppState)::Bool
    s = st.session
    s === nothing && return false
    ok = attempt!(() -> layout!(s), st)
    st.centered = false
    return ok
end

# ---- moving a node: a transaction of the frames of a drag -----------------------------------------------

"Opens the transaction of the move of the node `i`; the frames are `drag_to!`, and it ends with `end_drag!`."
function begin_drag!(st::AppState, i::Int)::Nothing
    s = st.session
    s === nothing && return nothing
    begin_transaction!(s, string("Move :", st.model.nodes[i].label))
    st.dragging = true
    return nothing
end

"Moves the node `i` to the world point (`wx`, `wy`) (its top left corner), in layout units."
function drag_to!(st::AppState, i::Int, wx::Float32, wy::Float32)::Nothing
    s = st.session
    s === nothing && return nothing
    apply!(s, MoveNode(st.model.nodes[i].label, Float64[wx / LAYER_DX, wy / SLOT_DY]))
    refresh!(st)
    return nothing
end

"Ends the drag: `keep` commits the moves as one step of the history, otherwise they are undone."
function end_drag!(st::AppState; keep::Bool = true)::Nothing
    s = st.session
    st.dragging = false
    s === nothing && return nothing
    keep ? commit!(s) : abort!(s)
    refresh!(st)
    return nothing
end

# ---- the ingredient picker ----------------------------------------------------------------------------

"The names of the ingredients of the catalog matching `query`, best first (at most 40)."
function ingredient_hits(st::AppState, query::String)::Vector{String}
    s = st.session
    s === nothing && return String[]
    hits = search_ingredients(s, query)
    return length(hits) > 40 ? hits[1:40] : hits
end

"Opens the picker: to add a lot, or (`change`) to change the ingredient of the selected lot."
function open_picker!(st::AppState, change::Bool)::Nothing
    st.picker_open = true
    st.picker_change = change
    st.picker_buf = TextBuffer("")
    st.picker_query = ""
    st.picker_hits = ingredient_hits(st, "")
    return nothing
end

# ---- the style of the product -----------------------------------------------------------------------

"""
    choose_style!(state, id) -> Bool

Sets the BJCP style (its id, e.g. `"18B"`) the node of the inspector is compared with, kept in the file under
the `app.` prefix of that node's view (a step of the history); an empty `id` clears it and the inspector falls
back to the closest match, which is only shown.
"""
function choose_style!(st::AppState, id::String)::Bool
    s = st.session
    sy = st.model.style
    (s === nothing || !sy.has_node) && return false
    return attempt!(st) do
        isempty(id) || find_style(id)                  # refuses what is not a style
        apply!(s, SetView(Symbol(sy.node), STYLE_KEY, isempty(id) ? nothing : id))
    end
end

"The styles that match `text`, at most `limit`: for the chooser."
# every BJCP style there is: the list scrolls, and a search of two letters should not hide the rest
const STYLE_HITS_MAX = 200

function style_search!(st::AppState, text::String; limit::Int = STYLE_HITS_MAX)::Nothing
    empty!(st.style_hits); empty!(st.style_hit_ids)
    for x in search_styles(text)
        length(st.style_hits) >= limit && break
        st.style_fits_only && x.id ∉ st.style_fits && continue
        push!(st.style_hits, string(x.id in st.style_fits ? "✓  " : "", x.id, "  ", x.name))
        push!(st.style_hit_ids, x.id)
    end
    return nothing
end

function open_style_chooser!(st::AppState)::Nothing
    st.model.style.has_node || return nothing
    s = st.session
    st.style_fits = s === nothing ? String[] : fitting_styles(s, st.model.style.label)
    st.style_fits_only = false
    st.style_buf = TextBuffer("")
    st.style_query = ""
    style_search!(st, "")
    st.style_open = true
    return nothing
end

"Shows the whole list, or only the styles the beer fits, and rebuilds the hits."
function set_style_fits_only!(st::AppState, only::Bool)::Nothing
    st.style_fits_only = only
    style_search!(st, st.style_query)
    return nothing
end
