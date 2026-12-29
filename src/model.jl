# The view model: what the views draw, built once from a UICore session.
#
# This file is the boundary with BrewQuiverUICore. Its view data has abstract field types
# (`Union{Missing, Unitful.Quantity}`, `ArrowSummary{P <: NamedTuple}`), which the code that
# compiles to WebAssembly cannot hold, so everything is turned here into concrete types, with
# the quantities already formatted by UICore's `format`. The views never touch UICore's view
# types; they read these.

# types of the layers below, reached through UICore (they are not dependencies of the app)
const U = BrewQuiverUICore.Unitful
const Remaining = BrewQuiverUICore.Remaining
const At = BrewQuiverUICore.At
const AbstractIngredient = BrewQuiverUICore.AbstractIngredient
const Amount = BrewQuiverUICore.Amount
const Setting = BrewQuiverUICore.Setting
const Target = BrewQuiverUICore.Target
const Portion = BrewQuiverUICore.Portion
const Contents = BrewQuiverUICore.Contents
const AbstractParameter = BrewQuiverUICore.AbstractParameter
const nodeview = BrewQuiverUICore.nodeview

"The concrete type of the sessions the app holds (a field of an abstract type does not compile to WebAssembly)."
const AppSession = Session{BrewQuiverUICore.History{typeof(time)}}

const KIND_LOT = Int8(1)
const KIND_STAGE = Int8(2)
const KIND_PRODUCT = Int8(3)

const DETAIL_NONE = Int8(0)
const DETAIL_NODE = Int8(1)
const DETAIL_ARROW = Int8(2)

"A pair of texts: a name and its value, formatted."
struct KV
    key::String
    value::String
end

"One node of the quiver, as the views need it."
struct NodeInfo
    label::Symbol
    name::String
    vessel::String            # "" when the node is in no vessel
    kind::Int8                # KIND_LOT, KIND_STAGE or KIND_PRODUCT
    contents::String
    volume::String
    gravity::String
    abv::String
    ibu::String
    srm::String
    temperature::String
    ph::String
    has_color::Bool
    color::ColorRGBA
    warnings::Vector{String}
    changed::Bool
    selected::Bool
    x::Float32                # the layer of the layout
    y::Float32                # the slot of the layout
end

"One arrow, between two nodes (indices into `ViewModel.nodes`)."
struct ArrowInfo
    source::Int
    destination::Int
    source_label::Symbol
    destination_label::Symbol
    index::Int
    kind::String
    label::String             # what the graph writes on it; "" for a plain transfer
    selected::Bool
end

"The nodes of a vessel, in the order of the table. `name` is empty for the lots."
struct VesselInfo
    name::String
    nodes::Vector{Int}
end

"A field the inspector lets the user edit: the `name` of the field (`:amount` for a lot), its text."
struct EditField
    name::Symbol
    label::String
    text::String
end

"What the inspector shows."
struct DetailInfo
    kind::Int8                # DETAIL_NONE, DETAIL_NODE or DETAIL_ARROW
    title::String
    subtitle::String
    results::Vector{KV}
    incoming::Vector{KV}
    outgoing::Vector{KV}
    contents::Vector{KV}
    warnings::Vector{String}
    edits::Vector{EditField}  # what can be typed: the amount of a lot, the fields of an arrow
    ingredient::String        # the ingredient of a lot of one; "" otherwise
end

"What the status bar shows."
struct StatusInfo
    brewed::Bool
    node_count::Int
    arrow_count::Int
    warning_count::Int
    changed_count::Int
    undo::String              # what Undo would undo; "" when nothing
    redo::String              # what Redo would redo; "" when nothing
    dirty::Bool
    file::String              # the file name; "" when the quiver has none
end

"One step of the history, newest last."
struct HistoryInfo
    description::String
    done::Bool                # false for a step undone, that Redo would redo
    saved::Bool               # the step the file was saved at
end

"A node's time in a vessel, in minutes from the start of the brew."
struct TimelineBar
    label::String
    from::Float32
    to::Float32
    overlap::Bool             # the vessel is booked for something else at the same time
end

struct TimelineRow
    vessel::String
    bars::Vector{TimelineBar}
end

"When each vessel is busy: a row per vessel, and the length of the brew in minutes."
struct TimelineInfo
    rows::Vector{TimelineRow}
    makespan::Float32
end

"One vital statistic of the product against the style: the value and the style's range (`NaN` where there is none)."
struct StyleBar
    name::String              # "OG", "FG", "ABV", "IBU", "SRM"
    label::String             # how the dial is titled
    value::Float64
    lo::Float64
    hi::Float64
    value_text::String
    range_text::String
    inside::Bool
    decimals::Int             # of the numbers written on the dial
    floor::Float64            # the scale does not go below (1.0 for a gravity in sg)
end

"""
The end beer against a BJCP style, for the Style panel: the product the dials are about (the selected one, else
the last), the style chosen for it (kept in the file, `app.style` of the product's view), and the five bars.
"""
struct StyleInfo
    has_product::Bool
    product::String
    has_style::Bool
    style_id::String
    style_name::String
    category::String
    bars::Vector{StyleBar}
    fits::Bool
    has_color::Bool
    color::ColorRGBA
    summary::String           # "Fits the style." or what is outside it
end

struct ViewModel
    nodes::Vector{NodeInfo}
    arrows::Vector{ArrowInfo}
    vessels::Vector{VesselInfo}
    detail::DetailInfo
    status::StatusInfo
    history::Vector{HistoryInfo}
    timeline::TimelineInfo
    style::StyleInfo
end

const NO_DETAIL = DetailInfo(DETAIL_NONE, "", "", KV[], KV[], KV[], KV[], String[], EditField[], "")
const NO_STATUS = StatusInfo(false, 0, 0, 0, 0, "", "", false, "")
const NO_TIMELINE = TimelineInfo(TimelineRow[], 0.0f0)
const NO_STYLE = StyleInfo(false, "", false, "", "", "", StyleBar[], false, false, rgba(0, 0, 0), "")
const EMPTY_MODEL = ViewModel(NodeInfo[], ArrowInfo[], VesselInfo[], NO_DETAIL, NO_STATUS, HistoryInfo[], NO_TIMELINE, NO_STYLE)

const DASH = "–"

# ---- small wasm-safe helpers: no `parse`, no `round(; digits)`, no `repr` ------------------------

hexdigit(c::UInt8) = c >= 0x61 ? c - 0x57 : (c >= 0x41 ? c - 0x37 : c - 0x30)

"The color of `\"#rrggbb\"`."
function hex_color(c::String)::ColorRGBA
    b = codeunits(c)
    length(b) == 7 || return rgba(120, 120, 120)
    return rgba(hexdigit(b[2]) * 0x10 + hexdigit(b[3]), hexdigit(b[4]) * 0x10 + hexdigit(b[5]),
                hexdigit(b[6]) * 0x10 + hexdigit(b[7]))
end

"`x` with two decimals, by integer arithmetic."
function two_decimals(x::Float64)::String
    n = round(Int, abs(x) * 100.0)
    return string(x < 0 ? "-" : "", n ÷ 100, ".", n % 100 < 10 ? "0" : "", n % 100)
end

"`x` with `n` decimals, by integer arithmetic (the values here are small)."
function fixed(x::Float64, n::Int)::String
    isfinite(x) || return "–"
    n <= 0 && return string(round(Int, x))
    scale = 1
    for _ in 1:n
        scale *= 10
    end
    k = round(Int, abs(x) * scale)
    frac = string(k % scale)
    return string(x < 0 ? "-" : "", k ÷ scale, ".", "0" ^ (n - length(frac)), frac)
end
quantity_text(x::Missing) = DASH
quantity_text(x) = format(x)

# ---- the builders ----------------------------------------------------------------------------

function node_info(sm::NodeSummary, pos::Vector{Float64})::NodeInfo
    kind = sm.kind === :lot ? KIND_LOT : (sm.kind === :product ? KIND_PRODUCT : KIND_STAGE)
    ph = sm.mash_ph === missing ? DASH : two_decimals(sm.mash_ph)
    return NodeInfo(sm.label, string(sm.label), sm.vessel === nothing ? "" : string(sm.vessel), kind,
                    sm.contents, quantity_text(sm.volume), quantity_text(sm.gravity),
                    quantity_text(sm.abv), quantity_text(sm.ibu), quantity_text(sm.srm),
                    quantity_text(sm.temperature), ph,
                    sm.color !== nothing, sm.color === nothing ? rgba(0, 0, 0) : hex_color(sm.color),
                    copy(sm.warnings), sm.changed, sm.selected,
                    Float32(pos[1]), Float32(pos[2]))
end

"What the graph writes on an arrow: its kind and its time or amount; nothing for a plain transfer."
function arrow_label(a::ArrowSummary)::String
    extra = ""
    for p in a.parameters
        if p.name === :time || p.name === :amount
            extra = p.text
            p.name === :time && break
        end
    end
    a.kind == "Transfer" && return extra
    return isempty(extra) ? a.kind : string(a.kind, " ", extra)
end

function arrow_info(a::ArrowSummary, index_of::Dict{Symbol, Int})::ArrowInfo
    return ArrowInfo(index_of[a.source], index_of[a.destination], a.source, a.destination, a.index,
                     a.kind, arrow_label(a), a.selected)
end

function node_results(x::NodeSummary)::Vector{KV}
    rows = KV[KV("Volume", quantity_text(x.volume)), KV("Gravity", quantity_text(x.gravity)),
              KV("Original gravity", quantity_text(x.original_gravity)), KV("ABV", quantity_text(x.abv)),
              KV("Bitterness", quantity_text(x.ibu)), KV("Color", quantity_text(x.srm)),
              KV("Temperature", quantity_text(x.temperature))]
    x.carbonation === missing || push!(rows, KV("Carbonation", quantity_text(x.carbonation)))
    x.mash_ph === missing || push!(rows, KV("Mash pH", two_decimals(x.mash_ph)))
    return rows
end

function node_contents(c::Union{Nothing, ContentsDetail})::Vector{KV}
    rows = KV[]
    c === nothing && return rows
    for r in c.solids
        push!(rows, KV(r.name, r.text))
    end
    for r in c.liquid
        push!(rows, KV(r.name, r.text))
    end
    return rows
end

"""
The text of the amount of a lot to retype ("4.50 kg", "10.0 L"): UICore's `amount` is the contents with the name of
the ingredient ("4.50 kg Pale ale malt"), so it is read from the row of the initial contents.
"""
function lot_amount_text(d::NodeDetail)::String
    if length(d.initial.solids) == 1 && !isempty(d.ingredient)
        return d.initial.solids[1].text
    elseif isempty(d.initial.solids) && !isempty(d.initial.liquid) && d.initial.liquid[1].value > 0
        return d.initial.liquid[1].text          # a liquor: its water
    end
    return d.amount
end

function node_detail_info(s::Session, label::Symbol)::DetailInfo
    d = node_detail(s, label)
    x = d.summary
    sub = x.vessel === nothing ? string(x.kind) : string(x.kind, "  ·  ", x.vessel)
    inc = KV[KV(string(a.source, " →"), arrow_text(a)) for a in d.incoming]
    out = KV[KV(string("→ ", a.destination), arrow_text(a)) for a in d.outgoing]
    edits = EditField[]
    # a lot of one ingredient or of a liquor has an amount to retype
    x.kind === :lot && !isempty(d.amount) && push!(edits, EditField(:amount, "Amount", lot_amount_text(d)))
    ingredient = x.kind === :lot ? d.ingredient : ""
    # a lot has no results (its contents are what it holds), a stage and a product have
    return DetailInfo(DETAIL_NODE, string(label), sub, x.kind === :lot ? KV[] : node_results(x), inc, out,
                      node_contents(d.contents), copy(x.warnings), edits, ingredient)
end

"An arrow in one line, for the lists of the inspector."
function arrow_text(a::ArrowSummary)::String
    l = arrow_label(a)
    return isempty(l) ? a.kind : l
end

function arrow_detail_info(s::Session, r::ArrowRef)::DetailInfo
    a = arrow_summary(s, r.source, r.destination, r.index)
    rows = KV[]
    edits = EditField[]
    for f in arrow_fields(s, r)
        f.editable ? push!(edits, EditField(f.name, f.label, f.text)) : f.given && push!(rows, KV(f.label, f.text))
    end
    push!(rows, KV("Duration", quantity_text(a.duration)))
    a.moved_volume === missing || push!(rows, KV("Moved volume", quantity_text(a.moved_volume)))
    a.moved_mass === missing || push!(rows, KV("Moved mass", quantity_text(a.moved_mass)))
    a.released_water === missing || push!(rows, KV("Released water", quantity_text(a.released_water)))
    a.released_co2 === missing || push!(rows, KV("Released CO₂", quantity_text(a.released_co2)))
    return DetailInfo(DETAIL_ARROW, a.kind, string(r.source, " → ", r.destination),
                      rows, KV[], KV[], KV[], String[], edits, "")
end

function detail_info(s::Session)::DetailInfo
    for r in selection(s)
        r isa NodeRef && return node_detail_info(s, r.label)
        r isa ArrowRef && return arrow_detail_info(s, r)
    end
    return NO_DETAIL
end

"Minutes of a UICore time."
minutes(x)::Float32 = Float32(U.ustrip(U.uconvert(U.u"minute", x)))

function timeline_info(s::Session)::TimelineInfo
    vb = vessel_bookings(s)
    vb === nothing && return NO_TIMELINE
    clash = Set{Symbol}()
    for o in vb.overlaps
        push!(clash, o[2]); push!(clash, o[3])
    end
    rows = TimelineRow[]
    for (v, bars) in vb.vessels
        push!(rows, TimelineRow(string(v), TimelineBar[TimelineBar(string(b.label), minutes(b.from), minutes(b.to),
                                                                  b.label in clash) for b in bars]))
    end
    return TimelineInfo(rows, minutes(vb.makespan))
end

const STYLE_KEY = "app.style"      # in the view of the product: the id of its BJCP style

"The id of the style chosen for the node `label`, or \"\"."
function style_of(s::Session, label::Symbol)::String
    v = get(nodeview(quiver(s), label), STYLE_KEY, nothing)
    return v isa String ? v : ""
end

const SG_UNIT = UnitfulBrewing.sg
const SRM_UNIT = UnitfulBrewing.SRM

"""
`x` (a gravity in sg or a color in SRM, by `role`) as UICore shows it in the units of the preferences: its number as
shown, the symbol of its unit and its decimals ("13.6 °P" is 13.6, "°P", 1). Read from UICore's text, which has the unit
conversion (a closed set of units for the WebAssembly build); `NaN` where there is no value.
"""
function shown_number(s::Session, x::Float64, role::Symbol)::Tuple{Float64, String, Int}
    isnan(x) && return NaN, "", 0
    t = format(s, role === :gravity ? x * SG_UNIT : x * SRM_UNIT; role)
    i = findfirst(' ', t)
    i === nothing && return NaN, "", 0
    num = t[1:i - 1]
    v = tryparse(Float64, num)
    dot = findfirst('.', num)
    return (v === nothing ? NaN : v), t[i + 1:end], dot === nothing ? 0 : length(num) - dot
end

"""
The measure `m` of a style check in the unit the preferences of the session give its role (gravities in sg, °P or
Brix; color in SRM, EBC or °L; ABV and IBU as they are): the numbers (value, lo, hi), their unit symbol, the decimals
and the floor of the scale. Conversion is monotonic, so what is inside stays inside.
"""
function bar_numbers(s::Session, m)::Tuple{Float64, Float64, Float64, String, Int, Float64}
    role = m.name == "OG" || m.name == "FG" ? :gravity : (m.name == "SRM" ? :color : :none)
    if role === :none
        return m.value, m.min, m.max, m.unit, m.name == "ABV" ? 1 : 0, 0.0
    end
    v, sym, dec = shown_number(s, m.value, role)
    lo, sym2, dec2 = shown_number(s, m.min, role)
    hi, _, _ = shown_number(s, m.max, role)
    isempty(sym) && (sym = sym2; dec = dec2)           # (no value: the unit of the range)
    isempty(sym) && (sym = role === :gravity ? "sg" : "SRM"; dec = role === :gravity ? 3 : 1)
    return v, lo, hi, sym, max(dec, dec2), sym == "sg" ? 1.0 : 0.0
end

function bar_texts(name::String, value::Float64, lo::Float64, hi::Float64, unit::String, dec::Int)::Tuple{String, String}
    suffix = name == "ABV" ? "%" : (name == "OG" || name == "FG") && unit != "sg" ? string(" ", unit) : ""
    vt = isnan(value) ? DASH : string(fixed(value, dec), suffix)
    rt = isnan(lo) ? "no fixed range" : string(fixed(lo, dec), "–", fixed(hi, dec), suffix)
    return vt, rt
end

function bar_label(name::String, unit::String)::String
    name == "OG" && return "Original gravity"
    name == "FG" && return "Final gravity"
    name == "IBU" && return "Bitterness (IBU)"
    name == "SRM" && return string("Color (", unit, ")")
    return name
end

"The BJCP style with the id `id` (\"18B\"), or nothing."
function style_by_id(id::String)::Union{Nothing, Style}
    for x in BJCP_STYLES
        x.id == id && return x
    end
    return nothing
end

"What the Style panel shows: the product (the selected one, else the last), its style and the comparison."
function style_info(s::Session, nodes::Vector{NodeInfo})::StyleInfo
    final = 0; picked = 0
    for (i, x) in enumerate(nodes)
        x.kind == KIND_PRODUCT || continue
        final = i
        x.selected && (picked = i)
    end
    p = picked != 0 ? picked : final
    p == 0 && return NO_STYLE
    n = nodes[p]
    id = style_of(s, n.label)
    st = style_by_id(id)       # (no exception to catch: the WebAssembly build cannot read it)
    if st === nothing
        return StyleInfo(true, string(n.label), false, "", "", "", StyleBar[], false, n.has_color, n.color, "")
    end
    chk = style_check(s, n.label, st)
    bars = StyleBar[]
    for m in chk.measures
        v, lo, hi, unit, dec, floor_ = bar_numbers(s, m)
        vt, rt = bar_texts(m.name, v, lo, hi, unit, dec)
        push!(bars, StyleBar(m.name, bar_label(m.name, unit), v, lo, hi, vt, rt, m.inside, dec, floor_))
    end
    return StyleInfo(true, string(n.label), true, st.id, st.name, st.category, bars, chk.fits,
                     n.has_color, n.color, style_summary(bars, chk.fits))
end

"A sentence: that the beer fits, or which of its numbers are outside the style and on which side."
function style_summary(bars::Vector{StyleBar}, fits::Bool)::String
    fits && return "Fits the style: all five inside."
    out = String[]
    ranged = 0
    for b in bars
        isnan(b.lo) || (ranged += 1)
        (b.inside || isnan(b.lo) || isnan(b.value)) && continue
        push!(out, string(b.name, b.value < b.lo ? " low" : " high"))
    end
    ranged == 0 && return "This style has no fixed ranges (they depend on its base style)."
    isempty(out) && return "Some numbers are not known: the quiver does not brew."
    return string("Outside the style: ", join(out, ", "), ".")
end

"""
    build_model(session) -> ViewModel

Reads the view data of `session` and turns it into the concrete, formatted `ViewModel` the
views draw. The only function that touches the view types of BrewQuiverUICore.
"""
function build_model(s::Session)::ViewModel
    pos = positions(s)
    sums = node_summaries(s)
    nodes = NodeInfo[node_info(x, pos[x.label]) for x in sums]
    index_of = Dict{Symbol, Int}(n.label => i for (i, n) in enumerate(nodes))
    arrows = ArrowInfo[arrow_info(a, index_of) for a in arrow_summaries(s)]
    # the vessels in the order of the quiver's stages, with the lots (no vessel) last
    vessels = VesselInfo[]
    lots = Int[]
    for (v, labels) in vessel_groups(s)
        idx = Int[index_of[l] for l in labels]
        v === nothing ? append!(lots, idx) : push!(vessels, VesselInfo(string(v), idx))
    end
    isempty(lots) || push!(vessels, VesselInfo("", lots))
    path = filepath(s)
    nwarn = length(warnings(s))
    status = StatusInfo(isbrewed(s), length(nodes), length(arrows), nwarn,
                        length(changed(s)), canundo(s) ? undo_description(s) : "",
                        canredo(s) ? redo_description(s) : "", isdirty(s),
                        path === nothing ? "" : basename(path))
    hist = HistoryInfo[HistoryInfo(h.description, h.done, h.saved) for h in history(s)]
    return ViewModel(nodes, arrows, vessels, detail_info(s), status, hist, timeline_info(s),
                     style_info(s, nodes))
end
