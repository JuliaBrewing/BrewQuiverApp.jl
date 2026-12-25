# The edits: what the user does, turned into the commands of BrewQuiverUICore.
#
# Like model.jl this is on the boundary with UICore (commands take Unitful quantities and
# symbols, and can refuse), so it is not on the path the web build compiles as it stands. The
# views call these functions and never `apply!` themselves. Every function refreshes the
# model after, and puts what a command refused (a `CommandError`, an `ArgumentError` of the
# parser) in `st.message` instead of throwing: a refused edit is an answer, not a crash.

const U = BrewQuiverUICore.Unitful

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

"The current value of the field `name` of the selected lot or arrow, for the parser to read a bare number in its unit."
function current_value(s::Session, name::Symbol)
    for r in selection(s)
        if r isa NodeRef && name === :amount
            la = lot_amount(node_detail(s, r.label))
            return la === nothing ? nothing : la.amount
        elseif r isa ArrowRef
            for f in fields(quiver(s)[r.source => r.destination][r.index])
                f.name === name && return f.value
            end
        end
    end
    return nothing
end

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
                apply!(s, SetAmount(r.label, parse_value(s, text, current_value(s, name))))
            end
        elseif r isa ArrowRef
            return attempt!(st) do
                v = isempty(strip(text)) ? nothing : parse_value(s, text, current_value(s, name))
                apply!(s, SetArrowField(r.source, r.destination, r.index, name, v))
            end
        end
    end
    return false
end

# ---- adding, deleting, connecting ---------------------------------------------------------------------

"`base` in lowercase letters and digits, the rest each run of other characters a `_`; \"node\" if nothing is left."
function label_text(base::String)::String
    out = Char[]
    for c in lowercase(base)
        if ('a' <= c <= 'z') || ('0' <= c <= '9')
            push!(out, c)
        elseif !isempty(out) && out[end] != '_'
            push!(out, '_')
        end
    end
    while !isempty(out) && out[end] == '_'
        pop!(out)
    end
    return isempty(out) ? "node" : String(out)
end

"A label for a new node, from `base`: `:cascade`, then `:cascade_2`, ..."
function fresh_label(st::AppState, base::String)::Symbol
    taken = Set{Symbol}(n.label for n in st.model.nodes)
    clean = label_text(base)
    cand = Symbol(clean)
    k = 2
    while cand in taken
        cand = Symbol(clean, "_", k)
        k += 1
    end
    return cand
end

"A typical amount to start a lot of `ingredient` at, by its role."
function default_amount(ingredient)
    role = unit_role(ingredient)
    role === :hop && return 25 * U.u"g"
    role === :culture && return 1
    role === :agent && return 1 * U.u"g"
    return 1 * U.u"kg"
end

"""
    add_lot!(state, name) -> Bool

Adds a lot of the ingredient `name` of the catalog (at a typical amount) and selects it.
"""
function add_lot!(st::AppState, name::String)::Bool
    s = st.session
    s === nothing && return false
    label = fresh_label(st, name)
    ok = attempt!(st) do
        ing = find_ingredient(s, name)
        apply!(s, AddNode(label, ing => default_amount(ing)))
        select!(s, NodeRef(label))
    end
    ok && (st.reveal = true; refresh!(st))
    return ok
end

"Adds a lot of water of 10 L and selects it."
function add_water!(st::AppState)::Bool
    s = st.session
    s === nothing && return false
    label = fresh_label(st, "water")
    ok = attempt!(st) do
        apply!(s, AddNode(label, BrewQuiverUICore.water(10 * U.u"L")))
        select!(s, NodeRef(label))
    end
    ok && (st.reveal = true; refresh!(st))
    return ok
end

"Adds an empty stage and selects it."
function add_stage!(st::AppState)::Bool
    s = st.session
    s === nothing && return false
    label = fresh_label(st, "stage")
    ok = attempt!(st) do
        apply!(s, AddNode(label))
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
            apply!(s, SetIngredient(r.label, find_ingredient(s, name)))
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
