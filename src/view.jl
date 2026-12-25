# The views: pure functions of the state, drawing with Strata into a `DrawList`.

"""
    render!(list, state, ui, width, height, metrics)

Draws one frame of the application. Placeholder until the design of the main window is
approved.
"""
function render!(list::DrawList, st::AppState, ui::UIContext, w::Float32, h::Float32,
                 metrics::AppMetrics)
    reset!(list)
    begin_frame!(ui, Rect(0.0f0, 0.0f0, w, h), 0.016f0)
    begin_vstack!(ui; gap = 8.0f0, padding = Edges(16.0f0), weight = 1.0f0)
    ui_label!(ui, "BrewQuiverApp"; bold = true)
    ui_label!(ui, st.session === nothing ? "No quiver open." : "A quiver is open.")
    end_container!(ui)
    end_frame!(ui, list)
    return nothing
end
