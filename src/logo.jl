# The logo of BrewQuiver, drawn from the polygons of logo_data.jl: its scanlines at one height, kept so that
# five thousand vertices are not scanned on every frame. The panel that shows it is in brand.jl.

"""
The logo at one height, as the spans of its scanlines: `x`, `y` and `w` from its top left corner, and the path
each belongs to (its colour). Five thousand vertices are too many to scan on every frame, so they are worked out
once and kept until the height changes.
"""
mutable struct LogoSpans
    height::Float32
    x::Vector{Float32}
    y::Vector{Float32}
    w::Vector{Float32}
    path::Vector{Int32}
end
LogoSpans() = LogoSpans(0.0f0, Float32[], Float32[], Float32[], Int32[])

"Fills the spans of the logo at `height` pixels, unless they are the ones already there."
function logo_spans!(c::LogoSpans, height::Float32)::Nothing
    (c.height == height || height <= 0.0f0) && return nothing
    empty!(c.x); empty!(c.y); empty!(c.w); empty!(c.path)
    scale = height / LOGO_HEIGHT
    xs = Float32[]
    for p in 1:LOGO_PATHS
        pts = LOGO_POINTS[p]
        starts = LOGO_STARTS[p]
        n = length(pts) ÷ 2
        ymin = Inf32; ymax = -Inf32
        for i in 1:n
            v = pts[2i]
            ymin = min(ymin, v); ymax = max(ymax, v)
        end
        nsub = length(starts) - 1
        for row in floor(Int, ymin * scale):ceil(Int, ymax * scale)
            yy = (Float32(row) + 0.5f0) / scale
            empty!(xs)
            for s in 1:nsub
                a = Int(starts[s]); b = Int(starts[s + 1]) - 1
                for i in a:b
                    j = i == b ? a : i + 1
                    x0 = pts[2i - 1]; y0 = pts[2i]; x1 = pts[2j - 1]; y1 = pts[2j]
                    ((y0 <= yy < y1) || (y1 <= yy < y0)) && push!(xs, x0 + (yy - y0) / (y1 - y0) * (x1 - x0))
                end
            end
            sort!(xs)
            for k in 1:2:length(xs) - 1
                push!(c.x, xs[k] * scale)
                push!(c.y, Float32(row))
                push!(c.w, (xs[k + 1] - xs[k]) * scale)
                push!(c.path, Int32(p))
            end
        end
    end
    c.height = height
    return nothing
end

"Draws the logo `height` pixels tall at (x, y), and returns its width."
function logo!(list::DrawList, c::LogoSpans, x::Float32, y::Float32, height::Float32)::Float32
    logo_spans!(c, height)
    for i in eachindex(c.x)
        draw!(list, Rect(x + c.x[i], y + c.y[i], c.w[i], 1.5f0), Fill(LOGO_COLORS[c.path[i]]))
    end
    return LOGO_WIDTH * (height / LOGO_HEIGHT)
end

