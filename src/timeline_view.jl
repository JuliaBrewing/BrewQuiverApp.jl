# The Timeline tab: when each vessel is busy, a bar for each node from when it is filled to when it is
# emptied (a product, until the end), on a time axis. A bar that clashes with another of the same
# vessel is red; clicking a bar selects the node. Concrete types and `isa`-free arithmetic only: it
# draws from the model, not from UICore.

const TIMELINE_ID = widget_id("timeline")
const TL_LABEL_W = 110.0f0     # the column of the vessel names
const TL_AXIS_H = 26.0f0
const TL_ROW_H = 30.0f0
const TL_STEPS = Float32[1, 5, 10, 15, 30, 60, 120, 240, 360, 720, 1440, 2880, 10080, 20160, 43200]

"A time of `m` minutes as `2 h 30 min`, `3 d`: whole units, by integer arithmetic."
function duration_text(m::Float32)::String
    t = round(Int, abs(m))
    t == 0 && return "0"
    d = t ÷ 1440
    h = (t % 1440) ÷ 60
    mi = t % 60
    out = ""
    d > 0 && (out = string(d, " d"))
    h > 0 && (out = isempty(out) ? string(h, " h") : string(out, " ", h, " h"))
    mi > 0 && d == 0 && (out = isempty(out) ? string(mi, " min") : string(out, " ", mi, " min"))
    return out
end

"The step of the time axis giving about eight marks."
function axis_step(makespan::Float32)::Float32
    for s in TL_STEPS
        makespan / s <= 9.0f0 && return s
    end
    return TL_STEPS[end]
end

"Index in `st.model.nodes` of the node `label`, or 0."
function node_index(st::AppState, label::String)::Int
    for (i, n) in enumerate(st.model.nodes)
        string(n.label) == label && return i
    end
    return 0
end

const TL_MIN_SPAN = 2.0f0      # the shortest window, in minutes: two minutes across the panel
const TL_FOOT_H = 20.0f0       # the line under the rows, which they do not run into

"The window of the brew the Timeline shows: the first minute and how many minutes, clamped to the brew."
function timeline_window(st::AppState, makespan::Float32)::Tuple{Float32, Float32}
    span = st.tl_span <= 0.0f0 ? makespan : clamp(st.tl_span, TL_MIN_SPAN, makespan)
    from = clamp(st.tl_from, 0.0f0, max(makespan - span, 0.0f0))
    return (from, span)
end

"Shows the whole brew again."
function timeline_whole!(st::AppState)::Nothing
    st.tl_from = 0.0f0
    st.tl_span = 0.0f0
    return nothing
end

"""
Multiplies the window by `factor` (smaller zooms in), keeping the minute under `at`, a fraction of the panel
from its left edge. The window never leaves the brew nor falls under `TL_MIN_SPAN`.
"""
function timeline_zoom!(st::AppState, makespan::Float32, factor::Float32, at::Float32)::Nothing
    makespan <= 0.0f0 && return nothing
    from, span = timeline_window(st, makespan)
    held = from + clamp(at, 0.0f0, 1.0f0) * span
    new = clamp(span * factor, TL_MIN_SPAN, makespan)
    st.tl_span = new >= makespan ? 0.0f0 : new
    st.tl_from = clamp(held - clamp(at, 0.0f0, 1.0f0) * new, 0.0f0, max(makespan - new, 0.0f0))
    return nothing
end

"Shows the minutes from `a` to `b`, whichever way round they were drawn."
function timeline_frame!(st::AppState, makespan::Float32, a::Float32, b::Float32)::Nothing
    lo, hi = a <= b ? (a, b) : (b, a)
    span = clamp(hi - lo, TL_MIN_SPAN, makespan)
    st.tl_span = span >= makespan ? 0.0f0 : span
    st.tl_from = clamp(lo, 0.0f0, max(makespan - span, 0.0f0))
    return nothing
end

"""
The row of buttons over the Timeline: the window it shows, and the ways to change it. Drawn as widgets, over
the canvas that draws the bars.
"""
function timeline_bar!(ui::UIContext, st::AppState)::Nothing
    tl = st.model.timeline
    makespan = tl.makespan
    from, span = timeline_window(st, makespan)
    begin_hstack!(ui; gap = 6.0f0, height = 28.0f0, padding = Edges(0.0f0, 6.0f0, 2.0f0, 6.0f0))
    if makespan <= 0.0f0
        ui_label!(ui, "No schedule"; size_px = 11.0f0, color = ui.theme.text_muted)
        end_container!(ui)
        return nothing
    end
    whole = st.tl_span <= 0.0f0
    ui_label!(ui, whole ? string("The whole brew: ", duration_text(makespan)) :
                          string(duration_text(from), " to ", duration_text(from + span));
              size_px = 11.0f0, color = ui.theme.text_muted)
    ui_spacer!(ui; weight = 1.0f0)
    ui_button!(ui, widget_id("tl_out"), "−"; height = 24.0f0, variant = VARIANT_SECONDARY,
               disabled = whole) && timeline_zoom!(st, makespan, 2.0f0, 0.5f0)
    ui_button!(ui, widget_id("tl_in"), "+"; height = 24.0f0, variant = VARIANT_SECONDARY,
               disabled = span <= TL_MIN_SPAN) && timeline_zoom!(st, makespan, 0.5f0, 0.5f0)
    ui_button!(ui, widget_id("tl_whole"), "Whole brew"; height = 24.0f0, variant = VARIANT_SECONDARY,
               disabled = whole) && timeline_whole!(st)
    end_container!(ui)
    return nothing
end

function timeline_view!(list::DrawList, ui::UIContext, st::AppState, id::WidgetID)::Nothing
    dock_tab(st) == Int32(4) || return nothing     # the Timeline tab; its canvas keeps the last rectangle
    r, can_interact = begin_canvas!(ui, list, id)
    if r.w > 0.0f0
        th = ui.theme
        tl = st.model.timeline
        draw!(list, r, Fill(th.bg))
        if isempty(tl.rows) || tl.makespan <= 0.0f0
            draw_sdf_text!(list, ui.atlas, r.x + 12.0f0, r.y + 10.0f0, "Nothing to schedule: the quiver does not brew.",
                           13.0f0, th.text_muted)
        else
            x0 = r.x + TL_LABEL_W
            w = max(r.w - TL_LABEL_W - 16.0f0, 40.0f0)
            from, span = timeline_window(st, tl.makespan)
            scale = w / span
            step = axis_step(span)
            mouse = Vec2(ui.input.mouse_x, ui.input.mouse_y)
            over = can_interact && hit_test(r, mouse)
            # the wheel zooms about the pointer, as it does on the quiver
            if over && ui.input.wheel_y != 0.0f0
                at = (mouse.x - x0) / w
                for _ in 1:abs(round(Int, ui.input.wheel_y))
                    timeline_zoom!(st, tl.makespan, ui.input.wheel_y > 0.0f0 ? 0.8f0 : 1.25f0, at)
                end
                from, span = timeline_window(st, tl.makespan)
                scale = w / span
                step = axis_step(span)
            end
            # the axis, from the first mark at or before the left edge of the window
            t = floor(from / step) * step
            while t <= from + span + 0.001f0
                x = x0 + (t - from) * scale
                if x >= x0 - 0.5f0
                    draw!(list, Rect(x, r.y + TL_AXIS_H - 4.0f0, 1.0f0, r.h - TL_AXIS_H + 4.0f0), Fill(with_alpha(th.text, 0x1c)))
                    draw_sdf_text!(list, ui.atlas, x + 3.0f0, r.y + 5.0f0, duration_text(t), 11.0f0, th.text_muted)
                end
                t += step
            end
            # a frame drawn across the axis strip chooses the window
            axis = Rect(x0, r.y, w, TL_AXIS_H)
            if can_interact && ui.input.mouse_clicked && hit_test(axis, mouse)
                st.tl_drag = true
                st.tl_drag_x0 = mouse.x
                st.tl_drag_x1 = mouse.x
            elseif st.tl_drag && ui.input.mouse_down
                st.tl_drag_x1 = mouse.x
            elseif st.tl_drag
                st.tl_drag = false
                a0 = from + (min(st.tl_drag_x0, st.tl_drag_x1) - x0) / scale
                b0 = from + (max(st.tl_drag_x0, st.tl_drag_x1) - x0) / scale
                b0 - a0 >= 1.0f0 && timeline_frame!(st, tl.makespan, a0, b0)
                from, span = timeline_window(st, tl.makespan)
                scale = w / span
            end
            if st.tl_drag
                fx = min(st.tl_drag_x0, st.tl_drag_x1)
                fw = abs(st.tl_drag_x1 - st.tl_drag_x0)
                draw!(list, Rect(fx, r.y, fw, r.h), Fill(with_alpha(th.accent, 0x30)))
            end
            clicked = can_interact && ui.input.mouse_clicked && !st.tl_drag
            for (k, row) in enumerate(tl.rows)
                y = r.y + TL_AXIS_H + (k - 1) * TL_ROW_H
                y + TL_ROW_H > r.y + r.h - TL_FOOT_H && break   # the line at the foot keeps its own room
                draw!(list, Rect(r.x, y + TL_ROW_H - 1.0f0, r.w, 1.0f0), Fill(with_alpha(th.text, 0x14)))
                draw_sdf_text!(list, ui.atlas, r.x + 8.0f0, y + 8.0f0, row.vessel, 12.5f0, with_alpha(th.text, 0xd0); bold = true)
                for b in row.bars
                    (b.to < from || b.from > from + span) && continue   # outside the window
                    bx = x0 + (b.from - from) * scale
                    bw = max((b.to - b.from) * scale, 4.0f0)
                    # clipped to the panel, so that a bar running off the left edge still shows
                    left = max(bx, x0)
                    bw = bx + bw - left
                    bw = min(bw, x0 + w - left)
                    bw <= 0.0f0 && continue
                    bar = Rect(left, y + 4.0f0, bw, TL_ROW_H - 9.0f0)
                    i = node_index(st, b.label)
                    sel = i != 0 && st.model.nodes[i].selected
                    base = b.overlap ? th.danger : th.accent
                    draw!(list, RoundedRect(bar.x, bar.y, bar.w, bar.h, 4.0f0), Fill(with_alpha(base, sel ? 0xff : 0x90)))
                    sel && draw!(list, RoundedRect(bar.x, bar.y, bar.w, bar.h, 4.0f0), Stroke(th.text, 1.5f0))
                    ink = !sel ? th.text : (b.overlap ? ui.tokens.on_danger : ui.tokens.on_accent)
                    # the name, if it fits
                    tw = measure_text_width(ui.atlas, b.label, 11.0f0)
                    tw + 8.0f0 <= bw && draw_sdf_text!(list, ui.atlas, bar.x + 4.0f0, bar.y + 4.0f0, b.label, 11.0f0, ink)
                    if clicked && i != 0 && hit_test(bar, mouse)
                        select_node!(st, i)
                        st.reveal = true
                    end
                end
            end
            draw_sdf_text!(list, ui.atlas, r.x + 8.0f0, r.y + r.h - 18.0f0,
                           st.tl_span <= 0.0f0 ?
                               string("The brew takes ", duration_text(tl.makespan),
                                      ". Draw across the times above to look closer.") :
                               string("Showing ", duration_text(span), " of ", duration_text(tl.makespan), "."),
                           11.0f0, th.text_muted)
        end
    end
    end_canvas!(ui, list)
    return nothing
end
