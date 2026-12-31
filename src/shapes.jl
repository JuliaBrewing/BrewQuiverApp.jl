# Flat shapes, shared by the glass (style_view.jl) and the still lifes of the ingredients
# (ingredient_art.jl).
#
# Strata fills a path as a fan of triangles from its first point, which refuses a shape that is not strictly
# convex and leaves a seam along every triangle's edge where a shape is. These fill by scanlines instead: any
# simple outline, in one flat color.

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

"Fills the closed path `p` in one flat color, by scanlines."
function fill_shape!(list::DrawList, p::VectorPath, col::ColorRGBA)::Nothing
    n = p.count
    n < 3 && return nothing
    pts = Vector{Float32}(undef, 2 * n)
    for i in 1:n
        pts[2i - 1] = p.points[i].x
        pts[2i] = p.points[i].y
    end
    fill_polygon!(list, pts, 0.0f0, 0.0f0, 1.0f0, col)
    return nothing
end
