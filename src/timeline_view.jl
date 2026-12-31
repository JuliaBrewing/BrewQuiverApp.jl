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
            scale = w / tl.makespan
            step = axis_step(tl.makespan)
            # the axis
            t = 0.0f0
            while t <= tl.makespan + 0.001f0
                x = x0 + t * scale
                draw!(list, Rect(x, r.y + TL_AXIS_H - 4.0f0, 1.0f0, r.h - TL_AXIS_H + 4.0f0), Fill(with_alpha(th.text, 0x1c)))
                draw_sdf_text!(list, ui.atlas, x + 3.0f0, r.y + 5.0f0, duration_text(t), 11.0f0, th.text_muted)
                t += step
            end
            mouse = Vec2(ui.input.mouse_x, ui.input.mouse_y)
            clicked = can_interact && ui.input.mouse_clicked
            for (k, row) in enumerate(tl.rows)
                y = r.y + TL_AXIS_H + (k - 1) * TL_ROW_H
                y + TL_ROW_H > r.y + r.h && break
                draw!(list, Rect(r.x, y + TL_ROW_H - 1.0f0, r.w, 1.0f0), Fill(with_alpha(th.text, 0x14)))
                draw_sdf_text!(list, ui.atlas, r.x + 8.0f0, y + 8.0f0, row.vessel, 12.5f0, with_alpha(th.text, 0xd0); bold = true)
                for b in row.bars
                    bx = x0 + b.from * scale
                    bw = max((b.to - b.from) * scale, 4.0f0)
                    bar = Rect(bx, y + 4.0f0, bw, TL_ROW_H - 9.0f0)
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
                           string("The brew takes ", duration_text(tl.makespan), "."), 11.0f0, th.text_muted)
        end
    end
    end_canvas!(ui, list)
    return nothing
end
