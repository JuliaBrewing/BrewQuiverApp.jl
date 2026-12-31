# What a lot holds, drawn: the inspector at the foot puts a small still life of the ingredient beside its
# text, so that a glance at the window says malt, hop, water or salt without reading a word.
#
# The kind comes from UICore's `amount_role` of the lot's contents, the only description of an ingredient that
# the views have; the color of a malt is the one UICore gives the lot. What the role does not say — a grain
# from a sugar, a hop cone from a pellet, a salt from an acid, dry yeast from a slurry — is asked for in
# BrewQuiverUICore.jl#51; until it answers, each role has one drawing.
#
# Everything here is drawn with Strata's paths and circles, at any size, so there is nothing to flatten and
# nothing to load. The shapes are placed from a fixed table of offsets rather than at random: the same lot is
# drawn the same way at every frame.
#
# Every curve is given its number of segments, and every path a capacity for all of them: a path that runs out
# of room drops the curve and says nothing, which leaves the shape a sliver of what it should be.

const ART_NONE = Int8(0)
const ART_GRAIN = Int8(1)        # a malt or any other fermentable: a handful of grains
const ART_HOP = Int8(2)          # a hop: cones
const ART_CULTURE = Int8(3)      # a yeast or a bacterium: cells, budding
const ART_POWDER = Int8(4)       # a salt or an acid: a pile of powder
const ART_WATER = Int8(5)        # a liquor: droplets

"The drawing for the role UICore gives a lot's amount, and `ART_WATER` for a lot that is only liquid."
function art_kind(role::Union{Nothing, Symbol}, liquid::Bool, solids::Bool)::Int8
    role === :fermentable && return ART_GRAIN
    role === :hop && return ART_HOP
    role === :culture && return ART_CULTURE
    role === :agent && return ART_POWDER
    (liquid && !solids) && return ART_WATER
    return ART_NONE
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
    for (dx, dr) in ((-1.14f0, 0.10f0), (1.10f0, 0.08f0), (-1.30f0, 0.055f0))
        draw!(list, Circle(cx + w * dx, cy - h * dr * 0.6f0, h * dr), Fill(col))
    end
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

"""
A still life of what a lot holds, in `r`: grains for a fermentable in the color UICore gives the lot, cones for
a hop, cells for a yeast, a pile for a salt or an acid, droplets for a liquor. `ART_NONE` draws nothing, so a
stage, a product or a lot of several things keeps the room for its text.
"""
function ingredient_art!(list::DrawList, kind::Int8, color::ColorRGBA, r::Rect)::Nothing
    (kind == ART_NONE || r.w <= 0.0f0 || r.h <= 0.0f0) && return nothing
    u = min(r.w, r.h)
    at(fx, fy) = (r.x + r.w * fx, r.y + r.h * fy)
    if kind == ART_GRAIN
        dark = mix(color, rgba(0, 0, 0), 2)
        for (fx, fy, k, tilt) in GRAIN_PLACES
            x, y = at(fx, fy)
            grain!(list, x, y, u * 0.21f0 * k, tilt, color, dark)
        end
    elseif kind == ART_HOP
        col = rgba(0x7b, 0xa7, 0x4e); edge = rgba(0x4c, 0x6e, 0x2c)
        for (fx, fy, k) in HOP_PLACES
            x, y = at(fx, fy)
            hop_cone!(list, x, y, u * 0.21f0 * k, col, edge)
        end
    elseif kind == ART_CULTURE
        col = rgba(0xe8, 0xdc, 0xb4); edge = rgba(0xa8, 0x97, 0x62)
        for (fx, fy, k) in CELL_PLACES
            x, y = at(fx, fy)
            yeast_cell!(list, x, y, u * 0.15f0 * k, col, edge)
        end
    elseif kind == ART_POWDER
        x, y = at(0.50f0, 0.82f0)
        powder_pile!(list, x, y, u * 0.40f0, u * 0.40f0, rgba(0xe3, 0xe6, 0xec), rgba(0xbc, 0xc3, 0xd0))
    elseif kind == ART_WATER
        col = rgba(0x5c, 0xa8, 0xe0)
        for (fx, fy, k) in DROP_PLACES
            x, y = at(fx, fy)
            droplet!(list, x, y, u * 0.17f0 * k, col)
        end
    end
    return nothing
end
