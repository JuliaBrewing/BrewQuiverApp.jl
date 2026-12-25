# The table of the vessels: a group per vessel with a row per node, the lots in a collapsed group
# at the end. It shows the same selection and marks as the graph.

const TABLE_NAMES = ("Node", "Volume", "Gravity", "ABV", "IBU", "Color", "Temp.", "pH")

function table_columns()::Vector{TableColumn}
    cols = TableColumn[TableColumn(TABLE_NAMES[1]; width = 200.0f0, weight = 1.0f0, sortable = false)]
    widths = (80.0f0, 90.0f0, 64.0f0, 74.0f0, 92.0f0, 90.0f0, 60.0f0)
    for i in 1:7
        push!(cols, TableColumn(TABLE_NAMES[i + 1]; width = widths[i], align = ALIGN_END, mono = true,
                                sortable = false))
    end
    return cols
end

"The text of a node's name in the table: its marks, then its label."
function node_title(n::NodeInfo)::String
    return string(isempty(n.warnings) ? "" : "⚠ ", n.changed ? "✱ " : "", n.name)
end

function node_row(n::NodeInfo)::TableRow
    first = n.kind == KIND_LOT ? TableCell(node_title(n); secondary = n.contents) :
                                 TableCell(node_title(n))
    color = TableCell(n.srm; color = n.has_color ? n.color : nothing)
    return TableRow(TableCell[first, TableCell(n.volume), TableCell(n.gravity), TableCell(n.abv),
                              TableCell(n.ibu), color, TableCell(n.temperature), TableCell(n.ph)])
end

"The expansion of the groups of `t` by title, to carry it over a rebuild."
function expanded_groups(t::RichTable)::Dict{String, Bool}
    d = Dict{String, Bool}()
    for r in t.rows
        r.group === nothing || (d[r.group] = r.expanded)
    end
    return d
end

function group_title(v::VesselInfo)::String
    return isempty(v.name) ? string("Lots (", length(v.nodes), ")") : v.name
end

"Rebuilds the table of `st` from its model, keeping the groups as they were opened or closed."
function rebuild_table!(st::AppState)::Nothing
    before = expanded_groups(st.table)
    rows = TableRow[]
    owners = Int[]
    for v in st.model.vessels
        title = group_title(v)
        push!(rows, table_group(title; expanded = get(before, title, !isempty(v.name))))
        push!(owners, 0)
        for i in v.nodes
            push!(rows, node_row(st.model.nodes[i]))
            push!(owners, i)
        end
    end
    t = RichTable(table_columns(), rows)
    t.sx = st.table.sx                 # the scroll stays where it was
    t.sy = st.table.sy
    st.table = t
    st.table_nodes = owners
    sel = selected_node(st)
    row = sel == 0 ? 0 : findfirst(==(sel), owners)::Int
    row == 0 || table_select_row!(t.state, row)
    st.table_row = Int32(row)
    return nothing
end

"""
Draws the table and selects in the session what the user selected in it. Returns whether the
selection changed.
"""
function table_view!(ui::UIContext, st::AppState)::Bool
    ui_table!(ui, widget_id("vessels"), st.table; height = 290.0f0)
    row = st.table.state.selected_row
    row == st.table_row && return false
    st.table_row = row
    node = row > 0 ? st.table_nodes[Int(row)] : 0
    node == 0 && return false          # a group header, or nothing
    st.reveal = true
    select_node!(st, node)
    return true
end
