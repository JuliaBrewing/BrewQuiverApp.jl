# The logo panel in the corner of the window: the drawing of docs/images/logo.svg, flattened to coloured
# polygons (logo_data.jl), the version of the package under it, and the GitHub mark on the menu bar.

include_dependency(joinpath(@__DIR__, "..", "Project.toml"))

"The version of the application: the one in Project.toml, read when the package is compiled."
const APP_VERSION = String(Base.parsed_toml(joinpath(@__DIR__, "..", "Project.toml"))["version"])

const REPO_URL = "https://github.com/JuliaBrewing/BrewQuiverApp.jl"
const GITHUB_ID = widget_id("github_mark")
const GITHUB_SIZE = 22.0f0
const LOGO_ID = widget_id("logo_panel")

"""
The logo panel (the canvas `id`): the drawing, as large as the panel takes. The version is not written here
but at the right of the menu bar, beside the name. A click opens the repository.
"""
function logo_view!(list::DrawList, ui::UIContext, st::AppState, id::WidgetID)::Nothing
    r, can_interact = begin_canvas!(ui, list, id)
    if r.w > 0.0f0 && r.h > 0.0f0
        gh = min(r.h - 6.0f0, (r.w - 8.0f0) / LOGO_WIDTH * LOGO_HEIGHT)
        if gh > 8.0f0
            gw = LOGO_WIDTH / LOGO_HEIGHT * gh
            x = r.x + (r.w - gw) / 2.0f0
            y = r.y + (r.h - gh) / 2.0f0
            logo!(list, st.logo, x, y, gh)
            inp = ui.input
            inside = can_interact && inp.mouse_x >= r.x && inp.mouse_x <= r.x + r.w &&
                     inp.mouse_y >= r.y && inp.mouse_y <= r.y + r.h
            inside && inp.mouse_clicked && open_url!(st, REPO_URL)
        end
    end
    end_canvas!(ui, list)
    return nothing
end

"Draws the GitHub mark in the square of side `size` at (x, y)."
function github_mark!(list::DrawList, x::Float32, y::Float32, size::Float32, col::ColorRGBA)::Nothing
    fill_polygon!(list, GITHUB_MARK, x, y, size / 16.0f0, col)
    return nothing
end

"""
The GitHub mark in its place in the menu bar (the canvas `id`), drawn after the widgets, on the bar: dim, bright
under the pointer; a click opens the repository.
"""
function github_view!(list::DrawList, ui::UIContext, st::AppState, id::WidgetID)::Nothing
    r, can_interact = begin_canvas!(ui, list, id)
    if r.w > 0.0f0
        inp = ui.input
        inside = can_interact && inp.mouse_x >= r.x && inp.mouse_x <= r.x + r.w &&
                 inp.mouse_y >= r.y && inp.mouse_y <= r.y + r.h
        size = min(r.w, r.h, GITHUB_SIZE)
        github_mark!(list, r.x + (r.w - size) / 2.0f0, r.y + (r.h - size) / 2.0f0, size,
                     inside ? ui.theme.text : with_alpha(ui.theme.text, 0xb0))
        inside && inp.mouse_clicked && open_url!(st, REPO_URL)
    end
    end_canvas!(ui, list)
    return nothing
end
