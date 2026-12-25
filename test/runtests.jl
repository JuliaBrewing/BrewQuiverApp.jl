using Test
using Strata
using BrewQuiverApp
using BrewQuiverUICore

const A = BrewQuiverApp
const DATA = joinpath(@__DIR__, "data")
const SINGLE = joinpath(DATA, "single_batch.quiver.json")
const PARTI = joinpath(DATA, "fullers_partigyle.quiver.json")

"A headless window: the context, the input, a draw list, and a way to run frames and click."
mutable struct Window
    st::A.AppState
    ui::UIContext
    list::DrawList
    atlas::Any
    w::Float32
    h::Float32
end

function Window(st::A.AppState; w = 1440, h = 900)
    font = default_system_font_path()
    atlas = isempty(font) ? empty_sdf_atlas() : load_sdf_font(font; base_px = 40, atlas_size = 1536)
    win = Window(st, UIContext(atlas, InputState()), DrawList(65536), atlas, Float32(w), Float32(h))
    frames!(win, 3)
    return win
end

function frames!(win::Window, n::Integer = 1)
    for _ in 1:n
        A.render!(win.list, win.st, win.ui, win.w, win.h, AppMetrics())
        Strata.reset_frame_input!(win.ui.input)
    end
end

function press!(win::Window, x, y)
    inp = win.ui.input
    inp.mouse_x = Float32(x); inp.mouse_y = Float32(y)
    inp.mouse_down = true; inp.mouse_clicked = true
    frames!(win)
end
function move!(win::Window, x, y)
    win.ui.input.mouse_x = Float32(x); win.ui.input.mouse_y = Float32(y)
    frames!(win)
end
function release!(win::Window)
    win.ui.input.mouse_down = false
    frames!(win)
end
function click!(win::Window, x, y)
    press!(win, x, y); release!(win)
end

"The center of the card of `label` on the screen."
function card_center(win::Window, label::Symbol)
    st = win.st
    n = st.model.nodes[findfirst(n -> n.label === label, st.model.nodes)]
    c = A.card_rect(st, A.graph_rect(win.ui), n)
    return (c.x + c.w / 2, c.y + c.h / 2)
end

selected_labels(st) = [n.label for n in st.model.nodes if n.selected]

@testset "BrewQuiverApp" begin
    @testset "the view model of the single batch" begin
        st = A.AppState(SINGLE)
        m = st.model
        @test length(m.nodes) == 17
        @test length(m.arrows) == 18
        kettle = m.nodes[findfirst(n -> n.label === :kettle, m.nodes)]
        @test kettle.kind == A.KIND_STAGE
        @test kettle.vessel == "kettle"
        @test kettle.volume == "27.0 L"            # formatted by UICore
        @test kettle.has_color && kettle.color == A.hex_color("#f49f00")
        @test all(n -> n.kind == A.KIND_LOT, m.nodes[[n.vessel == "" for n in m.nodes]])
        # the vessels in order, the lots last and nameless
        @test [v.name for v in m.vessels] == ["mashtun", "kettle", "fermentor", "bottles", ""]
        @test sum(length(v.nodes) for v in m.vessels) == 17
        @test m.status.brewed && m.status.node_count == 17 && m.status.file == "single_batch.quiver.json"
        @test m.status.warning_count == 1                 # the pH warning of the mash
        @test m.detail.kind == A.DETAIL_NONE
    end

    @testset "text helpers" begin
        @test A.two_decimals(5.7) == "5.70"
        @test A.two_decimals(5.075) in ("5.07", "5.08")
        @test A.two_decimals(-0.5) == "-0.50"
        @test A.hex_color("#ff8000") == rgba(255, 128, 0)
    end

    @testset "every node and every arrow can be selected and detailed" begin
        for path in (SINGLE, PARTI)
            st = A.AppState(path)
            for i in eachindex(st.model.nodes)
                A.select_node!(st, i)
                @test st.model.detail.kind == A.DETAIL_NODE && st.model.detail.title == st.model.nodes[i].name
                @test !isempty(st.model.detail.results)
            end
            for i in eachindex(st.model.arrows)
                A.select_arrow!(st, i)
                @test st.model.detail.kind == A.DETAIL_ARROW && st.model.detail.title == st.model.arrows[i].kind
                @test !isempty(st.model.detail.results)
            end
        end
        @test A.field_text(:x) == ":x" && A.field_text(nothing) == "–" && A.field_text(2.5) == format(2.5)
    end

    @testset "the parti-gyle quiver" begin
        st = A.AppState(PARTI)
        @test length(st.model.nodes) == 45
        win = Window(st)
        @test length(win.list.commands) >= win.list.count > 100
    end

    @testset "a frame renders headless on the CPU" begin
        st = A.AppState(SINGLE)
        a = A.snapshot(st; width = 960, height = 600)
        b = A.snapshot(st; width = 960, height = 600)
        @test a.pixels == b.pixels                        # deterministic
        blank = Framebuffer(960, 600)
        clear!(blank, dark_theme().bg)
        @test a.pixels != blank.pixels
        # no quiver open: still a frame
        empty_blank = Framebuffer(640, 360)
        clear!(empty_blank, dark_theme().bg)
        @test A.snapshot(A.AppState(); width = 640, height = 360).pixels != empty_blank.pixels
    end

    @testset "clicking a card selects the node, in the graph and in the table" begin
        win = Window(A.AppState(SINGLE))
        st = win.st
        x, y = card_center(win, :kettle)
        click!(win, x, y)
        @test selected_labels(st) == [:kettle]
        @test selection(st.session) == ItemRef[NodeRef(:kettle)]
        @test st.model.detail.kind == A.DETAIL_NODE && st.model.detail.title == "kettle"
        row = Int(st.table.state.selected_row)
        @test row > 0 && st.table_nodes[row] == findfirst(n -> n.label === :kettle, st.model.nodes)
        # a click on empty space clears it
        r = A.graph_rect(win.ui)
        click!(win, r.x + 12, r.y + 12)
        @test isempty(selected_labels(st))
        @test st.model.detail.kind == A.DETAIL_NONE
    end

    @testset "selecting a row of the table selects the node" begin
        win = Window(A.AppState(SINGLE))
        st = win.st
        row = findfirst(i -> i != 0 && st.model.nodes[i].label === :rested, st.table_nodes)
        Strata.table_select_row!(st.table.state, row)
        frames!(win)
        @test selected_labels(st) == [:rested]
    end

    @testset "dragging pans without selecting; the wheel zooms" begin
        win = Window(A.AppState(SINGLE))
        st = win.st
        x, y = card_center(win, :kettle)
        cx0, cy0 = st.cx, st.cy
        press!(win, x, y)
        move!(win, x + 60, y + 30)
        move!(win, x + 120, y + 40)
        release!(win)
        @test isempty(selected_labels(st))
        @test st.cx < cx0 && st.cy < cy0                  # the graph followed the pointer
        z0 = st.zoom
        win.ui.input.mouse_x = Float32(x); win.ui.input.mouse_y = Float32(y)
        win.ui.input.wheel_y = 2.0f0
        frames!(win)
        @test st.zoom > z0
        win.ui.input.wheel_y = -2.0f0
        frames!(win)
        @test st.zoom ≈ z0
    end

    @testset "clicking an arrow selects it and the inspector shows it" begin
        win = Window(A.AppState(SINGLE))
        st = win.st
        r = A.graph_rect(win.ui)
        ranks = A.arrow_ranks(st.model.arrows)
        i = findfirst(a -> a.kind == "MashRest", st.model.arrows)
        p = A.bezier(A.arrow_curve(st, r, st.model.arrows[i], ranks[i]), 0.5f0)
        click!(win, p.x, p.y)
        @test st.model.arrows[i].selected
        @test st.model.detail.kind == A.DETAIL_ARROW && st.model.detail.title == "MashRest"
        @test any(kv -> kv.key == "time" && kv.value == "60 min", st.model.detail.results)
    end

    @testset "zoom, fit and keys" begin
        win = Window(A.AppState(PARTI))
        st = win.st
        r = A.graph_rect(win.ui)
        A.fit!(st, r)
        @test A.ZOOM_MIN <= st.zoom < 1.0f0
        frames!(win)
        @test all(n -> (c = A.card_rect(st, r, n); c.x >= r.x - 1 && c.x + c.w <= r.x + r.w + 1), st.model.nodes)
        z = st.zoom
        win.ui.input.last_key = Int32('+'); frames!(win)
        @test st.zoom > z
        win.ui.input.last_key = Int32('0'); frames!(win)
        @test st.zoom ≈ z
    end

    @testset "the desktop entry runs headless with the CPU backend" begin
        rc = BrewQuiverApp.run(SINGLE; backend = Strata.BACKEND_CPU,
                               args = ["--headless", "--backend=cpu", "--frames=3"])
        @test rc == 0
    end
end
