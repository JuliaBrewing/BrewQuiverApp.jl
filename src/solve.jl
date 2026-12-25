# Solving for a target: "an original gravity of 1.050 in the fermentor, by the amount of the grain bill".
# The window picks the node, the measure, the goal and what may change; UICore's `Solve` does the rest,
# as one undoable step.

"The measures of a target: the name BrewQuiver knows it by, how it reads, and the units of the goal (by their BeerJSON names)."
struct SolveMeasure
    name::String
    label::String
    units::Vector{String}
end

const SOLVE_MEASURES = SolveMeasure[
    SolveMeasure("original_gravity", "Original gravity", ["sg", "plato", "brix"]),
    SolveMeasure("gravity", "Gravity", ["sg", "plato", "brix"]),
    SolveMeasure("volume", "Volume", ["l", "gal", "qt"]),
    SolveMeasure("abv", "ABV", ["%"]),
    SolveMeasure("ibu", "Bitterness", ["IBUs"]),
    SolveMeasure("srm", "Color", ["SRM", "EBC", "Lovi"]),
    SolveMeasure("temperature", "Temperature", ["C", "F"]),
    SolveMeasure("carbonation", "Carbonation", ["vols", "g/l"])]

"What the solver may change: a text for the dropdown, and the parameter."
struct SolveOption
    text::String
    parameter::AbstractParameter
end

"""
    solve_options(state) -> Vector{SolveOption}

The parameters to choose from: all the fermentables (every fermentable lot, scaled together), each lot's
amount, and each arrow's numeric fields.
"""
function solve_options(st::AppState)::Vector{SolveOption}
    s = st.session
    out = SolveOption[]
    s === nothing && return out
    lots = Symbol[]
    for n in st.model.nodes
        n.kind == KIND_LOT || continue
        ing = lot_ingredient(s, n.label)
        ing !== nothing && unit_role(ing) === :fermentable && push!(lots, n.label)
    end
    length(lots) > 1 && push!(out, SolveOption("all the fermentables, together", Amount(lots)))
    for n in st.model.nodes
        n.kind == KIND_LOT && push!(out, SolveOption(string("the amount of ", n.label), Amount(n.label)))
    end
    for a in arrow_summaries(s)
        for p in a.parameters
            isfinite(p.value) || continue
            push!(out, SolveOption(string(p.label, " of ", a.kind, " ", a.source, " → ", a.destination),
                                   Setting(a.source => a.destination, p.name; index = a.index)))
        end
    end
    return out
end

"The ingredient of the lot `label`, or nothing."
function lot_ingredient(s::Session, label::Symbol)
    c = node_detail(s, label).initial
    c isa Contents || return nothing
    length(c.solids) == 1 || return nothing
    x = only(c.solids)
    return x isa Portion ? x.ingredient : nothing
end

"The goal text: a number, in the unit chosen."
function parse_goal(text::String)::Float64
    t = strip(text)
    isempty(t) && throw(ArgumentError("type the value to reach"))
    v = tryparse(Float64, replace(t, ',' => '.'))
    v === nothing && throw(ArgumentError(string(repr(t), " is not a number")))
    isfinite(v) || throw(ArgumentError("the goal is not a finite number"))
    return v
end

"""
    run_solve!(state) -> Bool

Solves for the target of the window, as one step of the history; the report says what changed and what
was reached. A refusal, or a quiver the solver cannot converge on, is in the report and the status bar.
"""
function run_solve!(st::AppState)::Bool
    s = st.session
    s === nothing && return false
    empty!(st.solve_report)
    opts = solve_options(st)
    if isempty(st.model.nodes) || isempty(opts)
        push!(st.solve_report, "There is nothing to change in this quiver.")
        return false
    end
    node = st.model.nodes[clamp(Int(st.solve_node), 1, length(st.model.nodes))].label
    m = SOLVE_MEASURES[clamp(Int(st.solve_measure), 1, length(SOLVE_MEASURES))]
    unit = m.units[clamp(Int(st.solve_unit), 1, length(m.units))]
    opt = opts[clamp(Int(st.solve_vary), 1, length(opts))]
    result = Ref{Any}(nothing)
    ok = attempt!(st) do
        goal = parse_goal(text_buffer_string(st.solve_goal))
        result[] = apply!(s, Solve([Target(node, m.name, goal, unit)], AbstractParameter[opt.parameter]))
    end
    if !ok
        push!(st.solve_report, st.message)
        return false
    end
    rows = solution_rows(result[])
    push!(st.solve_report, rows.converged ? string("Solved in ", rows.iterations, " iterations.") :
                           string("Did not converge after ", rows.iterations, " iterations; the quiver keeps the last values."))
    for p in rows.parameters
        push!(st.solve_report, p.value isa U.Quantity ? string(p.name, " is now ", format(s, p.value)) :
                               string(p.name, ": all by a factor of ", fixed(p.value, 3)))
    end
    for t in rows.targets
        push!(st.solve_report, string(t.node, " ", t.quantity, ": wanted ", fixed_value(t.goal, 4),
                                      ", reached ", fixed_value(t.reached, 4)))
    end
    rows.converged || (st.message = "the solver did not converge")
    return rows.converged
end

"`x` with `n` decimals, by integer arithmetic (the values here are small)."
function fixed(x::Float64, n::Int)::String
    isfinite(x) || return "–"
    scale = 1
    for _ in 1:n
        scale *= 10
    end
    k = round(Int, abs(x) * scale)
    frac = string(k % scale)
    return string(x < 0 ? "-" : "", k ÷ scale, ".", "0" ^ (n - length(frac)), frac)
end
fixed_value(x::U.Quantity, n::Int)::String = string(fixed(Float64(U.ustrip(x)), n), " ", U.unit(x))
fixed_value(x::Real, n::Int)::String = fixed(Float64(x), n)

function open_solve!(st::AppState)::Nothing
    st.session === nothing && return nothing
    i = selected_node(st)
    i != 0 && (st.solve_node = Int32(i))
    st.solve_node = Int32(clamp(Int(st.solve_node), 1, max(1, length(st.model.nodes))))
    empty!(st.solve_report)
    st.solve_open = true
    return nothing
end

const SOLVE_ID = widget_id("solve_window")

function solve_view!(ui::UIContext, st::AppState)::Nothing
    st.solve_open || return nothing
    s = st.session
    if s === nothing || begin_modal!(ui, SOLVE_ID, "Solve for a target"; width = 620.0f0, height = 470.0f0)
        s === nothing || end_modal!(ui)
        st.solve_open = false
        return nothing
    end
    labels = String[string(n.label) for n in st.model.nodes]
    ui_label!(ui, "Reach a value at a node by changing one thing. Undo takes it back.";
              color = with_alpha(ui.theme.text, 0xb0))
    begin_hstack!(ui; gap = 8.0f0, height = 36.0f0)
    ui_label!(ui, "At"; weight = 0.0f0)
    st.solve_node = ui_dropdown!(ui, widget_id("sv_node"), st.solve_node, labels; width = 200.0f0)
    end_container!(ui)
    begin_hstack!(ui; gap = 8.0f0, height = 36.0f0)
    ui_label!(ui, "Reach"; weight = 0.0f0)
    mlabels = String[m.label for m in SOLVE_MEASURES]
    old = st.solve_measure
    st.solve_measure = ui_dropdown!(ui, widget_id("sv_measure"), st.solve_measure, mlabels; width = 200.0f0)
    st.solve_measure != old && (st.solve_unit = Int32(1))
    end_container!(ui)
    m = SOLVE_MEASURES[clamp(Int(st.solve_measure), 1, length(SOLVE_MEASURES))]
    begin_hstack!(ui; gap = 8.0f0, height = 36.0f0)
    ui_label!(ui, "Value"; weight = 0.0f0)
    ui_text_input!(ui, widget_id("sv_goal"), st.solve_goal; placeholder = "e.g. 1.050", width = 120.0f0, height = 30.0f0)
    st.solve_unit = ui_dropdown!(ui, widget_id("sv_unit"), st.solve_unit, m.units; width = 100.0f0)
    end_container!(ui)
    opts = solve_options(st)
    begin_hstack!(ui; gap = 8.0f0, height = 36.0f0)
    ui_label!(ui, "By changing"; weight = 0.0f0)
    texts = String[o.text for o in opts]
    isempty(texts) || (st.solve_vary = ui_dropdown!(ui, widget_id("sv_vary"), st.solve_vary, texts; width = 380.0f0))
    end_container!(ui)
    for line in st.solve_report
        ui_label!(ui, line; color = with_alpha(ui.theme.text, 0xd0))
    end
    ui_spacer!(ui; weight = 1.0f0)
    begin_hstack!(ui; gap = 8.0f0, height = 34.0f0)
    ui_spacer!(ui; weight = 1.0f0)
    ui_button!(ui, widget_id("sv_close"), "Close"; min_w = 90.0f0, height = 32.0f0,
               variant = VARIANT_SECONDARY) && (st.solve_open = false)
    ui_button!(ui, widget_id("sv_run"), "Solve"; min_w = 90.0f0, height = 32.0f0) && run_solve!(st)
    end_container!(ui)
    end_modal!(ui)
    return nothing
end
