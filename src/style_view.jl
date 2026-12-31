# The inspector at the foot of the window, always shown: on the left a glass and five dials (OG, FG, ABV, IBU,
# color) comparing one node of the quiver with a BJCP style, on the right the detail of the selection
# (inspector.jl). The node is the selected one, else the last product, and a selector picks any stage or product.
# What does not apply is left blank: a node that holds no liquid gets the empty glass and five blank dials.
#
# Each dial is a 270° gauge: the track is the scale (the style's range with half its width on each side, wider if
# the beer is further out), the arc is the style's range, the marker is the beer. Green inside the range, amber
# within a tenth of its width outside, red beyond; the number and the range are always written, so color is never
# the only signal. The data and the rule are UICore's (BJCP_STYLES, style_check); the glass is the maintainer's
# drawing, flattened to polygons in glass_data.jl by tools/flatten_glass.jl.

const STYLE_ID = widget_id("style_canvas")
const STYLE_CHOOSER = widget_id("style_chooser")
const STYLE_SEARCH = widget_id("style_search")
const GLASS_PANEL_HEIGHT = 118.0f0     # the glass of the inspector
const DIAL_WIDTH = 142.0f0             # the widest a dial is drawn
const STYLE_CANVAS_WIDTH = 820.0f0     # the glass and the five dials, beside the detail
const GLASS_EMPTY = rgba(0x6a, 0x72, 0x84)   # the walls of the glass with nothing in it
const NARROW_GLASS = 88.0f0            # the glass on a phone
const NARROW_CANVAS_HEIGHT = 300.0f0   # the glass and the dials there; the detail takes the rest
const NODE_PICK = widget_id("node_pick")
const NODE_PICKER = widget_id("node_picker")
const DIAL_GREEN = rgba(80, 200, 120)
const DIAL_AMBER = rgba(240, 180, 40)
const DIAL_RED = rgba(230, 80, 80)
const DIAL_SWEEP = 270.0f0        # degrees, open at the bottom
const DIAL_START = 225.0f0        # the angle of the start of the scale, from the east, counterclockwise

"The scale of a dial: the range with half its width on each side, stretched to hold the value, not below zero."
function dial_scale(b::StyleBar)::Tuple{Float64, Float64}
    w = b.hi - b.lo
    w <= 0.0 && (w = max(abs(b.lo) * 0.1, 0.001))
    lo = b.lo - w / 2; hi = b.hi + w / 2
    if !isnan(b.value)
        lo = min(lo, b.value - 0.15 * w); hi = max(hi, b.value + 0.15 * w)
    end
    return max(lo, b.floor), hi
end

"Green inside, amber within a tenth of the range's width outside, red beyond."
function dial_color(b::StyleBar)::ColorRGBA
    b.inside && return DIAL_GREEN
    w = b.hi - b.lo
    d = b.value < b.lo ? b.lo - b.value : b.value - b.hi
    return d <= 0.1 * w ? DIAL_AMBER : DIAL_RED
end

function dial_point(cx::Float32, cy::Float32, r::Float32, f::Float32)::Vec2
    a = deg2rad(DIAL_START - DIAL_SWEEP * f)
    return Vec2(cx + r * cos(a), cy - r * sin(a))
end

"An arc of the gauge from the fraction `f0` to `f1` of the sweep."
function dial_arc!(list::DrawList, path::VectorPath, cx::Float32, cy::Float32, r::Float32, f0::Float32,
                   f1::Float32, w::Float32, col::ColorRGBA)::Nothing
    n = max(2, ceil(Int, 60.0f0 * (f1 - f0)) + 1)
    for k in 0:n - 1
        p = dial_point(cx, cy, r, f0 + (f1 - f0) * Float32(k) / Float32(n - 1))
        k == 0 ? move_to!(path, p) : line_to!(path, p)
    end
    draw_path!(list, path, Stroke(col, w))
    return nothing
end

function centered_text!(list::DrawList, ui::UIContext, cx::Float32, y::Float32, text::String, size::Float32,
                        col::ColorRGBA; bold::Bool = false)::Nothing
    tw = measure_text_width(ui.atlas, text, size)
    draw_sdf_text!(list, ui.atlas, cx - tw / 2.0f0, y, text, size, col; bold)
    return nothing
end

function dial!(list::DrawList, ui::UIContext, b::StyleBar, x::Float32, y::Float32, w::Float32, h::Float32)::Nothing
    th = ui.theme
    k = clamp(w / 170.0f0, 0.75f0, 0.95f0)
    r = min(w * 0.30f0, h * 0.33f0)
    cx = x + w / 2.0f0; cy = y + r + 14.0f0 * k
    thick = 11.0f0 * k
    path = VectorPath(80)
    dial_arc!(list, path, cx, cy, r, 0.0f0, 1.0f0, thick, rgba(42, 52, 70))
    has_range = !isnan(b.lo)
    if has_range
        lo, hi = dial_scale(b)
        frac(v) = Float32(clamp((v - lo) / (hi - lo), 0.0, 1.0))
        dial_arc!(list, path, cx, cy, r, frac(b.lo), frac(b.hi), thick,
                  isnan(b.value) ? with_alpha(th.text, 0x60) : dial_color(b))
        if !isnan(b.value)
            f = frac(b.value)
            p0 = dial_point(cx, cy, r - 15.0f0 * k, f); p1 = dial_point(cx, cy, r + 10.0f0 * k, f)
            draw!(list, Line(p0.x, p0.y, p1.x, p1.y), Stroke(th.text, 3.0f0))
            draw!(list, Circle(p1.x, p1.y, 4.5f0), Fill(th.text))
        end
        dec = b.decimals
        sx = cx - r - 4.0f0; ex = cx + r + 4.0f0; ty = cy + r * 0.42f0
        draw_sdf_text!(list, ui.atlas, sx, ty, fixed(lo, dec), 10.5f0 * k, with_alpha(th.text, 0x70))
        s = fixed(hi, dec)
        draw_sdf_text!(list, ui.atlas, ex - measure_text_width(ui.atlas, s, 10.5f0 * k), ty, s, 10.5f0 * k,
                       with_alpha(th.text, 0x70))
    end
    # the number inside the gauge; the name and the range under it, out of the gauge's way
    centered_text!(list, ui, cx, cy - 12.0f0 * k, b.value_text, 22.0f0 * k, th.text; bold = true)
    centered_text!(list, ui, cx, cy + r * 0.72f0 + 6.0f0 * k, b.label, 13.0f0 * k, with_alpha(th.text, 0xc0))
    centered_text!(list, ui, cx, cy + r * 0.72f0 + 22.0f0 * k, b.range_text, 12.0f0 * k, with_alpha(th.text, 0x90))
    return nothing
end

"Fills the polygon `pts` (x1, y1, x2, y2, ...; the drawing's units) at `scale` from (ox, oy), even-odd, by scanlines."
function fill_polygon!(list::DrawList, pts::Vector{Float32}, ox::Float32, oy::Float32, scale::Float32,
                       col::ColorRGBA)::Nothing
    n = length(pts) ÷ 2
    ymin = Inf32; ymax = -Inf32
    for i in 1:n
        y = pts[2i]
        ymin = min(ymin, y); ymax = max(ymax, y)
    end
    xs = Float32[]
    for row in floor(Int, ymin * scale):ceil(Int, ymax * scale)
        yy = (Float32(row) + 0.5f0) / scale
        empty!(xs)
        for i in 1:n
            j = i == n ? 1 : i + 1
            x0 = pts[2i - 1]; y0 = pts[2i]; x1 = pts[2j - 1]; y1 = pts[2j]
            ((y0 <= yy < y1) || (y1 <= yy < y0)) && push!(xs, x0 + (yy - y0) / (y1 - y0) * (x1 - x0))
        end
        sort!(xs)
        for k in 1:2:length(xs) - 1
            draw!(list, Rect(ox + xs[k] * scale, oy + Float32(row), (xs[k + 1] - xs[k]) * scale, 1.5f0), Fill(col))
        end
    end
    return nothing
end

"The glass, with the beer in `beer`, `height` pixels tall at (x, y); returns its width."
function glass!(list::DrawList, x::Float32, y::Float32, height::Float32, beer::ColorRGBA)::Float32
    scale = height / GLASS_HEIGHT
    fill_polygon!(list, GLASS_BODY, x, y, scale, rgba(112, 112, 128))
    fill_polygon!(list, GLASS_FOOT, x, y, scale, rgba(112, 112, 128))
    fill_polygon!(list, GLASS_BEER, x, y, scale, beer)
    fill_polygon!(list, GLASS_FOAM, x, y, scale, rgba(255, 255, 192))
    return GLASS_WIDTH * scale
end

"""
The glass with nothing in it, for a node that holds no liquid — a lot of malt, of hops, of yeast. The vessel
alone, barely above the background: what does not apply is left out, not drawn as a beer of no colour.
"""
function empty_glass!(list::DrawList, x::Float32, y::Float32, height::Float32, bg::ColorRGBA)::Float32
    scale = height / GLASS_HEIGHT
    fill_polygon!(list, GLASS_BODY, x, y, scale, GLASS_EMPTY)
    fill_polygon!(list, GLASS_FOOT, x, y, scale, GLASS_EMPTY)
    fill_polygon!(list, GLASS_BEER, x, y, scale, bg)     # the inside back to the panel: the walls are left
    return GLASS_WIDTH * scale
end

"""
The canvas of the inspector: the glass and the five dials, drawn from the model under the widgets, like the
graph. A node that holds no liquid gets the empty glass, and a measure that is not known gets a dial with its
ranges and no needle.
"""
function style_view!(list::DrawList, ui::UIContext, st::AppState, id::WidgetID)::Nothing
    r, _ = begin_canvas!(ui, list, id)
    sy = st.model.style
    narrow = st.narrow
    if r.w > 0.0f0
        draw!(list, r, Fill(ui.theme.bg))
        if sy.has_style && narrow
            gh = min(NARROW_GLASS, r.h * 0.30f0)
            gw = sy.has_liquid ? glass!(list, r.x + (r.w - GLASS_WIDTH * gh / GLASS_HEIGHT) / 2.0f0, r.y + 4.0f0,
                                        gh, sy.has_color ? sy.color : rgba(200, 140, 20)) :
                                 empty_glass!(list, r.x + (r.w - GLASS_WIDTH * gh / GLASS_HEIGHT) / 2.0f0,
                                              r.y + 4.0f0, gh, ui.theme.bg)
            # three dials, then two: five squeezed into the width of a phone would overlap
            y0 = r.y + gh + 10.0f0
            nrow = length(sy.bars) > 3 ? 2 : 1
            rh = (r.y + r.h - y0) / Float32(nrow)
            for (i, b) in enumerate(sy.bars)
                row = i <= 3 ? 0 : 1
                n = row == 0 ? min(3, length(sy.bars)) : length(sy.bars) - 3
                k = row == 0 ? i : i - 3
                dw = r.w / Float32(max(n, 1))
                dial!(list, ui, b, r.x + dw * Float32(k - 1), y0 + rh * Float32(row), dw, rh)
            end
        elseif sy.has_style
            gh = min(r.h - 12.0f0, GLASS_PANEL_HEIGHT)
            gw = sy.has_liquid ? glass!(list, r.x + 10.0f0, r.y + 6.0f0, gh,
                                        sy.has_color ? sy.color : rgba(200, 140, 20)) :
                                 empty_glass!(list, r.x + 10.0f0, r.y + 6.0f0, gh, ui.theme.bg)
            x0 = r.x + gw + 24.0f0
            nb = length(sy.bars)
            dw = min(DIAL_WIDTH, (r.x + r.w - x0 - 8.0f0) / Float32(max(nb, 1)))
            for (i, b) in enumerate(sy.bars)
                dial!(list, ui, b, x0 + dw * Float32(i - 1), r.y + 4.0f0, dw, r.h - 8.0f0)
            end
        end
    end
    end_canvas!(ui, list)
    return nothing
end

"The line of the inspector: the node the dials are about, its style, the chooser, and the verdict."
function style_line!(ui::UIContext, st::AppState)::Nothing
    sy = st.model.style
    begin_hstack!(ui; gap = 8.0f0, height = 30.0f0)
    ui_label!(ui, string(sy.style_id, "  ", sy.style_name); bold = true)
    ui_label!(ui, "for"; color = with_alpha(ui.theme.text, 0x99))
    ui_button!(ui, NODE_PICK, string(sy.node, "  ▾"); height = 26.0f0, variant = VARIANT_SECONDARY) &&
        (st.node_pick_open = !st.node_pick_open)
    sy.guessed && ui_label!(ui, "closest match — not saved"; size_px = 11.0f0,
                            color = with_alpha(ui.theme.text, 0x77))
    ui_button!(ui, widget_id("style_choose"), sy.guessed ? "Choose a style…" : "Change the style…";
               height = 26.0f0) && open_style_chooser!(st)
    sy.guessed || ui_button!(ui, widget_id("style_clear"), "Clear"; height = 26.0f0,
                             variant = VARIANT_SECONDARY) && choose_style!(st, "")
    ui_label!(ui, string("  ", sy.summary); weight = 1.0f0,
              color = sy.fits ? DIAL_GREEN : with_alpha(ui.theme.text, 0xd0))
    end_container!(ui)
    return nothing
end

"""
The inspector at the foot of the window: the glass and the dials of one node beside the detail of what is
selected. It is always there, so there is nothing to open.
"""
function inspector_panel!(ui::UIContext, st::AppState; height::Float32 = 150.0f0)::Nothing
    ui_label!(ui, "INSPECTOR"; size_px = 11.0f0, color = with_alpha(ui.theme.text, 0x99), bold = true)
    sy = st.model.style
    if !sy.has_node
        ui_label!(ui, "The quiver is empty."; color = with_alpha(ui.theme.text, 0x99))
        return nothing
    end
    sy.has_style && style_line!(ui, st)
    begin_hstack!(ui; gap = 10.0f0, height = height)
    ui_canvas!(ui, STYLE_ID; width = STYLE_CANVAS_WIDTH, weight = 0.0f0)
    begin_scroll!(ui, widget_id("inspector_scroll"); weight = 1.0f0)
    inspector_view!(ui, st)
    end_scroll!(ui)
    end_container!(ui)
    return nothing
end

"""
The inspector on a phone, on a tab of its own: the glass, the dials three and two under it, and the detail
below them. The same thing as the panel at the foot of a wide window, in one column. The canvas takes what is
left over the detail, and the glass and the dials follow it, so that nothing is drawn past the panel.
"""
function narrow_inspector!(ui::UIContext, st::AppState)::Nothing
    sy = st.model.style
    ui_label!(ui, "INSPECTOR"; size_px = 11.0f0, color = with_alpha(ui.theme.text, 0x99), bold = true)
    if !sy.has_node
        ui_label!(ui, "The quiver is empty."; color = with_alpha(ui.theme.text, 0x99))
        return nothing
    end
    if sy.has_style
        begin_hstack!(ui; gap = 8.0f0, padding = Edges(0.0f0, 10.0f0), height = 30.0f0)
        ui_label!(ui, string(sy.style_id, "  ", sy.style_name); bold = true, weight = 1.0f0)
        ui_button!(ui, widget_id("style_choose"), sy.guessed ? "Choose…" : "Change…"; height = 26.0f0) &&
            open_style_chooser!(st)
        end_container!(ui)
        begin_hstack!(ui; gap = 8.0f0, padding = Edges(0.0f0, 10.0f0), height = 28.0f0)
        ui_label!(ui, "for"; color = with_alpha(ui.theme.text, 0x99))
        ui_button!(ui, NODE_PICK, string(sy.node, "  ▾"); height = 26.0f0, variant = VARIANT_SECONDARY) &&
            (st.node_pick_open = !st.node_pick_open)
        ui_spacer!(ui; weight = 1.0f0)
        sy.guessed && ui_label!(ui, "closest match"; size_px = 11.0f0,
                                color = with_alpha(ui.theme.text, 0x77))
        end_container!(ui)
        ui_label!(ui, sy.summary; color = sy.fits ? DIAL_GREEN : with_alpha(ui.theme.text, 0xd0))
        ui_canvas!(ui, STYLE_ID; height = NARROW_CANVAS_HEIGHT, weight = 0.0f0)
    end
    begin_scroll!(ui, widget_id("narrow_detail"); weight = 1.0f0)
    inspector_view!(ui, st)
    end_scroll!(ui)
    return nothing
end

"""
The selector of the node the glass and the dials are about: every stage and product of the quiver, by vessel.
Picking one selects it, so the graph, the tables, the dials and the detail stay on the same node.
"""
function node_picker_view!(ui::UIContext, st::AppState)::Nothing
    st.node_pick_open || return nothing
    anchor = widget_rect(ui, NODE_PICK)
    if !begin_popover!(ui, NODE_PICKER, anchor, true; width = 280.0f0, height = 320.0f0)
        st.node_pick_open = false
        return nothing
    end
    ui_label!(ui, "Compare which one"; bold = true)
    begin_scroll!(ui, widget_id("node_pick_list"); weight = 1.0f0)
    chosen = Symbol("")
    for (i, c) in enumerate(st.model.choices)
        ui_button!(ui, widget_id(string("node_pick_", i)), c.text; height = 28.0f0,
                   variant = VARIANT_SECONDARY) && (chosen = c.label)
    end
    end_scroll!(ui)
    end_popover!(ui)
    if chosen != Symbol("")
        st.node_pick_open = false
        i = something(findfirst(n -> n.label == chosen, st.model.nodes), 0)
        i == 0 || (st.reveal = true; select_node!(st, i))
    end
    return nothing
end

"The popover to choose a style: a search over the names, the categories and the ids of the BJCP guidelines."
function style_chooser_view!(ui::UIContext, st::AppState)::Nothing
    st.style_open || return nothing
    anchor = widget_rect(ui, widget_id("style_choose"))
    if !begin_popover!(ui, STYLE_CHOOSER, anchor, true; width = 420.0f0, height = 420.0f0)
        st.style_open = false
        return nothing
    end
    ui_label!(ui, "Choose the BJCP style"; bold = true)
    ui.focus.focused_id == STYLE_SEARCH || (ui.focus.requested_focus = STYLE_SEARCH)
    ui_text_input!(ui, STYLE_SEARCH, st.style_buf; placeholder = "Search: name, category or number (21A)",
                   width = 396.0f0, height = 30.0f0)
    q = text_buffer_string(st.style_buf)
    if q != st.style_query
        st.style_query = q
        style_search!(st, q)
    end
    begin_scroll!(ui, widget_id("style_hits"); weight = 1.0f0)
    chosen = 0
    isempty(st.style_hits) && ui_label!(ui, "No style matches."; color = with_alpha(ui.theme.text, 0x99))
    for (i, h) in enumerate(st.style_hits)
        ui_button!(ui, widget_id(string("style_hit_", i)), h; height = 28.0f0, variant = VARIANT_SECONDARY) && (chosen = i)
    end
    end_scroll!(ui)
    if chosen == 0 && ui.input.last_key == KEY_RETURN && !isempty(st.style_hits)
        chosen = 1
    end
    end_popover!(ui)
    if chosen != 0
        st.style_open = false
        choose_style!(st, st.style_hit_ids[chosen])
    end
    return nothing
end
