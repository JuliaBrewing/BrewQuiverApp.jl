# The graph: the quiver as layered cards in vessel bands, with arrows between them. A custom
# canvas (Strata has no node-graph widget), drawn from the view model with the positions of
# the layout of UICore: `x` is the layer, `y` the slot.

const CARD_W = 156.0f0
const CARD_H = 52.0f0
const LAYER_DX = 232.0f0      # world units per layer
const SLOT_DY = 104.0f0       # and per slot; room for the band of a vessel and the gap to the next
const ZOOM_MIN = 0.25f0
const ZOOM_MAX = 2.5f0
const ZOOM_STEP = 1.25f0
const TEXT_ZOOM = 0.6f0       # below this the cards drop their text: the overview
const DRAG_SLOP = 4.0f0       # pixels the pointer may move and still be a click

# ---- the camera ----------------------------------------------------------------------------------

"The screen position of the world point (`wx`, `wy`), with the graph in `r`."
@inline function to_screen(st::AppState, r::Rect, wx::Float32, wy::Float32)::Vec2
    return Vec2(r.x + r.w / 2.0f0 + (wx - st.cx) * st.zoom, r.y + r.h / 2.0f0 + (wy - st.cy) * st.zoom)
end

"The card of the node `n` on the screen."
function card_rect(st::AppState, r::Rect, n::NodeInfo)::Rect
    p = to_screen(st, r, n.x * LAYER_DX, n.y * SLOT_DY)
    return Rect(p.x, p.y, CARD_W * st.zoom, CARD_H * st.zoom)
end

function center_on!(st::AppState, n::NodeInfo)::Nothing
    st.cx = n.x * LAYER_DX + CARD_W / 2.0f0
    st.cy = n.y * SLOT_DY + CARD_H / 2.0f0
    return nothing
end

"""
Places the camera for a quiver just opened, at 100%: on the selection if there is one, else with the
first layer at the left edge of the graph, the quiver centered vertically.
"""
function place_camera!(st::AppState, r::Rect)::Nothing
    nodes = st.model.nodes
    isempty(nodes) && return nothing
    st.zoom = 1.0f0
    i = selected_node(st)
    if i != 0
        center_on!(st, nodes[i])
    else
        x0 = nodes[1].x; y0 = nodes[1].y; y1 = nodes[1].y
        for n in nodes
            x0 = min(x0, n.x); y0 = min(y0, n.y); y1 = max(y1, n.y)
        end
        st.cx = x0 * LAYER_DX + r.w / 2.0f0 - 48.0f0
        st.cy = (y0 + y1) / 2.0f0 * SLOT_DY + CARD_H / 2.0f0
    end
    st.centered = true
    return nothing
end

"Zooms by `factor` around the screen point (`px`, `py`), which stays where it is."
function zoom_at!(st::AppState, r::Rect, factor::Float32, px::Float32, py::Float32)::Nothing
    z = clamp(st.zoom * factor, ZOOM_MIN, ZOOM_MAX)
    z == st.zoom && return nothing
    wx = st.cx + (px - (r.x + r.w / 2.0f0)) / st.zoom
    wy = st.cy + (py - (r.y + r.h / 2.0f0)) / st.zoom
    st.zoom = z
    st.cx = wx - (px - (r.x + r.w / 2.0f0)) / z
    st.cy = wy - (py - (r.y + r.h / 2.0f0)) / z
    return nothing
end

"Zooms around the middle of the graph (the buttons and the keys)."
zoom_by!(st::AppState, r::Rect, factor::Float32) = zoom_at!(st, r, factor, r.x + r.w / 2.0f0, r.y + r.h / 2.0f0)

"Fits the whole quiver in the graph (never above 100%)."
function fit!(st::AppState, r::Rect)::Nothing
    nodes = st.model.nodes
    isempty(nodes) && return nothing
    x0 = x1 = nodes[1].x
    y0 = y1 = nodes[1].y
    for n in nodes
        x0 = min(x0, n.x); x1 = max(x1, n.x)
        y0 = min(y0, n.y); y1 = max(y1, n.y)
    end
    w = (x1 - x0) * LAYER_DX + CARD_W
    h = (y1 - y0) * SLOT_DY + CARD_H
    pad = 80.0f0
    st.zoom = clamp(min((r.w - pad) / w, (r.h - pad) / h, 1.0f0), ZOOM_MIN, 1.0f0)
    st.cx = x0 * LAYER_DX + w / 2.0f0
    st.cy = y0 * SLOT_DY + h / 2.0f0
    return nothing
end

"Brings the card of the node `n` into view, if it is not."
function reveal!(st::AppState, r::Rect, n::NodeInfo)::Nothing
    c = card_rect(st, r, n)
    inside = c.x >= r.x && c.y >= r.y && c.x + c.w <= r.x + r.w && c.y + c.h <= r.y + r.h
    inside || center_on!(st, n)
    return nothing
end

# ---- the geometry of an arrow --------------------------------------------------------------------

struct Curve
    p0::Vec2
    p1::Vec2
    c0::Vec2
    c1::Vec2
end

"The curve of arrow `a` on the screen; `k` of `n` arrows between the same two cards are spread apart."
function arrow_curve(st::AppState, r::Rect, a::ArrowInfo, k::Int)::Curve
    c0 = card_rect(st, r, st.model.nodes[a.source])
    c1 = card_rect(st, r, st.model.nodes[a.destination])
    off = (k - 1) * 9.0f0 * st.zoom
    p0 = Vec2(c0.x + c0.w, c0.y + c0.h / 2.0f0 + off)
    p1 = Vec2(c1.x, c1.y + c1.h / 2.0f0 + off)
    dx = max(36.0f0 * st.zoom, abs(p1.x - p0.x) * 0.45f0)
    return Curve(p0, p1, Vec2(p0.x + dx, p0.y), Vec2(p1.x - dx, p1.y))
end

@inline function bezier(c::Curve, t::Float32)::Vec2
    u = 1.0f0 - t
    a = u * u * u; b = 3.0f0 * u * u * t; d = 3.0f0 * u * t * t; e = t * t * t
    return Vec2(a * c.p0.x + b * c.c0.x + d * c.c1.x + e * c.p1.x,
                a * c.p0.y + b * c.c0.y + d * c.c1.y + e * c.p1.y)
end

"The distance from (`px`, `py`) to the segment `a`–`b`."
function segment_distance(px::Float32, py::Float32, a::Vec2, b::Vec2)::Float32
    dx = b.x - a.x; dy = b.y - a.y
    len2 = dx * dx + dy * dy
    t = len2 == 0.0f0 ? 0.0f0 : clamp(((px - a.x) * dx + (py - a.y) * dy) / len2, 0.0f0, 1.0f0)
    ex = a.x + t * dx - px; ey = a.y + t * dy - py
    return sqrt(ex * ex + ey * ey)
end

"For each arrow, its rank among the arrows between the same two nodes (1 for the first)."
function arrow_ranks(arrows::Vector{ArrowInfo})::Vector{Int}
    ranks = Int[]
    for (i, a) in enumerate(arrows)
        k = 1
        for j in 1:(i - 1)
            b = arrows[j]
            b.source == a.source && b.destination == a.destination && (k += 1)
        end
        push!(ranks, k)
    end
    return ranks
end

# ---- hit testing -----------------------------------------------------------------------------------

"The node under (`px`, `py`), or 0. The nodes drawn last are on top."
function node_at(st::AppState, r::Rect, px::Float32, py::Float32)::Int
    nodes = st.model.nodes
    for i in length(nodes):-1:1
        c = card_rect(st, r, nodes[i])
        px >= c.x && px <= c.x + c.w && py >= c.y && py <= c.y + c.h && return i
    end
    return 0
end

"The arrow close to (`px`, `py`), or 0."
function arrow_at(st::AppState, r::Rect, px::Float32, py::Float32)::Int
    arrows = st.model.arrows
    ranks = arrow_ranks(arrows)
    best = 0
    best_d = 7.0f0
    for i in eachindex(arrows)
        cv = arrow_curve(st, r, arrows[i], ranks[i])
        prev = cv.p0
        for k in 1:24
            q = bezier(cv, Float32(k) / 24.0f0)
            d = segment_distance(px, py, prev, q)
            d < best_d && (best_d = d; best = i)
            prev = q
        end
    end
    return best
end

# ---- the pointer ------------------------------------------------------------------------------------

# Command on a Mac, the Windows key elsewhere: SDL reports them in the modifiers, but Strata names only
# shift, control and alt, so the pair of bits is spelled out here (SDL's KMOD_LGUI | KMOD_RGUI).
const MOD_GUI = UInt16(0x0c00)
# What joins the chosen compartment to the one clicked. Shift and Command are there for the Mac, where the
# window server turns a control-click into a right-click before the application ever sees it.
const JOIN_MODS = MOD_SHIFT | MOD_CTRL | MOD_GUI

const PORT_R = 6.0f0
const PORT_HIT = 13.0f0       # the smallest the target of the port gets, in pixels of the screen

"""
The radius the port is drawn with on a card of height `c.h` at zoom `z`: it grows with the zoom but never
falls under `PORT_R`, so that it can still be seen and aimed at in an overview, and never outgrows the card.
"""
port_radius(c::Rect, z::Float32)::Float32 = min(max(PORT_R, PORT_R * z), max(c.h / 2.0f0, 2.0f0))

"""
Whether (`px`, `py`) takes hold of the port of the card `c`: the dot itself, with a target of at least
`PORT_HIT` pixels whatever the zoom, or the right edge of the card, which is where the pointer goes when the
dot is small. Without the edge the port is a nine-pixel circle, and missing it moves the card instead.
"""
function on_port(c::Rect, z::Float32, px::Float32, py::Float32)::Bool
    cx = c.x + c.w; cy = c.y + c.h / 2.0f0
    r = max(PORT_HIT, (PORT_R + 3.0f0) * z)
    dx = px - cx; dy = py - cy
    dx * dx + dy * dy <= r * r && return true
    return px >= cx - r && px <= cx + r && py >= c.y && py <= c.y + c.h
end

"The world point under the screen point (`px`, `py`)."
function to_world(st::AppState, r::Rect, px::Float32, py::Float32)::Vec2
    return Vec2(st.cx + (px - (r.x + r.w / 2.0f0)) / st.zoom, st.cy + (py - (r.y + r.h / 2.0f0)) / st.zoom)
end

"Drops what the pointer was doing on the graph (the key Escape), undoing a move in progress."
function cancel_pointer!(st::AppState)::Nothing
    st.dragging && end_drag!(st; keep = false)
    st.pressing = false
    st.press_node = 0
    st.press_port = false
    return nothing
end

"""
Handles the pointer on the graph in `r`: the wheel zooms around the pointer; dragging empty space pans;
dragging a card moves it (the frames of the drag are one step of the history); dragging from the port
on the right of a card to another connects them; a click selects the node or the arrow under it, or
clears the selection. Returns whether the selection changed.
"""
function graph_input!(st::AppState, ui::UIContext, r::Rect, can_interact::Bool)::Bool
    inp = ui.input
    mx = inp.mouse_x; my = inp.mouse_y
    inside = can_interact && mx >= r.x && mx <= r.x + r.w && my >= r.y && my <= r.y + r.h
    if inside && inp.wheel_y != 0.0f0
        # whole steps, by repeated multiplication (no fractional powers on the web)
        steps = round(Int, inp.wheel_y)
        for _ in 1:abs(steps)
            zoom_at!(st, r, steps > 0 ? ZOOM_STEP : 1.0f0 / ZOOM_STEP, mx, my)
        end
    end
    if inside && inp.mouse_clicked
        st.pressing = true; st.moved = false
        st.press_x = mx; st.press_y = my
        st.last_x = mx; st.last_y = my
        # The port of the chosen card first, and wherever it is pressed. Half of it hangs past the right
        # edge of the card, so asking the card under the pointer for it lost every press on that outer
        # half: the drag became a pan of the quiver, and the arrow never came out.
        sel = findfirst(n -> n.selected, st.model.nodes)
        st.press_port = sel !== nothing && on_port(card_rect(st, r, st.model.nodes[sel]), st.zoom, mx, my)
        i = st.press_port ? sel : node_at(st, r, mx, my)
        st.press_node = i
        if i != 0 && !st.press_port
            n = st.model.nodes[i]
            w = to_world(st, r, mx, my)
            st.grab_x = w.x - n.x * LAYER_DX
            st.grab_y = w.y - n.y * SLOT_DY
        end
        return false
    end
    st.pressing || return false
    if inp.mouse_down
        if !st.moved && (abs(mx - st.press_x) > DRAG_SLOP || abs(my - st.press_y) > DRAG_SLOP)
            st.moved = true
        end
        if st.moved
            if st.press_node != 0 && st.press_port
                st.connect_x = mx; st.connect_y = my
            elseif st.press_node != 0
                st.dragging || begin_drag!(st, st.press_node)
                w = to_world(st, r, mx, my)
                drag_to!(st, st.press_node, w.x - st.grab_x, w.y - st.grab_y)
            else
                st.cx -= (mx - st.last_x) / st.zoom
                st.cy -= (my - st.last_y) / st.zoom
            end
        end
        st.last_x = mx; st.last_y = my
        return false
    end
    # released
    st.pressing = false
    node = st.press_node; port = st.press_port
    st.press_node = 0; st.press_port = false
    if st.moved
        if st.dragging
            end_drag!(st)
            select_node!(st, node)
            return true
        elseif port && node != 0
            target = node_at(st, r, mx, my)
            target != 0 && target != node && connect_nodes!(st, node, target)
            return true
        end
        return false
    end
    # a press on the port that went nowhere: the port belongs to its card, so the card keeps the choice
    # rather than handing it to whatever lies under the dot, which out past the edge is often an arrow
    if port && node != 0
        select_node!(st, node)
        return true
    end
    i = node_at(st, r, st.press_x, st.press_y)
    if i != 0
        # A modifier and a compartment already chosen: join the two, rather than move the choice along. The
        # other ways are to drag from the port, and to add a lot while a compartment is selected.
        if (inp.key_mod & JOIN_MODS) != UInt16(0)
            j = findfirst(n -> n.selected, st.model.nodes)
            if j !== nothing && j != i
                connect_nodes!(st, j, i)
                return true
            end
        end
        select_node!(st, i)
    else
        j = arrow_at(st, r, st.press_x, st.press_y)
        j != 0 ? select_arrow!(st, j) : select_node!(st, 0)
    end
    return true
end

# ---- drawing ------------------------------------------------------------------------------------------

function draw_vessel_bands!(list::DrawList, ui::UIContext, st::AppState, r::Rect)::Nothing
    th = ui.theme
    z = st.zoom
    for v in st.model.vessels
        isempty(v.name) && continue
        x0 = Inf32; y0 = Inf32; x1 = -Inf32; y1 = -Inf32
        for i in v.nodes
            c = card_rect(st, r, st.model.nodes[i])
            x0 = min(x0, c.x); y0 = min(y0, c.y); x1 = max(x1, c.x + c.w); y1 = max(y1, c.y + c.h)
        end
        x0 -= 14.0f0 * z; y0 -= 26.0f0 * z; x1 += 14.0f0 * z; y1 += 12.0f0 * z
        draw!(list, RoundedRect(x0, y0, x1 - x0, y1 - y0, 10.0f0), Fill(with_alpha(th.accent, 0x16)))
        draw!(list, RoundedRect(x0, y0, x1 - x0, y1 - y0, 10.0f0), Stroke(with_alpha(th.accent, 0x60), 1.0f0))
        z < TEXT_ZOOM || draw_sdf_text!(list, ui.atlas, x0 + 10.0f0, y0 + 5.0f0, uppercase(v.name),
                                         11.5f0 * max(z, 0.8f0), with_alpha(th.text, 0xb0); bold = true)
    end
    return nothing
end

function draw_arrows!(list::DrawList, ui::UIContext, st::AppState, r::Rect)::Nothing
    th = ui.theme
    z = st.zoom
    path = VectorPath(48)
    ranks = arrow_ranks(st.model.arrows)
    for (i, a) in enumerate(st.model.arrows)
        cv = arrow_curve(st, r, a, ranks[i])
        move_to!(path, cv.p0)
        cubic_to!(path, cv.c0, cv.c1, cv.p1)
        col = a.selected ? th.accent : with_alpha(th.text, 0x70)
        draw_path!(list, path, Stroke(col, a.selected ? 2.4f0 : 1.4f0))
        draw!(list, Triangle(cv.p1, Vec2(cv.p1.x - 8.0f0 * z, cv.p1.y - 4.0f0 * z),
                             Vec2(cv.p1.x - 8.0f0 * z, cv.p1.y + 4.0f0 * z)), Fill(col))
        (isempty(a.label) || z < TEXT_ZOOM) && continue
        m = bezier(cv, 0.5f0)
        size = 11.0f0 * max(z, 0.85f0)
        tw = measure_text_width(ui.atlas, a.label, size)
        draw!(list, RoundedRect(m.x - tw / 2.0f0 - 4.0f0, m.y - size / 2.0f0 - 2.0f0, tw + 8.0f0, size + 4.0f0, 4.0f0),
              Fill(with_alpha(th.surface, 0xe6)))
        draw_sdf_text!(list, ui.atlas, m.x - tw / 2.0f0, m.y - size / 2.0f0 - 1.0f0, a.label, size,
                       with_alpha(th.text, 0xd0))
    end
    return nothing
end

function draw_cards!(list::DrawList, ui::UIContext, st::AppState, r::Rect)::Nothing
    th = ui.theme
    z = st.zoom
    for n in st.model.nodes
        c = card_rect(st, r, n)
        (c.x > r.x + r.w || c.y > r.y + r.h || c.x + c.w < r.x || c.y + c.h < r.y) && continue
        draw!(list, RoundedRect(c.x, c.y, c.w, c.h, 7.0f0 * z), Fill(th.surface))
        draw!(list, RoundedRect(c.x, c.y, c.w, c.h, 7.0f0 * z),
              Stroke(n.selected ? th.border_focus : th.border, n.selected ? 2.6f0 : 1.0f0))
        sw = n.has_color ? n.color : with_alpha(th.text, 0x40)
        draw!(list, RoundedRect(c.x + 5.0f0 * z, c.y + 6.0f0 * z, 7.0f0 * z, c.h - 12.0f0 * z, 3.0f0 * z), Fill(sw))
        # outlined, as a beer can be nearly the color of the card
        n.has_color && draw!(list, RoundedRect(c.x + 5.0f0 * z, c.y + 6.0f0 * z, 7.0f0 * z, c.h - 12.0f0 * z, 3.0f0 * z),
                             Stroke(with_alpha(th.text, 0x60), 1.0f0))
        if z >= TEXT_ZOOM
            tx = c.x + 18.0f0 * z
            ts = 14.0f0 * max(z, 0.85f0)
            ss = 11.5f0 * max(z, 0.85f0)
            draw_sdf_text!(list, ui.atlas, tx, c.y + 6.0f0 * z, n.name, ts, th.text; bold = true)
            line2 = n.kind == KIND_LOT ? n.contents : string(n.volume, "  ", n.gravity)
            draw_sdf_text!(list, ui.atlas, tx, c.y + 6.0f0 * z + ts + 3.0f0, line2, ss, with_alpha(th.text, 0xb4))
        end
        # at every zoom, not only where the cards keep their text: the port worked in an overview but
        # could not be seen, so the arrow seemed to come out of nowhere
        n.selected && draw!(list, Circle(c.x + c.w, c.y + c.h / 2.0f0, port_radius(c, z)), Fill(th.accent))
        n.changed && draw!(list, Circle(c.x + c.w - 8.0f0 * z, c.y + 8.0f0 * z, 4.5f0 * z), Fill(th.warning))
        isempty(n.warnings) || draw!(list, Circle(c.x + c.w - 20.0f0 * z, c.y + 8.0f0 * z, 4.5f0 * z), Fill(th.danger))
    end
    return nothing
end

"The line from the card being connected from to the pointer."
function draw_connecting!(list::DrawList, ui::UIContext, st::AppState, r::Rect)::Nothing
    (st.pressing && st.press_port && st.moved && st.press_node != 0) || return nothing
    c = card_rect(st, r, st.model.nodes[st.press_node])
    draw!(list, Line(c.x + c.w, c.y + c.h / 2.0f0, st.connect_x, st.connect_y), Stroke(ui.theme.accent, 2.0f0))
    t = node_at(st, r, st.connect_x, st.connect_y)
    if t != 0 && t != st.press_node
        d = card_rect(st, r, st.model.nodes[t])
        draw!(list, RoundedRect(d.x, d.y, d.w, d.h, 7.0f0 * st.zoom), Stroke(ui.theme.accent, 3.0f0))
    end
    return nothing
end

"""
Draws the graph into the canvas `id` and handles the pointer on it. Returns whether the
selection changed.
"""
function graph_view!(list::DrawList, ui::UIContext, st::AppState, id::WidgetID)::Bool
    r, can_interact = begin_canvas!(ui, list, id)
    changed = false
    if r.w > 0.0f0
        st.centered || place_camera!(st, r)
        if st.reveal
            i = selected_node(st)
            i == 0 || reveal!(st, r, st.model.nodes[i])
            st.reveal = false
        end
        changed = graph_input!(st, ui, r, can_interact)
        draw!(list, r, Fill(ui.theme.bg))
        draw_vessel_bands!(list, ui, st, r)
        draw_arrows!(list, ui, st, r)
        draw_cards!(list, ui, st, r)
        draw_connecting!(list, ui, st, r)
    end
    end_canvas!(ui, list)
    return changed
end
