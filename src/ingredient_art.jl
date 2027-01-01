# What a lot holds, drawn: the inspector at the foot puts a small still life of the ingredient beside its
# text, so that a glance at the window says malt, hop, water or salt without reading a word.
#
# The drawing comes from UICore's `lot_form` (0.0.13), which says what the lot holds as one of a closed set of
# symbols: a grain from a sugar, a hop cone from a pellet, a salt from an acid, dry yeast from a slurry. The
# color of a fermentable is the one UICore gives the lot; everything else has a color of its own.
#
# Everything here is drawn with Strata's paths and circles, at any size, so there is nothing to flatten and
# nothing to load. The shapes are placed from a fixed table of offsets rather than at random: the same lot is
# drawn the same way at every frame.
#
# Every curve is given its number of segments, and every path a capacity for all of them: a path that runs out
# of room drops the curve and says nothing, which leaves the shape a sliver of what it should be.

const ART_NONE = Int8(0)
const ART_GRAIN = Int8(1)        # a grain, or a fermentable of no other kind: a handful of grains
const ART_HOP = Int8(2)          # a whole hop: cones
const ART_CULTURE = Int8(3)      # a liquid culture: cells, budding
const ART_POWDER = Int8(4)       # a salt, a sugar, a dry extract, dry yeast: a pile of powder
const ART_WATER = Int8(5)        # a liquor, an acid, a syrup, a hop extract: droplets
const ART_PELLET = Int8(6)       # hop pellets: stubby cylinders
const ART_FRUIT = Int8(7)        # a fruit: berries on their stalks

"""
The drawing for the form UICore's `lot_form` gives a lot, one of its `LOT_FORMS`. Several forms share a
drawing and differ by their color (`art_tint`): a sugar and a salt are both a pile, an acid and a liquor both
droplets. `:none` — a stage, a product, a lot of several things — draws nothing.
"""
function art_kind(form::Symbol)::Int8
    (form === :grain || form === :fermentable) && return ART_GRAIN
    form === :sugar && return ART_POWDER
    form === :extract && return ART_WATER
    form === :fruit && return ART_FRUIT
    form === :cone && return ART_HOP
    form === :pellet && return ART_PELLET
    form === :extract_hop && return ART_WATER
    form === :dry && return ART_POWDER
    form === :slurry && return ART_CULTURE
    form === :salt && return ART_POWDER
    form === :acid && return ART_WATER
    form === :water && return ART_WATER
    return ART_NONE
end

"""
The color to draw a lot of form `form` in: the one UICore gives the lot when it has one — a fermentable, whose
color is the one the graph draws its card in — else the color of the thing itself, so that the white of a salt
is not the cream of dry yeast nor the blue of water.
"""
function art_tint(form::Symbol, color::ColorRGBA, has_color::Bool)::ColorRGBA
    has_color && (form === :grain || form === :fermentable || form === :sugar || form === :extract ||
                  form === :fruit) && return color
    (form === :grain || form === :fermentable) && return rgba(0xd9, 0xa8, 0x55)
    (form === :sugar || form === :extract) && return rgba(0xe8, 0xcd, 0x8f)
    form === :fruit && return rgba(0xb8, 0x3a, 0x5c)
    (form === :cone || form === :pellet) && return rgba(0x7b, 0xa7, 0x4e)
    form === :extract_hop && return rgba(0x5d, 0x7d, 0x32)
    form === :dry && return rgba(0xe8, 0xdc, 0xb4)
    form === :slurry && return rgba(0xe8, 0xdc, 0xb4)
    form === :salt && return rgba(0xe3, 0xe6, 0xec)
    form === :acid && return rgba(0xe6, 0xd9, 0x7a)
    return rgba(0x5c, 0xa8, 0xe0)          # water
end

# ---- the shapes ---------------------------------------------------------------------------------------

"A grain: an oval the long way, pointed at both ends, with a crease down it."
function grain!(list::DrawList, cx::Float32, cy::Float32, r::Float32, tilt::Float32, col::ColorRGBA,
                crease::ColorRGBA)::Nothing
    w = r * 0.62f0
    c = cos(tilt); s = sin(tilt)
    at(u, v) = Vec2(cx + u * c - v * s, cy + u * s + v * c)
    p = VectorPath(40)                     # 4 curves of 8 segments, and the point they start from
    move_to!(p, at(-r, 0.0f0))
    quadratic_to!(p, at(-r * 0.35f0, -w), at(0.0f0, -w), 8)
    quadratic_to!(p, at(r * 0.35f0, -w), at(r, 0.0f0), 8)
    quadratic_to!(p, at(r * 0.35f0, w), at(0.0f0, w), 8)
    quadratic_to!(p, at(-r * 0.35f0, w), at(-r, 0.0f0), 8)
    close_path!(p)
    fill_shape!(list, p, col)
    a = at(-r * 0.66f0, 0.0f0); b = at(r * 0.66f0, 0.0f0)
    draw!(list, Line(a.x, a.y, b.x, b.y), Stroke(crease, max(1.0f0, r * 0.13f0)))
    return nothing
end

"A droplet: round at the bottom, drawn to a point at the top."
function droplet!(list::DrawList, cx::Float32, cy::Float32, r::Float32, col::ColorRGBA)::Nothing
    p = VectorPath(40)                     # 3 curves of 10 segments
    move_to!(p, Vec2(cx, cy - r * 1.7f0))
    cubic_to!(p, Vec2(cx + r * 0.75f0, cy - r * 0.7f0), Vec2(cx + r, cy - r * 0.15f0),
             Vec2(cx + r, cy + r * 0.2f0), 10)
    cubic_to!(p, Vec2(cx + r, cy + r * 1.2f0), Vec2(cx - r, cy + r * 1.2f0), Vec2(cx - r, cy + r * 0.2f0), 10)
    cubic_to!(p, Vec2(cx - r, cy - r * 0.15f0), Vec2(cx - r * 0.75f0, cy - r * 0.7f0),
             Vec2(cx, cy - r * 1.7f0), 10)
    close_path!(p)
    fill_shape!(list, p, col)
    draw!(list, Circle(cx - r * 0.3f0, cy + r * 0.18f0, r * 0.22f0), Fill(with_alpha(rgba(255, 255, 255), 0x66)))
    return nothing
end

"""
Half the width of a hop cone, at the fraction `t` of its length from the tip: a parabola, pulled a little
toward the tip, so that the cone is pointed above and round below. The outline and the scales are drawn from
this same profile, so a scale can never cross the outline.
"""
function cone_half(t::Float32)::Float32
    u = t * (1.16f0 - 0.32f0 * t)
    return 4.0f0 * u * (1.0f0 - u)
end

"A hop cone: a leaf of overlapping scales, on its stem."
function hop_cone!(list::DrawList, cx::Float32, cy::Float32, h::Float32, col::ColorRGBA,
                   edge::ColorRGBA)::Nothing
    w = h * 0.62f0
    n = 13                                 # the samples down one side of the outline
    p = VectorPath(2 * n + 2)
    for i in 0:n - 1                       # the left side, from the tip down
        t = Float32(i) / Float32(n - 1)
        x = cx - w * cone_half(t)
        y = cy - h + 2.0f0 * h * t
        i == 0 ? move_to!(p, Vec2(x, y)) : line_to!(p, Vec2(x, y))
    end
    for i in n - 1:-1:0                    # and the right side, back up
        t = Float32(i) / Float32(n - 1)
        line_to!(p, Vec2(cx + w * cone_half(t), cy - h + 2.0f0 * h * t))
    end
    close_path!(p)
    fill_shape!(list, p, col)
    # the scales: four arcs across the cone, each where the one below it overlaps
    for k in 1:4
        t = 0.18f0 + 0.19f0 * Float32(k)
        y = cy - h + 2.0f0 * h * t
        half = w * cone_half(t) * 0.86f0
        q = VectorPath(16)
        move_to!(q, Vec2(cx - half, y))
        quadratic_to!(q, Vec2(cx, y + h * 0.16f0), Vec2(cx + half, y), 8)
        draw_path!(list, q, Stroke(edge, max(1.0f0, h * 0.055f0)))
    end
    draw!(list, Line(cx, cy - h, cx, cy - h * 1.24f0), Stroke(edge, max(1.0f0, h * 0.075f0)))
    return nothing
end

"A cell of yeast: a round body with a bud on its shoulder."
function yeast_cell!(list::DrawList, cx::Float32, cy::Float32, r::Float32, col::ColorRGBA,
                     edge::ColorRGBA)::Nothing
    draw!(list, Circle(cx, cy, r), Fill(col))
    draw!(list, Circle(cx, cy, r), Stroke(edge, max(1.0f0, r * 0.14f0)))
    draw!(list, Circle(cx + r * 0.78f0, cy - r * 0.72f0, r * 0.45f0), Fill(col))
    draw!(list, Circle(cx + r * 0.78f0, cy - r * 0.72f0, r * 0.45f0), Stroke(edge, max(1.0f0, r * 0.11f0)))
    return nothing
end

"A pile of powder: a heap on its base, with grains spilling at the foot."
function powder_pile!(list::DrawList, cx::Float32, cy::Float32, w::Float32, h::Float32, col::ColorRGBA,
                      shade::ColorRGBA)::Nothing
    p = VectorPath(32)                     # 2 curves of 12 segments
    move_to!(p, Vec2(cx - w, cy))
    cubic_to!(p, Vec2(cx - w * 0.52f0, cy - h * 0.30f0), Vec2(cx - w * 0.30f0, cy - h), Vec2(cx, cy - h), 12)
    cubic_to!(p, Vec2(cx + w * 0.30f0, cy - h), Vec2(cx + w * 0.52f0, cy - h * 0.30f0), Vec2(cx + w, cy), 12)
    close_path!(p)
    fill_shape!(list, p, col)
    # the shaded side, and a few grains that rolled off
    q = VectorPath(24)                     # one curve of 12 segments, and the line back
    move_to!(q, Vec2(cx, cy - h))
    cubic_to!(q, Vec2(cx + w * 0.30f0, cy - h), Vec2(cx + w * 0.52f0, cy - h * 0.30f0), Vec2(cx + w, cy), 12)
    line_to!(q, Vec2(cx, cy))
    close_path!(q)
    fill_shape!(list, q, shade)
    # (the grains stay inside the box: |dx| * w + the radius must not pass w + the pile's own half-width)
    for (dx, dr) in ((-1.10f0, 0.10f0), (1.06f0, 0.08f0), (-1.17f0, 0.055f0))
        draw!(list, Circle(cx + w * dx, cy - h * dr * 0.6f0, h * dr), Fill(col))
    end
    return nothing
end

"""
A hop pellet: a stubby cylinder seen from its side, the end cap a shade lighter, with the grain of the pressed
leaf along it.
"""
function hop_pellet!(list::DrawList, cx::Float32, cy::Float32, r::Float32, tilt::Float32, col::ColorRGBA,
                     edge::ColorRGBA)::Nothing
    h = r * 1.5f0; w = r * 0.72f0          # half the length, half the width
    c = cos(tilt); sn = sin(tilt)
    at(u, v) = Vec2(cx + u * c - v * sn, cy + u * sn + v * c)
    p = VectorPath(36)                     # 2 curves of 10 segments, and the sides
    move_to!(p, at(-h, -w))
    line_to!(p, at(h, -w))
    quadratic_to!(p, at(h + w * 0.55f0, 0.0f0), at(h, w), 10)
    line_to!(p, at(-h, w))
    quadratic_to!(p, at(-h - w * 0.55f0, 0.0f0), at(-h, -w), 10)
    close_path!(p)
    fill_shape!(list, p, col)
    # the cut end, and two lines of the grain
    q = VectorPath(26)                     # 2 curves of 10 segments
    move_to!(q, at(h, -w))
    quadratic_to!(q, at(h + w * 0.55f0, 0.0f0), at(h, w), 10)
    quadratic_to!(q, at(h - w * 0.45f0, 0.0f0), at(h, -w), 10)
    close_path!(q)
    fill_shape!(list, q, mix(col, rgba(255, 255, 255), 2))
    for v in (-w * 0.38f0, w * 0.38f0)
        a = at(-h * 0.72f0, v); b = at(h * 0.62f0, v)
        draw!(list, Line(a.x, a.y, b.x, b.y), Stroke(edge, max(1.0f0, r * 0.09f0)))
    end
    return nothing
end

"A berry: a round body with a highlight, on a short stalk."
function berry!(list::DrawList, cx::Float32, cy::Float32, r::Float32, col::ColorRGBA,
                stalk::ColorRGBA)::Nothing
    draw!(list, Line(cx, cy - r * 0.9f0, cx + r * 0.25f0, cy - r * 1.7f0), Stroke(stalk, max(1.0f0, r * 0.16f0)))
    draw!(list, Circle(cx, cy, r), Fill(col))
    draw!(list, Circle(cx - r * 0.32f0, cy - r * 0.34f0, r * 0.24f0),
          Fill(with_alpha(rgba(255, 255, 255), 0x59)))
    return nothing
end

# ---- the still lifes ----------------------------------------------------------------------------------

# where each piece sits in its box, as fractions of the box: x, y, size, tilt
const GRAIN_PLACES = ((0.30f0, 0.62f0, 1.00f0, -0.22f0), (0.62f0, 0.44f0, 0.92f0, 0.30f0),
                      (0.72f0, 0.74f0, 0.86f0, -0.08f0), (0.44f0, 0.28f0, 0.78f0, 0.52f0),
                      (0.18f0, 0.34f0, 0.72f0, 0.14f0))
const DROP_PLACES = ((0.32f0, 0.56f0, 1.00f0), (0.62f0, 0.40f0, 0.74f0), (0.74f0, 0.70f0, 0.60f0))
const HOP_PLACES = ((0.32f0, 0.60f0, 1.00f0), (0.68f0, 0.42f0, 0.80f0), (0.66f0, 0.78f0, 0.62f0))
const CELL_PLACES = ((0.32f0, 0.58f0, 1.00f0), (0.58f0, 0.40f0, 0.78f0), (0.66f0, 0.72f0, 0.66f0),
                     (0.44f0, 0.80f0, 0.50f0), (0.80f0, 0.54f0, 0.44f0))
const PELLET_PLACES = ((0.28f0, 0.66f0, 1.00f0, 0.26f0), (0.64f0, 0.42f0, 0.90f0, -0.50f0),
                       (0.70f0, 0.76f0, 0.80f0, 0.08f0), (0.40f0, 0.36f0, 0.66f0, 1.20f0))
const BERRY_PLACES = ((0.34f0, 0.62f0, 1.00f0), (0.62f0, 0.50f0, 0.84f0), (0.52f0, 0.80f0, 0.70f0))

"""
A still life of what a lot holds, in `r` and in the color `art_tint` gives its form: grains for a grain, a pile
for a sugar or a salt, cones or pellets for a hop, cells for a liquid culture, berries for a fruit, droplets
for a liquor, an acid or a syrup. `ART_NONE` draws nothing, so a stage, a product or a lot of several things
keeps the room for its text.
"""
function ingredient_art!(list::DrawList, kind::Int8, color::ColorRGBA, r::Rect)::Nothing
    (kind == ART_NONE || r.w <= 0.0f0 || r.h <= 0.0f0) && return nothing
    u = min(r.w, r.h)
    dark = mix(color, rgba(0, 0, 0), 2)
    at(fx, fy) = (r.x + r.w * fx, r.y + r.h * fy)
    if kind == ART_GRAIN
        for (fx, fy, k, tilt) in GRAIN_PLACES
            x, y = at(fx, fy)
            grain!(list, x, y, u * 0.21f0 * k, tilt, color, dark)
        end
    elseif kind == ART_HOP
        scales = mix(color, rgba(0, 0, 0), 3)
        for (fx, fy, k) in HOP_PLACES
            x, y = at(fx, fy)
            hop_cone!(list, x, y, u * 0.21f0 * k, color, scales)
        end
    elseif kind == ART_PELLET
        for (fx, fy, k, tilt) in PELLET_PLACES
            x, y = at(fx, fy)
            hop_pellet!(list, x, y, u * 0.135f0 * k, tilt, color, dark)
        end
    elseif kind == ART_CULTURE
        for (fx, fy, k) in CELL_PLACES
            x, y = at(fx, fy)
            yeast_cell!(list, x, y, u * 0.15f0 * k, color, dark)
        end
    elseif kind == ART_FRUIT
        for (fx, fy, k) in BERRY_PLACES
            x, y = at(fx, fy)
            berry!(list, x, y, u * 0.19f0 * k, color, rgba(0x6d, 0x8c, 0x3f))
        end
    elseif kind == ART_POWDER
        x, y = at(0.50f0, 0.82f0)
        powder_pile!(list, x, y, u * 0.40f0, u * 0.40f0, color, mix(color, rgba(0, 0, 0), 4))
    elseif kind == ART_WATER
        for (fx, fy, k) in DROP_PLACES
            x, y = at(fx, fy)
            droplet!(list, x, y, u * 0.17f0 * k, color)
        end
    end
    return nothing
end
