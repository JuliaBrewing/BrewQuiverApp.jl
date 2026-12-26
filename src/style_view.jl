# The style panel (under the tabs of the dock, always shown): the end beer against a BJCP style, as five dials (OG, FG, ABV, IBU, color) next to a glass
# filled with the beer's color. Each dial is a 270° gauge: the track is the scale (the style's range with half
# its width on each side, wider if the beer is further out), the arc is the style's range, the marker is the beer.
# Green inside the range, amber within a tenth of its width outside, red beyond; the number and the range are
# always written, so color is never the only signal. The glass is the maintainer's drawing (glass_data.jl).

const STYLE_ID = widget_id("style_canvas")
const STYLE_CHOOSER = widget_id("style_chooser")
const STYLE_SEARCH = widget_id("style_search")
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
    floor_ = b.name == "OG" || b.name == "FG" ? 1.0 : 0.0
    return max(lo, floor_), hi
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
        dec = bar_decimals(b.name)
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

"The canvas of the Style panel: the glass and the five dials. Drawn from the model, under the widgets, like the graph."
function style_view!(list::DrawList, ui::UIContext, st::AppState, id::WidgetID)::Nothing
    r, _ = begin_canvas!(ui, list, id)
    sy = st.model.style
    if r.w > 0.0f0 && sy.has_style
        draw!(list, r, Fill(ui.theme.bg))
        gh = min(r.h - 12.0f0, 132.0f0)
        gw = glass!(list, r.x + 12.0f0, r.y + 6.0f0, gh,
                    sy.has_color ? sy.color : rgba(200, 140, 20))
        x0 = r.x + gw + 28.0f0
        nb = length(sy.bars)
        dw = min(165.0f0, (r.x + r.w - x0 - 8.0f0) / Float32(max(nb, 1)))
        for (i, b) in enumerate(sy.bars)
            dial!(list, ui, b, x0 + dw * Float32(i - 1), r.y + 4.0f0, dw, r.h - 8.0f0)
        end
    elseif r.w > 0.0f0
        draw!(list, r, Fill(ui.theme.bg))
    end
    end_canvas!(ui, list)
    return nothing
end

"The widgets of the panel: the style and its verdict, the chooser, and the canvas of the dials."
function style_panel!(ui::UIContext, st::AppState)::Nothing
    sy = st.model.style
    ui_label!(ui, "STYLE"; size_px = 11.0f0, color = with_alpha(ui.theme.text, 0x99), bold = true)
    if !sy.has_product
        ui_label!(ui, "The quiver has no product to compare with a style."; color = with_alpha(ui.theme.text, 0x99))
        return nothing
    end
    begin_hstack!(ui; gap = 8.0f0, height = 30.0f0)
    ui_label!(ui, sy.has_style ? string(sy.style_id, "  ", sy.style_name) : "No style chosen"; bold = true)
    ui_label!(ui, string("for ", sy.product), color = with_alpha(ui.theme.text, 0x99), weight = 1.0f0)
    ui_button!(ui, widget_id("style_choose"), sy.has_style ? "Change the style…" : "Choose a style…";
               height = 26.0f0) && open_style_chooser!(st)
    sy.has_style && ui_button!(ui, widget_id("style_clear"), "Clear"; height = 26.0f0,
                               variant = VARIANT_SECONDARY) && choose_style!(st, "")
    end_container!(ui)
    if sy.has_style
        ui_label!(ui, sy.summary; color = sy.fits ? DIAL_GREEN : with_alpha(ui.theme.text, 0xd0))
        ui_canvas!(ui, STYLE_ID; height = 150.0f0, weight = 0.0f0)
    else
        ui_label!(ui, "Compare the beer with a BJCP style: OG, FG, ABV, bitterness and color, as dials.";
                  color = with_alpha(ui.theme.text, 0x99))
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
