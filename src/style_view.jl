# The glass and the dials: a column of its own beside the panel of the tabs, comparing one compartment of the
# quiver with a BJCP style — a glass of the liquid, and five dials (OG, FG, ABV above, IBU and the color below).
#
# It does not follow the inspector. It starts on the topmost of the last compartments that hold a liquid (the
# first bottling of a parti-gyle), and moves when the user picks another in its own selector, which offers only
# the compartments that hold a liquid, or selects one of those anywhere in the window. Selecting a lot, or an
# empty vessel, leaves it where it is: there would be no vital statistics to compare.
#
# Each dial is a 270° gauge: the track is the scale (the style's range with half its width on each side, wider if
# the beer is further out), the arc is the style's range, the marker is the beer. Green inside the range, amber
# within a tenth of its width outside, red beyond; the number and the range are always written, so color is never
# the only signal. The data and the rule are UICore's (BJCP_STYLES, style_check); the glass is the maintainer's
# drawing, flattened to polygons in glass_data.jl by tools/flatten_glass.jl.

const STYLE_ID = widget_id("style_canvas")
const STYLE_CHOOSER = widget_id("style_chooser")
const STYLE_SEARCH = widget_id("style_search")
const DIAL_MIN_RADIUS = 22.0f0         # under this the gauge is too small to read: drop a line instead
# what a dial wants under the centre of its gauge, in units of its scale: with the name and the range under
# it, with the name alone, and with neither, where the needle and its knob are what reach lowest
const DIAL_TAIL = 48.0f0
const DIAL_TAIL_LABEL = 33.0f0
const DIAL_TAIL_BARE = 22.0f0
const DIAL_KNOB = 5.0f0                # the knob at the needle's tip, which does not scale
const STYLE_NAME_SIZE = 17.0f0         # the style's name, which is the button that opens the picker
const GLASS_PANEL_HEIGHT = 112.0f0     # the tallest the glass is drawn
const DIAL_WIDTH = 142.0f0             # the widest a dial is drawn
const DIAL_PANEL_WIDTH = 436.0f0       # the column of the glass and the dials, beside the panel of the tabs
const GLASS_EMPTY = rgba(0x6a, 0x72, 0x84)   # the walls of the glass with nothing in it
const NARROW_GLASS = 88.0f0            # the glass on a phone
const NARROW_CANVAS_HEIGHT = 300.0f0   # the glass and the dials there; the detail takes the rest
const NODE_PICK = widget_id("node_pick")
const NODE_PICKER = widget_id("node_picker")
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

"The color of the arc of `b` in the theme `th`: green inside, amber within a tenth of the range's width outside, red beyond."
function dial_color(b::StyleBar, th::Theme)::ColorRGBA
    b.inside && return th.success
    w = b.hi - b.lo
    d = b.value < b.lo ? b.lo - b.value : b.value - b.hi
    return d <= 0.1 * w ? th.warning : th.danger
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

"""
A dial's radius, and what is written under it, for a box `w` by `h`. Everything below the gauge is measured
from its centre, so a short box has to give something up: the range first, then the name. Shrinking them all
instead would put the second row of dials over the first row's text, which is what a laptop's window used to
show — see `DIAL_TAIL`.
"""
function dial_fit(w::Float32, h::Float32, has_range::Bool)::Tuple{Float32, Float32, Bool, Bool}
    k = clamp(min(w / 170.0f0, h / 112.0f0), 0.62f0, 0.95f0)
    # the gauge is 1.72 r tall (the arc is open at the foot), and under its centre go the needle's reach and
    # the lines. The most that fits is taken: both lines, then the name alone, then neither.
    rad(tail, extra) = min(w * 0.30f0, (h - tail * k - extra) / 1.72f0)
    if has_range && rad(DIAL_TAIL, 0.0f0) >= DIAL_MIN_RADIUS
        return (rad(DIAL_TAIL, 0.0f0), k, true, true)
    elseif rad(DIAL_TAIL_LABEL, 0.0f0) >= DIAL_MIN_RADIUS - 4.0f0
        return (rad(DIAL_TAIL_LABEL, 0.0f0), k, true, false)
    end
    # with nothing written under it the needle's knob is what reaches lowest, and its radius is not scaled
    return (max(rad(DIAL_TAIL_BARE, DIAL_KNOB), 8.0f0), k, false, false)
end

function dial!(list::DrawList, ui::UIContext, b::StyleBar, x::Float32, y::Float32, w::Float32, h::Float32)::Nothing
    th = ui.theme
    r, k, show_label, show_range = dial_fit(w, h, !isempty(b.range_text))
    cx = x + w / 2.0f0; cy = y + r + 14.0f0 * k
    thick = 11.0f0 * k
    path = VectorPath(80)
    dial_arc!(list, path, cx, cy, r, 0.0f0, 1.0f0, thick, mix(th.bg, th.text, 1))
    has_range = !isnan(b.lo)
    if has_range
        lo, hi = dial_scale(b)
        frac(v) = Float32(clamp((v - lo) / (hi - lo), 0.0, 1.0))
        dial_arc!(list, path, cx, cy, r, frac(b.lo), frac(b.hi), thick,
                  isnan(b.value) ? mix(th.bg, th.text, 3) : dial_color(b, th))
        if !isnan(b.value)
            f = frac(b.value)
            p0 = dial_point(cx, cy, r - 15.0f0 * k, f); p1 = dial_point(cx, cy, r + 10.0f0 * k, f)
            draw!(list, Line(p0.x, p0.y, p1.x, p1.y), Stroke(th.text, 3.0f0))
            draw!(list, Circle(p1.x, p1.y, 4.5f0), Fill(th.text))
        end
        dec = b.decimals
        sx = cx - r - 4.0f0; ex = cx + r + 4.0f0; ty = cy + r * 0.42f0
        lo_s = fixed(lo, dec); hi_s = fixed(hi, dec)
        lw = measure_text_width(ui.atlas, lo_s, 10.5f0 * k)
        hw = measure_text_width(ui.atlas, hi_s, 10.5f0 * k)
        # the ends of the scale, only when the gauge is wide enough to keep them apart
        if lw + hw + 6.0f0 <= ex - sx
            draw_sdf_text!(list, ui.atlas, sx, ty, lo_s, 10.5f0 * k, with_alpha(th.text, 0x70))
            draw_sdf_text!(list, ui.atlas, ex - hw, ty, hi_s, 10.5f0 * k, with_alpha(th.text, 0x70))
        end
    end
    # the number inside the gauge; the name and the range under it, out of the gauge's way
    centered_text!(list, ui, cx, cy - 12.0f0 * k, b.value_text, 22.0f0 * k, th.text; bold = true)
    show_label && centered_text!(list, ui, cx, cy + r * 0.72f0 + 6.0f0 * k, b.label, 13.0f0 * k,
                                 with_alpha(th.text, 0xc0))
    show_range && centered_text!(list, ui, cx, cy + r * 0.72f0 + 22.0f0 * k, b.range_text, 12.0f0 * k,
                                 with_alpha(th.text, 0x90))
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

"The glass of `sy` at `x`, `y`, `height` high: filled with the liquid, or empty when there is none."
function style_glass!(list::DrawList, sy::StyleInfo, x::Float32, y::Float32, height::Float32,
                      bg::ColorRGBA)::Float32
    return sy.has_liquid ? glass!(list, x, y, height, sy.has_color ? sy.color : rgba(200, 140, 20)) :
                           empty_glass!(list, x, y, height, bg)
end

"""
The dials of `sy` in `r`, three above and two below: five in a row would be too thin to read in a column, and
on a phone they would overlap. A measure that is not known gets a dial with its ranges and no needle.
"""
function dial_rows!(list::DrawList, ui::UIContext, sy::StyleInfo, r::Rect)::Nothing
    nb = length(sy.bars)
    nb == 0 && return nothing
    nrow = nb > 3 ? 2 : 1
    rh = r.h / Float32(nrow)
    for (i, b) in enumerate(sy.bars)
        row = i <= 3 ? 0 : 1
        n = row == 0 ? min(3, nb) : nb - 3
        k = row == 0 ? i : i - 3
        dw = min(DIAL_WIDTH, r.w / Float32(max(n, 1)))
        # the last row holds fewer dials than the first: center it under them
        x0 = r.x + (r.w - dw * Float32(n)) / 2.0f0
        dial!(list, ui, b, x0 + dw * Float32(k - 1), r.y + rh * Float32(row), dw, rh)
    end
    return nothing
end

"""
The canvas of the glass and the dials, drawn from the model under the widgets, like the graph. In a column the
glass stands at the left of the dials; on a phone, where the column is as wide as the window, it goes above them.
"""
function style_view!(list::DrawList, ui::UIContext, st::AppState, id::WidgetID)::Nothing
    r, _ = begin_canvas!(ui, list, id)
    sy = st.model.style
    if r.w > 0.0f0 && sy.has_style
        draw!(list, r, Fill(ui.theme.bg))
        if st.narrow
            gh = min(NARROW_GLASS, r.h * 0.30f0)
            style_glass!(list, sy, r.x + (r.w - GLASS_WIDTH * gh / GLASS_HEIGHT) / 2.0f0, r.y + 4.0f0, gh,
                         ui.theme.bg)
            y0 = r.y + gh + 10.0f0
            dial_rows!(list, ui, sy, Rect(r.x, y0, r.w, r.y + r.h - y0))
        else
            gh = min(r.h - 10.0f0, GLASS_PANEL_HEIGHT)
            gw = style_glass!(list, sy, r.x + 6.0f0, r.y + (r.h - gh) / 2.0f0, gh, ui.theme.bg)
            x0 = r.x + gw + 14.0f0
            dial_rows!(list, ui, sy, Rect(x0, r.y + 2.0f0, r.x + r.w - x0 - 4.0f0, r.h - 4.0f0))
        end
    elseif r.w > 0.0f0
        draw!(list, r, Fill(ui.theme.bg))
    end
    end_canvas!(ui, list)
    return nothing
end

"""
The column of the glass and the dials, beside the panel of the tabs: the compartment they are about and its
style above, the verdict and the chooser under it, and the canvas below. A quiver with no liquid in it yet has
nothing to compare, and says so.
"""
function dial_panel!(ui::UIContext, st::AppState)::Nothing
    sy = st.model.style
    begin_vstack!(ui; gap = 0.0f0, width = DIAL_PANEL_WIDTH, weight = 0.0f0,
                  padding = Edges(0.0f0, 12.0f0, 0.0f0, 12.0f0))
    if !sy.has_style
        ui_label!(ui, "GLASS"; size_px = 11.0f0, color = ui.theme.text_muted, bold = true)
        ui_label!(ui, sy.has_node ? "Nothing in the quiver holds a liquid yet." : "The quiver is empty.";
                  color = ui.theme.text_muted)
        ui_spacer!(ui; weight = 1.0f0)
        end_container!(ui)
        return nothing
    end
    # three rows, not two: the verdict can be a sentence ("Outside the style: FG high, ABV low.") and a
    # label does not shorten itself, so it is given a row of its own to run along
    # the name is the chooser: clicking it opens the picker, so there is no button beside it saying so
    begin_hstack!(ui; gap = 8.0f0, height = 26.0f0)
    ui_button!(ui, widget_id("style_choose"), string(sy.style_id, "  ", sy.style_name);
               variant = VARIANT_GHOST, height = 26.0f0, weight = 1.0f0, min_w = 0.0f0,
               font_size = STYLE_NAME_SIZE, text_align = TEXT_START, text_color = ui.theme.text) &&
        open_style_chooser!(st)
    ui_button!(ui, NODE_PICK, string(sy.node, "  ▾"); height = 24.0f0, variant = VARIANT_SECONDARY) &&
        (st.node_pick_open = !st.node_pick_open)
    end_container!(ui)
    begin_hstack!(ui; gap = 8.0f0, height = 26.0f0)
    ui_label!(ui, sy.guessed ? "closest match — not saved — click it to choose" : "saved with the quiver";
              size_px = 11.0f0, color = ui.theme.text_muted)
    ui_spacer!(ui; weight = 1.0f0)
    sy.guessed || ui_button!(ui, widget_id("style_clear"), "Clear"; height = 24.0f0,
                             variant = VARIANT_SECONDARY) && choose_style!(st, "")
    end_container!(ui)
    ui_label!(ui, sy.summary; size_px = 12.0f0,
              color = sy.fits ? ui.theme.success : with_alpha(ui.theme.text, 0xd0))
    ui_canvas!(ui, STYLE_ID; weight = 1.0f0)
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
    ui_label!(ui, "INSPECTOR"; size_px = 11.0f0, color = ui.theme.text_muted, bold = true)
    if !sy.has_node
        ui_label!(ui, "The quiver is empty."; color = ui.theme.text_muted)
        return nothing
    end
    if sy.has_style
        begin_hstack!(ui; gap = 8.0f0, padding = Edges(0.0f0, 10.0f0), height = 30.0f0)
        ui_button!(ui, widget_id("style_choose"), string(sy.style_id, "  ", sy.style_name);
                   variant = VARIANT_GHOST, height = 30.0f0, weight = 1.0f0, min_w = 0.0f0,
                   font_size = STYLE_NAME_SIZE, text_align = TEXT_START, text_color = ui.theme.text) &&
            open_style_chooser!(st)
        end_container!(ui)
        begin_hstack!(ui; gap = 8.0f0, padding = Edges(0.0f0, 10.0f0), height = 28.0f0)
        ui_label!(ui, "for"; color = ui.theme.text_muted)
        ui_button!(ui, NODE_PICK, string(sy.node, "  ▾"); height = 26.0f0, variant = VARIANT_SECONDARY) &&
            (st.node_pick_open = !st.node_pick_open)
        ui_spacer!(ui; weight = 1.0f0)
        sy.guessed && ui_label!(ui, "closest match"; size_px = 11.0f0,
                                color = ui.theme.text_muted)
        end_container!(ui)
        ui_label!(ui, sy.summary; color = sy.fits ? ui.theme.success : with_alpha(ui.theme.text, 0xd0))
        ui_canvas!(ui, STYLE_ID; height = NARROW_CANVAS_HEIGHT, weight = 0.0f0)
    end
    begin_scroll!(ui, widget_id("narrow_detail"); weight = 1.0f0)
    inspector_view!(ui, st)
    end_scroll!(ui)
    return nothing
end

"""
The selector of the compartment the glass and the dials are about: those of the quiver that hold a liquid, by
vessel. Picking one moves the dials and nothing else — the selection, and so the inspector at the foot, stays
where it was.
"""
function node_picker_view!(ui::UIContext, st::AppState)::Nothing
    st.node_pick_open || return nothing
    anchor = widget_rect(ui, NODE_PICK)
    if !begin_popover!(ui, NODE_PICKER, anchor, true; width = 280.0f0, height = 320.0f0)
        st.node_pick_open = false
        return nothing
    end
    ui_label!(ui, "A glass of which one"; bold = true)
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
        st.dial_node = chosen
        refresh!(st)
    end
    return nothing
end

"The popover to choose a style: a search over the names, the categories and the ids of the BJCP guidelines."
function style_chooser_view!(ui::UIContext, st::AppState)::Nothing
    st.style_open || return nothing
    anchor = widget_rect(ui, widget_id("style_choose"))
    if !begin_popover!(ui, STYLE_CHOOSER, anchor, true; width = 420.0f0, height = 452.0f0)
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
    # the ones the beer is already inside, by UICore's reckoning: marked with a tick in the list, and on
    # their own when the button is pressed. The closest one is what the dials fall back on anyway.
    begin_hstack!(ui; gap = 8.0f0, height = 26.0f0)
    n = length(st.style_fits)
    ui_label!(ui, n == 0 ? "None of the styles fits all five" :
                  n == 1 ? "1 style fits all five" : string(n, " styles fit all five");
              size_px = 11.0f0, color = n == 0 ? ui.theme.text_muted : ui.theme.success)
    ui_spacer!(ui; weight = 1.0f0)
    ui_button!(ui, widget_id("style_fits_only"), st.style_fits_only ? "Show every style" : "Only these";
               height = 24.0f0, disabled = n == 0,
               variant = st.style_fits_only ? VARIANT_PRIMARY : VARIANT_SECONDARY) &&
        set_style_fits_only!(st, !st.style_fits_only)
    end_container!(ui)
    begin_scroll!(ui, widget_id("style_hits"); weight = 1.0f0)
    chosen = 0
    isempty(st.style_hits) && ui_label!(ui, "No style matches."; color = ui.theme.text_muted)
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
