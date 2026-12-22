# Rendering without a window, on the CPU: for the tests, the screenshots of the reports and
# the golden images.

"""
    snapshot(state; width = 1280, height = 800, input = InputState()) -> Framebuffer

Renders one frame of the application on the CPU, and returns its pixels. `export_png(path, fb)`
of Strata writes them to a file.
"""
function snapshot(st::AppState; width::Integer = 1280, height::Integer = 800)
    input = InputState()
    font = default_system_font_path()
    atlas = isempty(font) ? empty_sdf_atlas() : load_sdf_font(font; base_px = 40, atlas_size = 1536)
    ui = UIContext(atlas, input)
    list = DrawList(65536)
    fb = Framebuffer(Int(width), Int(height))
    # two frames: the first lays out, the second draws what depends on the layout
    for _ in 1:2
        render!(list, st, ui, Float32(width), Float32(height), AppMetrics())
    end
    clear!(fb, ui.theme.bg)
    execute!(fb, list, atlas)
    return fb
end
