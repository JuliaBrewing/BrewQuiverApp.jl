# The tables of the dock: the lots on their own tab, with the columns that suit them, and the vessels with the
# results of each stage. Both show the same selection and the same marks as the graph.

const TABLE_NAMES = ("Node", "Volume", "Gravity", "ABV", "IBU", "Color", "Temp.", "pH")
const LOT_NAMES = ("Lot", "Type", "Quantity", "Goes to", "Color", "Gravity", "Bitterness")

function table_columns()::Vector{TableColumn}
    cols = TableColumn[TableColumn(TABLE_NAMES[1]; width = 200.0f0, weight = 1.0f0, sortable = false)]
    widths = (80.0f0, 90.0f0, 64.0f0, 74.0f0, 92.0f0, 90.0f0, 60.0f0)
    for i in 1:7
        push!(cols, TableColumn(TABLE_NAMES[i + 1]; width = widths[i], align = ALIGN_END, mono = true,
                                sortable = false))
    end
    return cols
end

"""
The columns of the Lots tab: what the lot is and how much of it, then what it gives to the beer. A narrow
window keeps the first three; the rest do not fit beside them.
"""
function lot_columns(narrow::Bool)::Vector{TableColumn}
    cols = TableColumn[TableColumn(LOT_NAMES[1]; width = 170.0f0, weight = 1.0f0, sortable = false),
                       TableColumn(LOT_NAMES[2]; width = 112.0f0, sortable = false),
                       TableColumn(LOT_NAMES[3]; width = 96.0f0, align = ALIGN_END, mono = true,
                                   sortable = false)]
    narrow && return cols
    push!(cols, TableColumn(LOT_NAMES[4]; width = 100.0f0, sortable = false),
                TableColumn(LOT_NAMES[5]; width = 64.0f0, align = ALIGN_END, mono = true, sortable = false),
                TableColumn(LOT_NAMES[6]; width = 164.0f0, align = ALIGN_END, mono = true, sortable = false),
                TableColumn(LOT_NAMES[7]; width = 150.0f0, align = ALIGN_END, mono = true, sortable = false))
    return cols
end

"The text of a node's name in the table: its marks, then its label."
function node_title(n::NodeInfo)::String
    return string(isempty(n.warnings) ? "" : "⚠ ", n.changed ? "✱ " : "", n.name)
end

function node_row(n::NodeInfo, th::Theme)::TableRow
    first = n.kind == KIND_LOT ? TableCell(node_title(n); secondary = n.contents) :
                                 TableCell(node_title(n))
    color = TableCell(n.srm; color = n.has_color ? readable(n.color, th) : nothing)
    return TableRow(TableCell[first, TableCell(n.volume), TableCell(n.gravity), TableCell(n.abv),
                              TableCell(n.ibu), color, TableCell(n.temperature), TableCell(n.ph)])
end

function lot_row(l::LotInfo, narrow::Bool)::TableRow
    cells = TableCell[TableCell(l.title; secondary = l.contents), TableCell(l.kind), TableCell(l.amount)]
    narrow && return TableRow(cells)
    push!(cells, TableCell(l.goes_to), TableCell(l.color), TableCell(l.gravity), TableCell(l.bitterness))
    return TableRow(cells)
end

"The expansion of the groups of `t` by title, to carry it over a rebuild."
function expanded_groups(t::RichTable)::Dict{String, Bool}
    d = Dict{String, Bool}()
    for r in t.rows
        r.group === nothing || (d[r.group] = r.expanded)
    end
    return d
end

"Rebuilds the two tables of `st` from its model, keeping the groups as they were opened or closed."
function rebuild_table!(st::AppState)::Nothing
    before = expanded_groups(st.table)
    th = app_theme(st)
    rows = TableRow[]
    owners = Int[]
    for v in st.model.vessels
        push!(rows, table_group(v.name; expanded = get(before, v.name, true)))
        push!(owners, 0)
        for i in v.nodes
            push!(rows, node_row(st.model.nodes[i], th))
            push!(owners, i)
        end
    end
    t = RichTable(table_columns(), rows)
    t.sx = st.table.sx                 # the scroll stays where it was
    t.sy = st.table.sy
    st.table = t
    st.table_nodes = owners
    lrows = TableRow[]
    lowners = Int[]
    for l in st.model.lots
        push!(lrows, lot_row(l, st.narrow))
        push!(lowners, l.node)
    end
    lt = RichTable(lot_columns(st.narrow), lrows)
    lt.sx = st.lots.sx
    lt.sy = st.lots.sy
    st.lots = lt
    st.lot_nodes = lowners
    sel = selected_node(st)
    row = sel == 0 ? 0 : something(findfirst(==(sel), owners), 0)
    row == 0 || table_select_row!(t.state, row)
    st.table_row = Int32(row)
    lrow = sel == 0 ? 0 : something(findfirst(==(sel), lowners), 0)
    lrow == 0 || table_select_row!(lt.state, lrow)
    st.lot_row = Int32(lrow)
    return nothing
end

"""
Draws the table of the vessels and selects in the session what the user selected in it. Returns whether the
selection changed.
"""
function table_view!(ui::UIContext, st::AppState; height::Float32 = 290.0f0,
                     weight::Float32 = 0.0f0)::Bool
    ui_table!(ui, widget_id("vessels"), st.table; height = height, weight = weight)
    row = st.table.state.selected_row
    row == st.table_row && return false
    st.table_row = row
    node = row > 0 ? st.table_nodes[Int(row)] : 0
    node == 0 && return false          # a group header, or nothing
    st.reveal = true
    select_node!(st, node)
    return true
end

"Draws the Lots tab, and selects in the session the lot the user clicked."
function lots_view!(ui::UIContext, st::AppState; height::Float32 = 290.0f0,
                    weight::Float32 = 0.0f0)::Bool
    ui_table!(ui, widget_id("lots"), st.lots; height = height, weight = weight)
    row = st.lots.state.selected_row
    row == st.lot_row && return false
    st.lot_row = row
    node = row > 0 ? st.lot_nodes[Int(row)] : 0
    node == 0 && return false
    st.reveal = true
    select_node!(st, node)
    return true
end
