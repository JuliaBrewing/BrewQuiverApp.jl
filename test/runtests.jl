using Test
using Strata
using BrewQuiverApp
using BrewQuiverUICore

const A = BrewQuiverApp
const ustrip = BrewQuiverUICore.Unitful.ustrip
const unit = BrewQuiverUICore.Unitful.unit
const dimension = BrewQuiverUICore.Unitful.dimension
using BrewQuiver, UnitfulBrewing
const UNITFUL_VOLS = UnitfulBrewing.vols        # dissolved gas of any kind; carbonation is volsCO2
const DATA = joinpath(@__DIR__, "data")
const SINGLE = joinpath(DATA, "single_batch.quiver.json")
const PARTI = joinpath(DATA, "fullers_partigyle.quiver.json")
const BLANK = Strata.rgba(0, 0, 0)              # "the lot has no color of its own", for art_tint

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
        # the vessels in order; the lots are no longer a group of the table, they have a tab of their own
        @test [v.name for v in m.vessels] == ["mashtun", "kettle", "fermentor", "bottles"]
        @test sum(length(v.nodes) for v in m.vessels) + length(m.lots) == 17
        @test all(i -> m.nodes[i.node].kind == A.KIND_LOT, m.lots)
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
                n = st.model.nodes[i]
                @test !isempty(n.kind == A.KIND_LOT ? st.model.detail.contents : st.model.detail.results)
            end
            for i in eachindex(st.model.arrows)
                A.select_arrow!(st, i)
                @test st.model.detail.kind == A.DETAIL_ARROW && st.model.detail.title == st.model.arrows[i].kind
                @test !isempty(st.model.detail.results)
            end
        end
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
        clear!(blank, A.APP_DARK.bg)
        @test a.pixels != blank.pixels
        # no quiver open: still a frame
        empty_blank = Framebuffer(640, 360)
        clear!(empty_blank, A.APP_DARK.bg)
        @test A.snapshot(A.AppState(); width = 640, height = 360).pixels != empty_blank.pixels
    end

    @testset "the dark and the light themes" begin
        for th in (A.APP_DARK, A.APP_LIGHT)
            for back in (th.bg, th.surface, th.surface_alt)
                for ink in (th.text, th.text_muted, th.success, th.danger)
                    @test wcag_contrast_ratio(ink, back) >= 4.5
                end
                for mark in (th.warning, th.border_focus)
                    @test wcag_contrast_ratio(mark, back) >= 3
                end
            end
            # the accent fills the buttons and the tabs, which are not on the surface of the cards
            @test wcag_contrast_ratio(th.accent, th.bg) >= 3 && wcag_contrast_ratio(th.accent, th.surface_alt) >= 3
            tk = theme_tokens(th)
            @test wcag_contrast_ratio(tk.on_accent, th.accent) >= 4.5
            # the colors of the beers as text, from a pale lager to a stout
            for c in (rgba(255, 230, 153), rgba(244, 159, 0), rgba(120, 30, 5), rgba(10, 2, 2))
                @test wcag_contrast_ratio(A.readable(c, th), th.surface) >= 4.5
            end
        end
        @test A.readable(rgba(244, 159, 0), A.APP_DARK) == rgba(244, 159, 0)      # readable as it is
        st = A.AppState(SINGLE); win = Window(st)
        @test win.ui.theme == A.APP_DARK
        dark = A.snapshot(st; width = 960, height = 600)
        A.set_light!(st, true); frames!(win)
        @test win.ui.theme == A.APP_LIGHT
        @test A.snapshot(st; width = 960, height = 600).pixels != dark.pixels
        A.set_light!(st, false)
        @test A.snapshot(st; width = 960, height = 600).pixels == dark.pixels
        # the button of the menu bar, in a window and on a phone, there and back
        for (w, h) in ((1440, 900), (412, 915))
            win = Window(A.AppState(SINGLE); w, h)
            r = widget_rect(win.ui, A.THEME_ID); g = widget_rect(win.ui, A.GITHUB_ID)
            @test r.w > 0 && r.x + r.w <= g.x && g.x + g.w <= w
            n = something(findfirst(n -> n.label === :kettle, win.st.model.nodes))
            A.select_node!(win.st, n); frames!(win)
            click!(win, r.x + r.w / 2, r.y + r.h / 2); frames!(win)
            @test win.st.light && win.ui.theme == A.APP_LIGHT
            @test selected_labels(win.st) == [:kettle] && isempty(win.st.link)     # and nothing else happened
            click!(win, r.x + r.w / 2, r.y + r.h / 2); frames!(win)
            @test !win.st.light && win.ui.theme == A.APP_DARK
        end
        win = Window(st)
        # the zoom of the window (Ctrl+plus) stays
        win.ui.ui_scale = 1.2f0; frames!(win)
        @test win.ui.theme == scale_theme(A.APP_DARK, 1.2f0)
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
        st.tab = Int32(2); frames!(win)                    # the Vessels tab: the Lots tab is the first
        row = findfirst(i -> i != 0 && st.model.nodes[i].label === :rested, st.table_nodes)
        Strata.table_select_row!(st.table.state, row)
        frames!(win)
        @test selected_labels(st) == [:rested]
    end

    @testset "dragging empty space pans without selecting; the wheel zooms" begin
        win = Window(A.AppState(SINGLE))
        st = win.st
        r = A.graph_rect(win.ui)
        x, y = r.x + 12, r.y + 12                          # empty space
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
        @test any(e -> e.name === :time && e.text == "60 min", st.model.detail.edits)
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

    @testset "dragging a card moves it, as one step of the history; Escape drops the move" begin
        win = Window(A.AppState(SINGLE))
        st = win.st; s = st.session
        before = positions(s)[:kettle]
        steps0 = length(history(s))
        x, y = card_center(win, :kettle)
        press!(win, x, y)
        for k in 1:6
            move!(win, x + 15k, y + 8k)
        end
        release!(win)
        after = positions(s)[:kettle]
        @test after != before && after[1] > before[1]
        @test length(history(s)) == steps0 + 1            # six frames of drag, one step
        @test undo_description(s) == "Move :kettle"
        @test selected_labels(st) == [:kettle]
        undo_edit = A.undo_edit!(st)
        @test undo_edit && positions(s)[:kettle] == before
        A.redo_edit!(st)
        @test positions(s)[:kettle] == after
        # Escape in the middle of a drag
        pale = positions(s)[:pale]
        x, y = card_center(win, :pale)
        press!(win, x, y); move!(win, x + 40, y + 40); move!(win, x + 80, y + 60)
        @test st.dragging && positions(s)[:pale] != pale
        win.ui.input.last_key = KEY_ESCAPE; frames!(win)
        release!(win)
        @test !st.dragging
        @test positions(s)[:pale] == pale
        @test length(history(s)) == steps0 + 1
    end

    @testset "editing the amount of a lot, in the inspector's field" begin
        win = Window(A.AppState(SINGLE))
        st = win.st; s = st.session
        A.select_node!(st, findfirst(n -> n.label === :pale, st.model.nodes))
        frames!(win)
        d = st.model.detail
        @test [e.name for e in d.edits] == [:amount] && d.ingredient == "Pale ale malt"
        @test d.edits[1].text == "4.50 kg"
        # typed in the field and applied with Enter
        st.edit_bufs[1] = TextBuffer("4.8 kg")
        win.ui.focus.focused_id = A.edit_id(1)
        win.ui.input.last_key = KEY_RETURN
        frames!(win)
        @test undo_description(s) == "Set :pale to 4.8 kg"
        @test st.model.detail.edits[1].text == "4.80 kg"
        @test st.model.status.changed_count > 0 && any(n -> n.changed, st.model.nodes)
        @test st.model.status.dirty && st.message == ""
        # a bare number is in the unit shown
        @test A.commit_field!(st, :amount, "5")
        @test st.model.detail.edits[1].text == "5.00 kg"
        # refusals are answers: a message, and nothing in the history
        n = length(history(s))
        @test !A.commit_field!(st, :amount, "abc") && !isempty(st.message)
        @test !A.commit_field!(st, :amount, "-1 kg") && occursin("negative", st.message)
        @test length(history(s)) == n
        # undo and redo, by keys
        win.ui.focus.focused_id = WIDGET_ID_NONE
        win.ui.input.key_mod = MOD_CTRL; win.ui.input.last_key = KEY_Z; frames!(win)
        # (consecutive edits of the same field are one step, UICore merges them)
        @test st.model.detail.edits[1].text == "4.50 kg"
        win.ui.input.key_mod = MOD_CTRL | MOD_SHIFT; win.ui.input.last_key = KEY_Z; frames!(win)
        @test st.model.detail.edits[1].text == "5.00 kg"
        win.ui.input.key_mod = MOD_CTRL; win.ui.input.last_key = KEY_Z; frames!(win)
        win.ui.input.key_mod = MOD_CTRL; win.ui.input.last_key = KEY_Y; frames!(win)
        @test st.model.detail.edits[1].text == "5.00 kg"
        win.ui.input.key_mod = UInt16(0)
        # the History tab lists the steps
        @test last(st.model.history).description == "Set :pale to 5 kg" && last(st.model.history).done
        st.tab = Int32(2); frames!(win)
    end

    @testset "editing the field of an arrow" begin
        win = Window(A.AppState(SINGLE))
        st = win.st; s = st.session
        A.select_arrow!(st, findfirst(a -> a.kind == "MashRest", st.model.arrows))
        @test A.commit_field!(st, :time, "70")
        @test any(e -> e.name === :time && e.text == "70 min", st.model.detail.edits)
        @test occursin("time", undo_description(s))
        @test !A.commit_field!(st, :conversion, "2")      # a fraction above 1
        @test !isempty(st.message)
        A.undo_edit!(st)
        @test any(e -> e.name === :time && e.text == "60 min", st.model.detail.edits)
    end

    @testset "adding, connecting and deleting" begin
        win = Window(A.AppState(SINGLE))
        st = win.st; s = st.session
        n0 = length(st.model.nodes); a0 = length(st.model.arrows)
        @test A.add_lot!(st, "Cascade")
        @test length(st.model.nodes) == n0 + 1
        new = st.model.nodes[end]
        @test new.selected && new.kind == A.KIND_LOT && new.name == "cascade" && new.contents == "25 g Cascade"
        frames!(win)
        # drag from the port of the new card to the kettle: a connection
        r = A.graph_rect(win.ui)
        c = A.card_rect(st, r, new)
        k = card_center(win, :kettle)
        press!(win, c.x + c.w, c.y + c.h / 2)
        move!(win, (c.x + k[1]) / 2, (c.y + k[2]) / 2); move!(win, k[1], k[2])
        release!(win)
        @test length(st.model.arrows) == a0 + 1
        @test st.model.detail.kind == A.DETAIL_ARROW
        @test occursin("cascade", undo_description(s)) && occursin("kettle", undo_description(s))
        # delete the arrow, then the node
        @test A.delete_selection!(st)
        @test length(st.model.arrows) == a0
        A.select_node!(st, length(st.model.nodes))
        @test A.delete_selection!(st)
        @test length(st.model.nodes) == n0
        # the kettle cannot go: the quiver would not brew
        A.select_node!(st, findfirst(n -> n.label === :kettle, st.model.nodes))
        @test !A.delete_selection!(st) && occursin("brew", st.message)
        @test length(st.model.nodes) == n0
        # a stage, and water
        @test A.add_stage!(st) && A.add_water!(st)
        @test length(st.model.nodes) == n0 + 2
    end

    @testset "changing the ingredient; the picker" begin
        win = Window(A.AppState(SINGLE))
        st = win.st; s = st.session
        A.select_node!(st, findfirst(n -> n.label === :pale, st.model.nodes))
        @test A.change_ingredient!(st, "Maris Otter")
        @test st.model.detail.ingredient == "Maris Otter"
        # the picker: open, type, take the first hit with Enter
        A.open_picker!(st, false)
        frames!(win)
        @test st.picker_open && !isempty(st.picker_hits)
        st.picker_buf = TextBuffer("goldings")
        frames!(win)
        @test st.picker_query == "goldings" && any(h -> occursin("Goldings", h), st.picker_hits)
        n0 = length(st.model.nodes)
        win.ui.input.last_key = KEY_RETURN
        frames!(win)
        @test !st.picker_open && length(st.model.nodes) == n0 + 1
        # and one frame of it open renders
        A.open_picker!(st, true); frames!(win)
        @test win.list.count > 100
    end

    @testset "arrange is one undoable step" begin
        win = Window(A.AppState(SINGLE))
        st = win.st; s = st.session
        apply!(s, MoveNode(:kettle, [9.0, 5.0])); A.refresh!(st)
        steps = length(history(s))
        A.arrange!(st)
        @test length(history(s)) == steps + 1 && positions(s)[:kettle] != [9.0, 5.0]
        A.undo_edit!(st)
        @test positions(s)[:kettle] == [9.0, 5.0]
    end

    @testset "files: new from a template, save, save as, open" begin
        mktempdir() do dir
            st = A.AppState(; prefs_path = joinpath(dir, "units.toml"))
            win = Window(st)
            @test st.session === nothing && !A.unsaved(st)
            for (name, _) in TEMPLATES
                @test A.new_from_template!(st, name) && !isempty(st.model.nodes) && st.model.status.brewed
            end
            @test !A.new_from_template!(st, "no such template") && !isempty(st.message)
            A.new_from_template!(st, "single batch")
            @test st.message == "" && !A.unsaved(st)         # nothing edited yet
            frames!(win)
            # Save with no file asks for one: the dialog opens, then a path saves
            A.add_water!(st)
            @test A.unsaved(st)
            @test A.save_file!(st) == false && st.dialog.is_open && st.dialog_action === :save
            frames!(win, 2)
            @test win.list.count > 100
            path = joinpath(dir, "mine")
            st.dialog.result_path = path; st.dialog.is_open = false
            A.finish_dialog!(st)
            @test isfile(path * ".quiver.json") && !A.unsaved(st)
            @test endswith(st.model.status.file, "mine.quiver.json") && !st.model.status.dirty
            n = length(st.model.nodes)
            # edit, save in place, reopen
            A.add_stage!(st)
            @test A.unsaved(st) && st.model.status.dirty
            @test A.save_file!(st) && !A.unsaved(st)
            st2 = A.AppState(; prefs_path = st.prefs_path)
            @test A.open_path!(st2, path * ".quiver.json") && length(st2.model.nodes) == n + 1
            # a file that is not there, or not a quiver: a message, and the quiver stays
            @test !A.open_path!(st2, joinpath(dir, "nothing.quiver.json")) && !isempty(st2.message)
            write(joinpath(dir, "bad.quiver.json"), "this is not json")
            st2.message = ""
            @test !A.open_path!(st2, joinpath(dir, "bad.quiver.json")) && !isempty(st2.message)
            @test length(st2.model.nodes) == n + 1
            # saving where it cannot
            @test !A.save_to!(st2, joinpath(dir, "no", "such", "dir", "x"))
            # the dialog scans the directory it opens in
            A.open_dialog!(st2); frames!(Window(st2))
            @test st2.dialog.is_open && st2.dialog.entry_count > 0
            @test st2.dialog.filtered_count > 0                 # (the filter shows the .json files)
        end
    end

    @testset "unsaved changes: ask before leaving" begin
        mktempdir() do dir
            st = A.AppState(SINGLE); win = Window(st)
            @test !A.unsaved(st)
            A.request!(st, :new, "parti-gyle")                # nothing to lose: it just happens
            @test st.confirm_action === :none && st.model.status.file == ""
            st = A.AppState(SINGLE); win = Window(st)
            A.commit_field!(st, :amount, "1")                 # (nothing selected: refused) ...
            A.select_node!(st, findfirst(n -> n.label === :pale, st.model.nodes))
            @test A.commit_field!(st, :amount, "5 kg") && A.unsaved(st)
            n0 = length(st.model.nodes)
            # Cancel: nothing happens
            A.request!(st, :new, "parti-gyle")
            @test st.confirm_action === :new
            frames!(win, 2)
            @test win.list.count > 100
            A.answer!(st, :cancel)
            @test st.confirm_action === :none && length(st.model.nodes) == n0 && A.unsaved(st)
            # Discard: goes on
            A.request!(st, :new, "parti-gyle"); A.answer!(st, :discard)
            @test length(st.model.nodes) != n0 && !A.unsaved(st)
            # Save: saves (to the file it has), then goes on
            st = A.AppState(SINGLE); win = Window(st)
            copy = joinpath(dir, "copy.quiver.json"); cp(SINGLE, copy)
            A.open_path!(st, copy)
            A.select_node!(st, findfirst(n -> n.label === :pale, st.model.nodes))
            A.commit_field!(st, :amount, "5 kg")
            A.request!(st, :new, "single batch"); A.answer!(st, :save)
            @test st.model.status.file == "" && A.open_path!(st, copy)
            @test startswith(st.model.nodes[findfirst(n -> n.label === :pale, st.model.nodes)].contents, "5.00 kg")
            # Save with no file yet: the dialog asks for one, and nothing else happens
            A.new_from_template!(st, "single batch"); A.add_water!(st)
            A.request!(st, :open); A.answer!(st, :save)
            @test st.dialog.is_open && st.dialog_action === :save
            # buttons: Cancel, Discard and Save are all there to click
            Strata.close_file_dialog!(st.dialog)
            A.request!(st, :quit); frames!(win, 2)
            for id in ("cf_cancel", "cf_discard", "cf_save")
                @test widget_rect(win.ui, widget_id(id)).w > 0
            end
            r = widget_rect(win.ui, widget_id("cf_discard"))
            click!(win, r.x + r.w / 2, r.y + r.h / 2); frames!(win)
            @test st.quit && win.ui.input.quit
            # closing the window asks too
            st = A.AppState(SINGLE); win = Window(st)
            A.select_node!(st, findfirst(n -> n.label === :pale, st.model.nodes))
            A.commit_field!(st, :amount, "5 kg")
            win.ui.input.close_requested = true; frames!(win)
            @test st.confirm_action === :quit && !win.ui.input.close_requested && !st.quit
        end
    end

    @testset "the first line: the name, the version and the GitHub mark" begin
        @test A.APP_VERSION == Base.parsed_toml(joinpath(@__DIR__, "..", "Project.toml"))["version"]
        st = A.AppState(SINGLE); st.open_links = false
        win = Window(st)
        frames!(win, 2)
        r = widget_rect(win.ui, A.GITHUB_ID)
        @test r.w > 0 && r.y < 40                                   # in the menu bar, at its right end
        @test r.x + r.w > 1300
        click!(win, r.x + r.w / 2, r.y + r.h / 2); frames!(win)
        @test st.link == A.REPO_URL
    end

    @testset "importing a BeerJSON recipe" begin
        bj = joinpath(DATA, "bitter.beerjson.json")
        st = A.AppState(SINGLE); win = Window(st)
        @test A.import_beerjson!(st, bj)                      # one recipe: imported at once
        @test st.model.status.file == "" && st.model.status.dirty && !isempty(st.model.nodes)
        @test !A.import_beerjson!(st, joinpath(DATA, "single_batch.quiver.json")) && !isempty(st.message)
        # several recipes: the user chooses
        st = A.AppState(SINGLE); win = Window(st)
        st.import_path = bj; st.import_names = ["first", "second"]
        frames!(win, 2)
        r = widget_rect(win.ui, widget_id("import_1"))
        @test r.w > 0
        click!(win, r.x + r.w / 2, r.y + r.h / 2); frames!(win)
        @test isempty(st.import_names) && st.model.status.file == "" && st.model.status.dirty
    end

    @testset "importing a BeerJSON recipe from its text (the web version)" begin
        text = read(joinpath(DATA, "bitter.beerjson.json"), String)
        st = A.AppState(SINGLE)
        @test A.import_beerjson_text!(st, text)               # one recipe: imported at once
        @test st.model.status.file == "" && st.model.status.dirty && !isempty(st.model.nodes) && st.import_text == ""
        # not a BeerJSON document: the status bar says so, the quiver stays
        n = length(st.model.nodes)
        @test !A.import_beerjson_text!(st, "{ not json") && st.message == BrewQuiverUICore.NOT_BEERJSON
        @test !A.import_beerjson_text!(st, read(joinpath(DATA, "single_batch.quiver.json"), String)) && !isempty(st.message)
        @test length(st.model.nodes) == n
        # a recipe that does not exist
        st.import_text = text
        @test !A.import_text_recipe!(st, 7) && st.message == BrewQuiverUICore.NO_SUCH_RECIPE
        # the recipe the user chose, from the text (the web build's chooser calls this)
        st = A.AppState(SINGLE)
        st.import_text = text
        @test A.import_text_recipe!(st, 1) && st.model.status.dirty && st.model.status.file == "" && st.import_text == ""
    end

    @testset "the shortcuts of the files" begin
        mktempdir() do dir
            st = A.AppState(SINGLE); win = Window(st)
            win.ui.input.key_mod = MOD_CTRL; win.ui.input.last_key = KEY_O; frames!(win, 2)
            @test st.dialog.is_open && st.dialog_action === :open
            Strata.close_file_dialog!(st.dialog); frames!(win)
            A.add_water!(st)
            win.ui.input.key_mod = MOD_CTRL | MOD_SHIFT; win.ui.input.last_key = KEY_S; frames!(win)
            @test st.dialog.is_open && st.dialog_action === :save
            Strata.close_file_dialog!(st.dialog); frames!(win)
            @test !st.dialog.is_open
            win.ui.input.key_mod = UInt16(0)
        end
    end

    @testset "carbonation is in volsCO2, written and read as vols" begin
        st = A.AppState(SINGLE)
        x = node_summary(st.session, :bottles).carbonation
        @test unit(x) == UnitfulBrewing.volsCO2 && dimension(x) != dimension(UNITFUL_VOLS)      # not plain vols
        @test endswith(format(x), " vols") && !occursin("CO", format(x))
        # a level typed as vols, vol or volsCO2 is volsCO2
        for t in ("2.4 vols", "2.4 vol", "2.4 volsCO2")
            v = parse_value(t)
            @test unit(v) == unit(x) && ustrip(v) == 2.4
        end
        # a level in plain vols (dissolved gas of any kind) is refused by the engine
        @test_throws ArgumentError BrewQuiver.Carbonate(2.4 * UNITFUL_VOLS)
        @test BrewQuiver.Carbonate(2.4 * unit(x)) isa BrewQuiver.Carbonate
        # the solver: a goal in vols (or g/L) is reached, and the report writes the unit as a brewer does
        win = Window(st)
        st.solve_node = Int32(findfirst(n -> n.label === :bottles, st.model.nodes))
        st.solve_measure = Int32(findfirst(m -> m.name == "carbonation", A.SOLVE_MEASURES))
        opts = A.solve_options(st)
        st.solve_vary = Int32(findfirst(o -> o.text == "the amount of priming_sugar", opts))
        st.solve_unit = Int32(1); st.solve_goal = TextBuffer("2.4")
        @test A.run_solve!(st)
        @test abs(ustrip(node_summary(st.session, :bottles).carbonation) - 2.4) < 1e-3
        @test any(l -> occursin("wanted 2.40 vols, reached 2.40 vols", l), st.solve_report)
        st.solve_unit = Int32(2); st.solve_goal = TextBuffer("4.7")
        @test A.run_solve!(st)
        @test any(l -> occursin("wanted 4.7 g/L", l), st.solve_report)
        # the inspector shows it as vols
        A.select_node!(st, findfirst(n -> n.label === :bottles, st.model.nodes))
        @test any(kv -> kv.key == "Carbonation" && endswith(kv.value, " vols"), st.model.detail.results)
    end

    @testset "solving for a target" begin
        st = A.AppState(SINGLE); win = Window(st)
        opts = A.solve_options(st)
        @test any(o -> startswith(o.text, "all the fermentables"), opts) && any(o -> o.text == "the amount of pale", opts)
        @test any(o -> occursin("time of", o.text), opts)
        # the window opens on the selected node
        A.select_node!(st, findfirst(n -> n.label === :chilled, st.model.nodes))
        A.open_solve!(st); frames!(win, 2)
        @test st.solve_open && st.model.nodes[st.solve_node].label === :chilled
        @test win.list.count > 100
        # original gravity 1.060 by the grain bill
        st.solve_measure = Int32(1); st.solve_unit = Int32(1)
        st.solve_vary = Int32(findfirst(o -> startswith(o.text, "all the fermentables"), opts))
        st.solve_goal = TextBuffer("1.060")
        @test A.run_solve!(st)
        @test any(l -> startswith(l, "Solved in"), st.solve_report)
        sm = node_summary(st.session, :chilled)
        @test abs(ustrip(sm.original_gravity) - 1.060) < 1e-4
        @test undo_description(st.session) == "Solve for the original_gravity of :chilled"
        A.undo_edit!(st)
        @test abs(ustrip(node_summary(st.session, :chilled).original_gravity) - 1.060) > 1e-3
        # in plato, and a refusal for a goal that is not a number or not one the solver can reach
        st.solve_unit = Int32(2); st.solve_goal = TextBuffer("12.5")
        @test A.run_solve!(st)
        st.solve_goal = TextBuffer("abc")
        @test !A.run_solve!(st) && occursin("not a number", st.message)
        st.solve_goal = TextBuffer("")
        @test !A.run_solve!(st) && !isempty(st.solve_report)
        # the buttons
        st.solve_goal = TextBuffer("1.050"); st.solve_unit = Int32(1); st.message = ""
        frames!(win, 2)
        r = widget_rect(win.ui, widget_id("sv_run")); @test r.w > 0
        click!(win, r.x + r.w / 2, r.y + r.h / 2); frames!(win)
        @test any(l -> startswith(l, "Solved"), st.solve_report)
        r = widget_rect(win.ui, widget_id("sv_close"))
        click!(win, r.x + r.w / 2, r.y + r.h / 2); frames!(win)
        @test !st.solve_open
    end

    @testset "preferences: the units and the models" begin
        mktempdir() do dir
            path = joinpath(dir, "brewquiver", "units.toml")
            st = A.AppState(SINGLE); st.prefs_path = path
            A.set_units!(st.session, st.prefs); win = Window(st)
            pale() = st.model.nodes[findfirst(n -> n.label === :pale, st.model.nodes)].contents
            @test startswith(pale(), "4.50 kg")
            win.ui.input.key_mod = MOD_CTRL; win.ui.input.last_key = Int32(','); frames!(win, 2)
            @test st.prefs_open && win.list.count > 100
            win.ui.input.key_mod = UInt16(0)
            # a unit: the quiver shows in it, and the choice is saved for the next time
            A.choose_unit!(st, :fermentable, findfirst(u -> u == BrewQuiverUICore.Unitful.u"lb", UNIT_CHOICES.fermentable))
            @test startswith(pale(), "9.92 lb") && isfile(path)
            st2 = A.AppState(SINGLE); st2.prefs_path = path
            A.load_prefs!(st2)
            @test startswith(st2.model.nodes[findfirst(n -> n.label === :pale, st2.model.nodes)].contents, "9.92 lb")
            # a new quiver is in them too, and typing in them
            A.new_from_template!(st, "single batch")
            @test startswith(pale(), "9.92 lb")
            A.select_node!(st, findfirst(n -> n.label === :pale, st.model.nodes))
            @test A.commit_field!(st, :amount, "10")
            @test startswith(pale(), "10 lb")
            # a file that cannot be read: the defaults, and a message
            write(path, "fermentable = \"furlong\"")
            st3 = A.AppState(SINGLE); st3.prefs_path = path; A.load_prefs!(st3)
            @test !isempty(st3.message) && st3.prefs == A.DEFAULT_PREFS
            # the models: a step of the history
            st = A.AppState(SINGLE); st.prefs_path = joinpath(dir, "other.toml"); win = Window(st)
            ibu() = node_summary(st.session, :wort).ibu
            ibu0 = ibu()
            @test A.model_index(st.session, :bitterness) == 1
            @test A.choose_model!(st, :bitterness, 2)
            @test A.model_index(st.session, :bitterness) == 2 && ibu() != ibu0
            @test occursin("model", lowercase(undo_description(st.session)))
            A.undo_edit!(st)
            @test A.model_index(st.session, :bitterness) == 1 && ibu() == ibu0
            @test A.choose_model!(st, :bitterness, 1)            # already so: nothing happens
            @test !canundo(st.session) || undo_description(st.session) != "Use the default models"
            # the window with a quiver and without
            st.prefs_open = true; frames!(win, 2); @test win.list.count > 100
            e = A.AppState(; prefs_path = joinpath(dir, "e.toml")); e.prefs_open = true
            frames!(Window(e), 2)
        end
    end

    @testset "the timeline tab" begin
        st = A.AppState(PARTI); win = Window(st)
        tl = st.model.timeline
        @test length(tl.rows) > 3 && tl.makespan > 60 * 24
        @test all(r -> !isempty(r.bars) && all(b -> b.to >= b.from, r.bars), tl.rows)
        @test A.duration_text(0.0f0) == "0" && A.duration_text(90.0f0) == "1 h 30 min" &&
              A.duration_text(60.0f0 * 24 * 3) == "3 d" && A.duration_text(45.0f0) == "45 min"
        @test A.axis_step(100.0f0) == 15.0f0 && A.axis_step(60.0f0 * 24 * 14) == 2880.0f0
        st.tab = Int32(4); frames!(win, 3)
        @test win.list.count > 100
        # a click on a bar selects its node
        r = widget_rect(win.ui, A.TIMELINE_ID)
        @test r.w > 0
        row = findfirst(rw -> any(b -> b.label == "fermentor1", rw.bars), tl.rows)
        bar = tl.rows[row].bars[findfirst(b -> b.label == "fermentor1", tl.rows[row].bars)]
        scale = (r.w - A.TL_LABEL_W - 16.0f0) / tl.makespan
        x = r.x + A.TL_LABEL_W + (bar.from + bar.to) / 2 * scale
        y = r.y + A.TL_AXIS_H + (row - 1) * A.TL_ROW_H + 10
        click!(win, x, y); frames!(win)
        @test selected_labels(st) == [:fermentor1]
        # a quiver that does not brew has no timeline, and the tab says so
        e = A.AppState(; prefs_path = "none.toml"); e.tab = Int32(4); frames!(Window(e), 2)
        @test isempty(e.model.timeline.rows)
        # the shortcuts window
        win.ui.input.last_key = A.KEY_F1; frames!(win, 2)
        @test st.help_open && win.list.count > 100
    end

    @testset "the dialog of the operating system" begin
        mktempdir() do dir
            # no dialog to ask: the one in the window
            st = A.AppState(SINGLE); st.native = true
            withenv("PATH" => dir) do
                @test !A.native_available()
                A.open_dialog!(st)
                @test st.dialog.is_open && st.dialog_action === :open
            end
            Strata.close_file_dialog!(st.dialog)
            if Sys.islinux()
                # a zenity that answers with a path, one that is cancelled
                answer = joinpath(dir, "answer.txt")
                write(joinpath(dir, "zenity"), "#!/bin/sh\ncat '$answer'\n")
                chmod(joinpath(dir, "zenity"), 0o755)
                withenv("PATH" => string(dir, ":", ENV["PATH"])) do
                    @test A.native_available()
                    copy = joinpath(dir, "copy.quiver.json"); cp(SINGLE, copy)
                    write(answer, copy * "\n")
                    st = A.AppState(; native = true)
                    A.open_dialog!(st)                              # the file is opened at once, no window
                    @test !st.dialog.is_open && st.model.status.file == "copy.quiver.json"
                    A.add_water!(st)
                    out = joinpath(dir, "saved")
                    write(answer, out * "\n")
                    A.save_as_dialog!(st)
                    @test isfile(out * ".quiver.json") && !A.unsaved(st)
                    n = length(st.model.nodes)
                    write(answer, "")                               # cancelled: nothing happens
                    A.open_dialog!(st); A.save_as_dialog!(st); A.import_dialog!(st)
                    @test length(st.model.nodes) == n && st.message == "" && !st.dialog.is_open
                    write(answer, joinpath(DATA, "bitter.beerjson.json") * "\n")
                    A.import_dialog!(st)
                    @test st.model.status.file == "" && st.model.status.dirty
                end
            end
        end
    end

    @testset "the style of the product: the dials" begin
        st = A.AppState(SINGLE); win = Window(st)
        sy = st.model.style
        # no style chosen: the closest one is shown from the start, and marked as a guess
        @test sy.has_node && sy.node == "bottles" && sy.has_style && sy.guessed && sy.has_values
        @test sy.has_liquid && length(sy.bars) == 5
        frames!(win, 2)
        @test win.list.count > 500                             # the glass and five dials, from the start
        # a style: kept in the file, one step of the history
        @test A.choose_style!(st, "18B")
        sy = st.model.style
        @test sy.has_style && sy.style_name == "American Pale Ale" && length(sy.bars) == 5
        @test [b.name for b in sy.bars] == ["OG", "FG", "ABV", "IBU", "SRM"]
        @test sy.bars[1].value_text == "1.055" && sy.bars[1].range_text == "1.045–1.060" && sy.bars[1].inside
        @test sy.bars[3].range_text == "4.5–6.2%" && sy.bars[4].value_text == "21" && !sy.bars[4].inside
        @test !sy.fits && sy.summary == "Outside the style: IBU low."
        @test undo_description(st.session) == "Set the app.style of :bottles" && st.model.status.dirty
        @test !sy.guessed                                      # chosen, not guessed
        frames!(win, 2); @test win.list.count > 500             # the glass and five dials
        # the panel is there whatever the tab of the dock
        for t in 1:4
            st.tab = Int32(t); frames!(win, 2)
            @test widget_rect(win.ui, widget_id("style_choose")).w > 0
        end
        # saved with the quiver, and back
        mktempdir() do dir
            path = joinpath(dir, "q.quiver.json")
            @test A.save_to!(st, path)
            st2 = A.AppState(path)
            @test st2.model.style.has_style && st2.model.style.style_id == "18B"
        end
        # a refusal, the other styles, clearing, undoing
        @test !A.choose_style!(st, "ZZZ") && !isempty(st.message) && st.model.style.style_id == "18B"
        @test A.choose_style!(st, "21A") && st.model.style.style_name == "American IPA"
        @test A.choose_style!(st, "") && st.model.style.guessed   # cleared: back to the closest match
        # (UICore merges consecutive choices on one product into one step, but not across the save)
        A.undo_edit!(st)
        @test st.model.style.style_id == "18B"
        # a style with no ranges of its own
        @test A.choose_style!(st, "28A")
        @test st.model.style.has_style && occursin("no fixed ranges", st.model.style.summary) &&
              all(b -> isnan(b.lo), st.model.style.bars)
        frames!(win, 2); @test win.list.count > 100
        # a style that fits
        pale = A.AppState(SINGLE)
        A.choose_style!(pale, "18B")
        # a style that the guidelines do not know (the file was edited): none
        apply!(pale.session, SetView(:bottles, "app.style", "99Z")); A.refresh!(pale)
        @test !pale.model.style.has_style
    end

    @testset "the style numbers follow the unit preferences" begin
        st = A.AppState(SINGLE); A.choose_style!(st, "18B")
        # the color is read in EBC out of the box (DEFAULT_PREFS); the rest is UICore's own
        og = st.model.style.bars[1]; col = st.model.style.bars[5]
        @test og.value_text == "1.055" && col.label == "Color (EBC)"
        @test isapprox(col.value, 7.5 * 1.97; atol = 0.3) && col.inside
        A.set_prefs!(st, UnitPreferences(gravity = UNIT_CHOICES.gravity[2], color = UNIT_CHOICES.color[1]))
        sy = st.model.style; og = sy.bars[1]; srm = sy.bars[5]
        @test endswith(og.value_text, " °P") && endswith(og.range_text, " °P") && og.inside
        @test isapprox(og.value, 13.6; atol = 0.2) && isapprox(og.lo, 11.2; atol = 0.2) && og.floor == 0.0
        @test srm.label == "Color (SRM)" && srm.value_text == "7.5" && srm.inside
        @test sy.bars[3].value_text == "5.7%" && sy.bars[4].value_text == "21"      # ABV and IBU: as they are
        @test sy.summary == "Outside the style: IBU low."
        frames!(Window(st), 2)
        A.set_prefs!(st, UnitPreferences(color = UNIT_CHOICES.color[3]))
        @test st.model.style.bars[5].label == "Color (°L)" && st.model.style.bars[1].value_text == "1.055"
    end

    @testset "the style chooser; the product of the tab" begin
        st = A.AppState(PARTI); win = Window(st)
        products = [n.label for n in st.model.nodes if n.kind == A.KIND_PRODUCT]
        @test length(products) >= 2
        # the glass starts on the topmost of the last compartments, not simply the last
        top = st.model.nodes[A.top_last_liquid(st.model.nodes)]
        @test st.model.style.node == top.name && top.label in products
        A.select_node!(st, findfirst(n -> n.label === last(products), st.model.nodes))
        @test st.model.style.node == string(last(products))       # it follows a compartment that was selected
        frames!(win, 2)
        # the chooser: open, search, take the first with Enter
        r = widget_rect(win.ui, widget_id("style_choose")); @test r.w > 0
        click!(win, r.x + r.w / 2, r.y + r.h / 2); frames!(win, 2)
        # every style, not the first handful: the list used to stop at 4C with no way to reach the rest
        @test st.style_open && length(st.style_hits) == length(BJCP_STYLES)
        @test any(h -> startswith(h, "21A"), st.style_hits)
        @test any(h -> startswith(h, "34C"), st.style_hits)
        st.style_buf = TextBuffer("kolsch"); frames!(win, 2)
        @test st.style_hits == ["5B  Kölsch"] && st.style_hit_ids == ["5B"]
        win.ui.input.last_key = KEY_RETURN; frames!(win, 2)
        @test !st.style_open && st.model.style.style_id == "5B"
        # a click on a hit
        A.open_style_chooser!(st); st.style_buf = TextBuffer("porter"); frames!(win, 3)
        r = widget_rect(win.ui, widget_id("style_hit_1")); @test r.w > 0
        click!(win, r.x + r.w / 2, r.y + r.h / 2); frames!(win, 2)
        @test !st.style_open && occursin("Porter", st.model.style.style_name)
        # the quiver with no product
        e = A.AppState(; prefs_path = "none.toml"); frames!(Window(e), 2)
        @test !e.model.style.has_node && !A.choose_style!(e, "18B")
    end

    @testset "the Lots tab: the type, the amount and what the lot feeds" begin
        st = A.AppState(SINGLE); win = Window(st)
        lots = st.model.lots
        @test [l.title for l in lots] == ["pale", "crystal", "goldings", "yeast", "strike_water",
                                          "sparge_water", "priming_sugar"]
        by = Dict(l.title => l for l in lots)
        @test by["pale"].kind == "Fermentable" && by["pale"].amount == "4.50 kg" && by["pale"].goes_to == "mash"
        @test by["goldings"].kind == "Hop" && by["goldings"].amount == "50 g"
        @test by["goldings"].goes_to == "kettle, kettle"          # two additions, two arrows
        @test by["yeast"].kind == "Culture" && by["yeast"].goes_to == "fermentor"
        @test by["strike_water"].kind == "Water" && by["strike_water"].amount == "16.0 L"
        # what each lot gives to the beer, from UICore's lot_contributions: a share, and blank where the
        # measure does not apply (a malt adds no bitterness, a hop no gravity, water and yeast neither)
        @test by["pale"].gravity == "91% · 50.3 points" && by["pale"].color == "43%"
        @test isempty(by["pale"].bitterness)
        @test by["goldings"].bitterness == "100% · 20.6 IBU"
        @test isempty(by["goldings"].gravity) && isempty(by["goldings"].color)
        @test all(isempty, (by["yeast"].gravity, by["yeast"].color, by["yeast"].bitterness))
        @test by["priming_sugar"].color == "0%"      # it reaches the bottles, but gives the beer no color
        # the shares are of the beer, the last compartment that holds a liquid: an empty stage added at the
        # end is not it, and does not take every share to nothing
        A.add_stage!(st); A.refresh!(st)
        @test (Dict(l.title => l for l in st.model.lots))["pale"].gravity == "91% · 50.3 points"
        A.undo_edit!(st)
        @test A.lot_kind(nothing, true, true) == "Mixed" && A.lot_kind(:agent, false, false) == "Agent"
        # the table is the tab the window opens on, and a click on a row selects the lot
        @test st.tab == Int32(1) && length(st.lots.rows) == length(lots)
        row = findfirst(i -> i != 0 && st.model.nodes[i].label === :goldings, st.lot_nodes)
        Strata.table_select_row!(st.lots.state, row)
        frames!(win)
        @test selected_labels(st) == [:goldings]
        # and the vessels table no longer carries them
        @test !any(i -> i != 0 && st.model.nodes[i].kind == A.KIND_LOT, st.table_nodes)
    end

    @testset "the inspector: any node, and blank where nothing applies" begin
        st = A.AppState(SINGLE); win = Window(st)
        # only the compartments that hold a liquid can be put in the glass: no lot, not even a liquor
        @test !isempty(st.model.choices)
        @test [c.text for c in st.model.choices][1] == "mashtun  ·  mash"
        @test !any(c -> c.label in (:pale, :strike_water, :goldings), st.model.choices)
        @test all(c -> let n = st.model.nodes[findfirst(x -> x.label == c.label, st.model.nodes)]
                      n.kind != A.KIND_LOT && n.has_liquid
                  end, st.model.choices)
        # it starts on the topmost of the last compartments
        @test st.model.style.node == "bottles" && st.dial_node === :bottles
        # a vessel in the middle of the brew: the beer's style, read honestly
        A.select_node!(st, findfirst(n -> n.label === :kettle, st.model.nodes))
        sy = st.model.style
        @test sy.node == "kettle" && sy.guessed && sy.has_liquid && sy.has_values
        @test !sy.fits && occursin("ABV low", sy.summary)              # unfermented: FG high, ABV low
        # selecting a lot inspects it but leaves the glass where it was: a malt has nothing to compare
        A.select_node!(st, findfirst(n -> n.label === :pale, st.model.nodes))
        @test st.model.detail.title == "pale" && st.model.style.node == "kettle"
        frames!(win, 2)
        @test widget_rect(win.ui, A.STYLE_ID).w > 0                    # the dials are still drawn
        # the selector moves the glass and nothing else: the lot stays selected
        st.node_pick_open = true; frames!(win, 2)
        r = widget_rect(win.ui, widget_id("node_pick_2")); @test r.w > 0
        click!(win, r.x + r.w / 2, r.y + r.h / 2); frames!(win, 2)
        @test !st.node_pick_open && st.model.style.node == string(st.model.choices[2].label)
        @test selected_labels(st) == [:pale]
    end

    @testset "what a lot holds, drawn" begin
        st = A.AppState(SINGLE)
        kind(l) = (A.select_node!(st, findfirst(n -> n.label === l, st.model.nodes)); st.model.detail.art)
        # the form UICore gives the lot, not its role: the goldings of the starter library are pellets and
        # the priming sugar is a powder, which the role alone could not tell from a cone and from a grain
        @test lot_form(st.session, :goldings) === :pellet && kind(:goldings) == A.ART_PELLET
        @test lot_form(st.session, :priming_sugar) === :sugar && kind(:priming_sugar) == A.ART_POWDER
        @test kind(:pale) == A.ART_GRAIN && kind(:crystal) == A.ART_GRAIN
        @test kind(:yeast) == A.ART_CULTURE && kind(:strike_water) == A.ART_WATER
        @test kind(:kettle) == A.ART_NONE && kind(:bottles) == A.ART_NONE   # only a lot holds an ingredient
        # every form of UICore's closed set has a drawing, and only :none has none
        for f in LOT_FORMS
            k = A.art_kind(f)
            f === :none ? (@test k == A.ART_NONE) : (@test k != A.ART_NONE)
        end
        @test A.art_kind(:grain) == A.art_kind(:fermentable)          # an unnamed kind is still a grain
        @test A.art_kind(:salt) == A.art_kind(:sugar) == A.ART_POWDER  # both a pile, told apart by color
        @test A.art_tint(:salt, BLANK, false) != A.art_tint(:sugar, BLANK, false)
        @test A.art_tint(:acid, BLANK, false) != A.art_tint(:water, BLANK, false)
        @test A.art_tint(:cone, BLANK, false) == A.art_tint(:pellet, BLANK, false)
        # the color of a fermentable is the lot's own, and the graph draws its card in the same one
        A.select_node!(st, findfirst(n -> n.label === :pale, st.model.nodes))
        pale = st.model.nodes[findfirst(n -> n.label === :pale, st.model.nodes)]
        @test pale.has_color && st.model.detail.art_color == pale.color
        @test A.art_tint(:grain, pale.color, true) == pale.color
        @test A.art_tint(:water, pale.color, true) != pale.color      # a liquor keeps its own blue
        # every drawing puts something in its box and nothing outside it: drawn on a framebuffer larger
        # than the box, no pixel beyond the box is touched
        function spill(k)
            w = 200; h = 220; box = Rect(40.0f0, 35.0f0, 120.0f0, 150.0f0)
            fb = Strata.Framebuffer(w, h); Strata.clear!(fb, Strata.rgba(0, 0, 0))
            list = DrawList(65536); Strata.reset!(list)
            A.ingredient_art!(list, k, Strata.rgba(0xff, 0xc7, 0x53), box)
            Strata.execute!(fb, list, Strata.empty_sdf_atlas())
            inside = 0; outside = 0
            for y in 0:h - 1, x in 0:w - 1
                fb.pixels[y * w + x + 1] == 0xff000000 && continue
                if x < box.x || x > box.x + box.w || y < box.y || y > box.y + box.h
                    outside += 1
                else
                    inside += 1
                end
            end
            return (inside, outside)
        end
        for k in (A.ART_GRAIN, A.ART_HOP, A.ART_PELLET, A.ART_CULTURE, A.ART_FRUIT, A.ART_POWDER, A.ART_WATER)
            ins, out = spill(k)
            @test ins > 500 && out == 0
        end
        @test spill(A.ART_NONE) == (0, 0)
        list = DrawList(65536); Strata.reset!(list)
        A.ingredient_art!(list, A.ART_NONE, Strata.rgba(0, 0, 0), Rect(0.0f0, 0.0f0, 120.0f0, 150.0f0))
        @test list.count == 0
    end

    @testset "the timeline shows the frame it is asked for" begin
        st = A.AppState(PARTI); win = Window(st); st.tab = Int32(4); frames!(win, 3)
        span = st.model.timeline.makespan
        @test span > 60 * 24
        # it starts on the whole brew
        @test A.timeline_window(st, span) == (0.0f0, span)
        # a frame drawn on the axis becomes the window
        A.timeline_frame!(st, span, 300.0f0, 60.0f0)          # whichever way round it is drawn
        @test A.timeline_window(st, span) == (60.0f0, 240.0f0)
        frames!(win, 2); @test win.list.count > 100
        # zooming keeps the minute under the pointer where it was
        A.timeline_zoom!(st, span, 0.5f0, 0.0f0)              # about the left edge
        from, w = A.timeline_window(st, span)
        @test from == 60.0f0 && w == 120.0f0
        A.timeline_zoom!(st, span, 0.5f0, 1.0f0)              # about the right edge
        from, w = A.timeline_window(st, span)
        @test from + w ≈ 180.0f0 && w == 60.0f0
        # it never gets shorter than two minutes, nor longer than the brew
        for _ in 1:20; A.timeline_zoom!(st, span, 0.5f0, 0.5f0); end
        @test A.timeline_window(st, span)[2] == A.TL_MIN_SPAN
        for _ in 1:40; A.timeline_zoom!(st, span, 2.0f0, 0.5f0); end
        @test A.timeline_window(st, span) == (0.0f0, span) && st.tl_span == 0.0f0
        # and a frame that runs past the end is pulled back inside
        A.timeline_frame!(st, span, span - 30.0f0, span + 500.0f0)
        from, w = A.timeline_window(st, span)
        @test from + w <= span + 0.01f0
        A.timeline_whole!(st); frames!(win, 2)
        @test A.timeline_window(st, span) == (0.0f0, span)
        # the wheel over the panel zooms it
        r = widget_rect(win.ui, A.TIMELINE_ID)
        win.ui.input.mouse_x = r.x + r.w / 2; win.ui.input.mouse_y = r.y + r.h / 2
        win.ui.input.wheel_y = 1.0f0; frames!(win, 2)
        @test st.tl_span > 0.0f0 && st.tl_span < span
    end

    @testset "the brew, its author and its date can be typed in" begin
        st = A.AppState(SINGLE); win = Window(st)
        for id in (A.BREW_NAME_ID, A.BREW_AUTHOR_ID, A.BREW_DATE_ID)
            @test widget_rect(win.ui, id).w > 40      # a field, not a dash
        end
        st.brew_name = TextBuffer("Sunday bitter")
        st.brew_author = TextBuffer("R. Rosa")
        st.brew_date = TextBuffer("2 January 2027")
        frames!(win, 2)
        @test text_buffer_string(st.brew_name) == "Sunday bitter"
        # what is typed is the window's, not the quiver's: it is not saved and does not dirty the brew
        @test !A.unsaved(st)
        # and a quiver that comes in brings an empty line with it
        A.adopt!(st, BrewQuiverUICore.Session(BrewQuiverUICore.template("single batch"))); frames!(win, 2)
        @test text_buffer_string(st.brew_name) == "" && text_buffer_string(st.brew_author) == "" &&
              text_buffer_string(st.brew_date) == ""
        # a narrow window keeps the name and drops the other two, which have no room
        nw = Window(st; w = 420, h = 900); frames!(nw, 2)
        @test nw.st.narrow
        @test widget_rect(nw.ui, A.BREW_NAME_ID).w > 40
    end

    @testset "the chooser says which styles the beer fits" begin
        # nothing fits the single batch: its OG is above the closest style's range
        st = A.AppState(SINGLE)
        @test !st.model.style.fits
        @test isempty(A.fitting_styles(st.session, st.model.style.label))
        # the parti-gyle's barley wine fits one, and it is the one the dials settled on
        st = A.AppState(PARTI); win = Window(st)
        fits = A.fitting_styles(st.session, st.model.style.label)
        @test fits == ["22D"] && st.model.style.style_id == "22D" && st.model.style.fits
        # a style that fits is ticked in the list, and the button leaves only those
        A.open_style_chooser!(st); frames!(win, 2)
        @test st.style_fits == ["22D"]
        @test !st.style_fits_only && length(st.style_hits) == length(BJCP_STYLES)
        @test any(h -> startswith(h, "✓  22D"), st.style_hits)
        A.set_style_fits_only!(st, true); frames!(win, 2)
        @test st.style_hit_ids == ["22D"]
        # and a search still runs inside the ones that fit
        st.style_query = "lager"; A.style_search!(st, "lager")
        @test isempty(st.style_hit_ids)
        A.set_style_fits_only!(st, false)
        @test !isempty(st.style_hit_ids)
    end

    @testset "the quantity and the destination are edited from the lots table" begin
        st = A.AppState(SINGLE); win = Window(st); frames!(win, 2)
        cell(row, col) = Strata.table_cell_rect(st.lots, row, col)
        # the quantity: a click on the cell opens the editor over it, holding what is there
        r = cell(1, A.LOT_AMOUNT_COL); @test r.w > 0
        click!(win, r.x + r.w / 2, r.y + r.h / 2); frames!(win, 2)
        @test st.lot_amount_row == 1
        @test text_buffer_string(st.lot_amount_buf) == "4.50 kg"
        @test selected_labels(st) == [:pale]              # the row it edits is the row it selects
        # Enter sends it through UICore, which reads the unit of the ingredient's role
        st.lot_amount_buf = TextBuffer("5 kg")
        win.ui.input.last_key = KEY_RETURN; frames!(win, 2)
        @test st.lot_amount_row == 0
        @test st.model.lots[1].amount == "5.00 kg"
        @test occursin("5 kg", undo_description(st.session))
        # Escape leaves the lot alone
        r = cell(1, A.LOT_AMOUNT_COL)
        click!(win, r.x + r.w / 2, r.y + r.h / 2); frames!(win, 2)
        st.lot_amount_buf = TextBuffer("9 kg")
        win.ui.input.last_key = KEY_ESCAPE; frames!(win, 2)
        @test st.lot_amount_row == 0 && st.model.lots[1].amount == "5.00 kg"

        # where it goes: the chooser marks the compartments it already pours into
        st = A.AppState(SINGLE); win = Window(st); frames!(win, 2)
        gold = findfirst(l -> l.title == "goldings", st.model.lots)
        @test gold !== nothing
        r = Strata.table_cell_rect(st.lots, gold, A.LOT_GOES_COL); @test r.w > 0
        click!(win, r.x + r.w / 2, r.y + r.h / 2); frames!(win, 2)
        @test st.lot_goes_row == gold
        node = st.lot_nodes[gold]
        kettle = findfirst(n -> n.label === :kettle, st.model.nodes)
        @test A.destinations_of(st, node) == [kettle]
        # taking the destination away removes every arrow from the lot to it, in one step
        before = length(st.model.arrows)
        gone = count(a -> a.source == node && a.destination == kettle, st.model.arrows)
        @test gone == 2                                    # the goldings go into the kettle twice
        @test A.disconnect_nodes!(st, node, kettle)
        frames!(win, 2)
        @test length(st.model.arrows) == before - gone
        @test isempty(A.destinations_of(st, node))
        A.undo_edit!(st); frames!(win, 2)
        @test length(st.model.arrows) == before
    end

    @testset "the port of a card can be seen and taken hold of at any zoom" begin
        st = A.AppState(SINGLE); win = Window(st)
        c = Rect(100.0f0, 100.0f0, 150.0f0, 60.0f0)
        for z in (0.4f0, 0.6f0, 1.0f0, 2.0f0)
            @test A.port_radius(c, z) >= A.PORT_R || c.h / 2 < A.PORT_R   # never invisible
            @test A.port_radius(c, z) <= c.h / 2 + 0.01f0                 # never larger than the card
            @test A.on_port(c, z, c.x + c.w, c.y + c.h / 2)               # the dot itself
            @test A.on_port(c, z, c.x + c.w - 6.0f0, c.y + 4.0f0)         # the right edge, near the top
            @test !A.on_port(c, z, c.x + 10.0f0, c.y + c.h / 2)           # not the body of the card
        end
        # a target of at least PORT_HIT whatever the zoom: 9 px was what made it so hard to hit
        @test A.on_port(c, 0.5f0, c.x + c.w + 11.0f0, c.y + c.h / 2)

        # and the press is taken for the port wherever on it it lands. Half the dot hangs past the card,
        # so a press out there used to find no card under it and pan the quiver instead.
        st = A.AppState(SINGLE); win = Window(st)
        i = findfirst(n -> n.label === :sparge_water, st.model.nodes)
        A.select_node!(st, i); frames!(win, 12)            # let the camera finish bringing it into view
        port_at(dx) = begin                                # the camera can still drift: ask each time
            c2 = A.card_rect(st, A.graph_rect(win.ui), st.model.nodes[i])
            (c2.x + c2.w + dx, c2.y + c2.h / 2)
        end
        for dx in (-3.0f0, 0.0f0, 4.0f0, 8.0f0)            # inside the card, on it, and past its edge
            press!(win, port_at(dx)...)
            @test st.press_port
            @test st.press_node == i
            release!(win)
        end
        # and the drag from out there draws the arrow
        before = length(st.model.arrows)
        press!(win, port_at(8.0f0)...)
        kx, ky = card_center(win, :kettle)
        move!(win, kx, ky); frames!(win, 2)
        release!(win); frames!(win, 2)
        @test length(st.model.arrows) == before + 1
        @test any(a -> a.source_label === :sparge_water && a.destination_label === :kettle, st.model.arrows)
    end

    @testset "two more ways to connect two compartments" begin
        # a modifier and a click: from the compartment already selected to the one clicked. Shift and
        # Command are there for the Mac, whose window server takes a control-click for itself.
        for mod in (MOD_CTRL, MOD_SHIFT, A.MOD_GUI, UInt16(0x0400), UInt16(0x0002))
            st = A.AppState(SINGLE); win = Window(st)
            before = length(st.model.arrows)
            A.select_node!(st, findfirst(n -> n.label === :sparge_water, st.model.nodes)); frames!(win, 2)
            x, y = card_center(win, :kettle)      # both cards are inside the graph's rectangle
            win.ui.input.key_mod = mod
            click!(win, x, y); frames!(win, 2)
            win.ui.input.key_mod = UInt16(0)
            @test length(st.model.arrows) == before + 1
            @test any(a -> a.source_label === :sparge_water && a.destination_label === :kettle,
                      st.model.arrows)
            A.undo_edit!(st); frames!(win, 2)
            @test length(st.model.arrows) == before
        end
        st = A.AppState(SINGLE); win = Window(st)
        before = length(st.model.arrows)

        # what the quiver will not take is refused by UICore and said, not drawn
        st = A.AppState(SINGLE); win = Window(st)
        before = length(st.model.arrows)
        A.select_node!(st, findfirst(n -> n.label === :mash, st.model.nodes)); frames!(win, 2)
        x, y = card_center(win, :kettle)
        win.ui.input.key_mod = MOD_CTRL
        click!(win, x, y); frames!(win, 2)
        win.ui.input.key_mod = UInt16(0)
        @test length(st.model.arrows) == before
        @test occursin("transformation", st.message)
        @test selected_labels(st) == [:mash]      # and the choice stays where it was

        # no modifier: the click simply moves the choice along
        st = A.AppState(SINGLE); win = Window(st)
        before = length(st.model.arrows)
        A.select_node!(st, findfirst(n -> n.label === :sparge_water, st.model.nodes)); frames!(win, 2)
        x, y = card_center(win, :kettle)
        click!(win, x, y); frames!(win, 2)
        @test length(st.model.arrows) == before && selected_labels(st) == [:kettle]

        # a lot added while a vessel is selected pours into it, in one step of the history
        st = A.AppState(SINGLE); win = Window(st)
        before = length(st.model.arrows); steps = length(st.model.status.undo)
        A.select_node!(st, findfirst(n -> n.label === :kettle, st.model.nodes)); frames!(win, 2)
        @test A.selected_compartment(st) === :kettle
        @test A.add_lot!(st, "Biscuit Malt")
        frames!(win, 2)
        added = st.model.nodes[findfirst(n -> n.selected, st.model.nodes)].label
        nodes_before = length(st.model.nodes)
        @test any(a -> a.source_label === added && a.destination_label === :kettle, st.model.arrows)
        @test length(st.model.arrows) == before + 1
        A.undo_edit!(st); frames!(win, 2)
        # one step of the history, not two: the lot and its arrow go together
        @test length(st.model.arrows) == before
        @test length(st.model.nodes) == nodes_before - 1

        # a lot selected is not a vessel: nothing to pour into
        st = A.AppState(SINGLE); win = Window(st)
        A.select_node!(st, findfirst(n -> n.label === :pale, st.model.nodes)); frames!(win, 2)
        @test A.selected_compartment(st) === nothing
        before = length(st.model.arrows)
        @test A.add_lot!(st, "Biscuit Malt")
        @test length(st.model.arrows) == before
    end

    @testset "an open menu leaves the titles where they are" begin
        names = ("menu_file", "menu_edit", "menu_view", "menu_help")
        st = A.AppState(SINGLE); win = Window(st)
        closed = [widget_rect(win.ui, widget_id(n)).x for n in names]
        # a menu's separators belong to the menu, not to the bar: laid out in the bar they would take a
        # place of their own in the row and push every title after the open menu to the right
        for opened in names
            st = A.AppState(SINGLE); win = Window(st)
            r = widget_rect(win.ui, widget_id(opened))
            click!(win, r.x + r.w / 2, r.y + r.h / 2)
            frames!(win, 2)
            @test win.ui.overlays.menu_bar_open_id != Strata.WIDGET_ID_NONE      # it did open
            now = [widget_rect(win.ui, widget_id(n)).x for n in names]
            @test now == closed
        end
    end

    @testset "quitting closes the window on the frame it is asked" begin
        st = A.AppState(SINGLE); win = Window(st)
        @test !st.quit
        @test !win.ui.input.quit
        # the shell leaves its loop on input.quit and then waits for an event before drawing again, so a
        # quit raised during a frame has to reach the flag in that same frame: a frame later there may be
        # no event to draw it, and the window stays open
        win.ui.input.key_mod = MOD_CTRL; win.ui.input.last_key = A.KEY_Q
        A.render!(win.list, st, win.ui, win.w, win.h, AppMetrics())
        @test st.quit
        @test win.ui.input.quit
        Strata.reset_frame_input!(win.ui.input)
        win.ui.input.key_mod = UInt16(0)
        @test win.ui.input.quit                      # and the frame reset leaves it standing
    end

    @testset "quitting with unsaved work asks first" begin
        st = A.AppState(SINGLE); win = Window(st)
        A.add_water!(st); frames!(win, 2)
        @test A.unsaved(st)
        win.ui.input.key_mod = MOD_CTRL; win.ui.input.last_key = A.KEY_Q
        A.render!(win.list, st, win.ui, win.w, win.h, AppMetrics())
        @test !st.quit                               # it waits for the answer
        @test !win.ui.input.quit                     # and the window stays open meanwhile
        @test st.confirm_action === :quit
        Strata.reset_frame_input!(win.ui.input); win.ui.input.key_mod = UInt16(0)
        A.proceed!(st, :quit, "")                    # as the dialog's button does
        A.render!(win.list, st, win.ui, win.w, win.h, AppMetrics())
        @test st.quit && win.ui.input.quit
    end

    @testset "a dial fits the box it is given" begin
        st = A.AppState(SINGLE); win = Window(st)
        A.select_node!(st, findfirst(n -> n.label === :kettle, st.model.nodes))
        frames!(win, 3)
        ui = win.ui
        bars = st.model.style.bars
        @test length(bars) == 5
        # a dial draws inside its box at every height the window can give it: a short one drops the range,
        # then the name, rather than letting the row below it be drawn over
        function dial_spill(b, w, h)
            fw = 300; fh = 300; x0 = 40.0f0; y0 = 40.0f0
            fb = Strata.Framebuffer(fw, fh); Strata.clear!(fb, Strata.rgba(0, 0, 0))
            list = DrawList(131072); Strata.reset!(list)
            A.dial!(list, ui, b, x0, y0, w, h)
            Strata.execute!(fb, list, ui.atlas)
            inside = 0; outside = 0
            for y in 0:fh - 1, x in 0:fw - 1
                fb.pixels[y * fw + x + 1] == 0xff000000 && continue
                if x < x0 - 1 || x > x0 + w + 1 || y < y0 - 1 || y > y0 + h + 1
                    outside += 1
                else
                    inside += 1
                end
            end
            return (inside, outside)
        end
        for b in bars, h in (110.0f0, 90.0f0, 68.0f0, 58.0f0, 45.0f0)
            ins, out = dial_spill(b, 125.0f0, h)
            @test ins > 200
            @test out == 0
        end
        # what it gives up, and in which order
        _, _, label_tall, range_tall = A.dial_fit(125.0f0, 90.0f0, true)
        @test label_tall && range_tall
        _, _, label_mid, range_mid = A.dial_fit(125.0f0, 58.0f0, true)
        @test label_mid && !range_mid
        _, _, label_low, range_low = A.dial_fit(125.0f0, 45.0f0, true)
        @test !label_low && !range_low
        # a measure with no range of its own never claims the room for one
        r_no, _, _, range_no = A.dial_fit(125.0f0, 90.0f0, false)
        @test !range_no && r_no >= A.DIAL_MIN_RADIUS
    end

    @testset "a value too long for its column is shortened" begin
        st = A.AppState(SINGLE); win = Window(st)
        A.select_node!(st, findfirst(n -> n.label === :goldings, st.model.nodes))
        frames!(win, 3)
        ui = win.ui
        @test A.fit_text(ui, "short", 400.0f0) == "short"              # what fits is left alone
        long = "East Kent Goldings, whole, of the 2026 harvest"
        cut = A.fit_text(ui, long, 140.0f0)
        @test cut != long && endswith(cut, "…") && length(cut) < length(long)
        @test A.fit_text(ui, long, 1.0f0) == "…"                       # no room at all: the ellipsis alone
        @test A.fit_text(ui, long, 0.0f0) == long                      # no width given: no shortening
        @test A.fit_text(ui, "", 100.0f0) == ""
    end

    @testset "the logo and the version" begin
        c = A.LogoSpans()
        A.logo_spans!(c, 84.0f0)
        @test c.height == 84.0f0 && length(c.x) > 200 && length(c.x) == length(c.path)
        @test all(w -> w > 0.0f0, c.w) && maximum(c.path) <= Int32(A.LOGO_PATHS)
        n = length(c.x)
        A.logo_spans!(c, 84.0f0); @test length(c.x) == n          # the same height: kept, not rebuilt
        A.logo_spans!(c, 40.0f0); @test c.height == 40.0f0 && length(c.x) != n
        # drawn in the window, with the version under it
        st = A.AppState(SINGLE); win = Window(st)
        @test widget_rect(win.ui, A.LOGO_ID).w == 190.0f0
        @test occursin(".", A.APP_VERSION)
    end

    @testset "the dials" begin
        b(name, v, lo, hi) = A.StyleBar(name, name, v, lo, hi, "", "", lo <= v <= hi, 1, name == "FG" ? 1.0 : 0.0)
        # the scale holds the range with half its width on each side, and the value, even far out
        lo, hi = A.dial_scale(b("IBU", 40.0, 30.0, 50.0)); @test (lo, hi) == (20.0, 60.0)
        lo, hi = A.dial_scale(b("IBU", 5.0, 30.0, 50.0)); @test lo <= 5.0 && hi == 60.0
        lo, hi = A.dial_scale(b("IBU", 90.0, 30.0, 50.0)); @test hi >= 90.0
        lo, hi = A.dial_scale(b("FG", 1.012, 1.010, 1.015)); @test lo >= 1.0
        lo, hi = A.dial_scale(b("ABV", 1.0, 0.2, 0.4)); @test lo >= 0.0
        # green inside, amber within a tenth of the width, red beyond
        @test A.dial_color(b("IBU", 40.0, 30.0, 50.0), A.APP_DARK) == A.APP_DARK.success
        @test A.dial_color(b("IBU", 51.5, 30.0, 50.0), A.APP_DARK) == A.APP_DARK.warning
        @test A.dial_color(b("IBU", 28.5, 30.0, 50.0), A.APP_DARK) == A.APP_DARK.warning
        @test A.dial_color(b("IBU", 60.0, 30.0, 50.0), A.APP_DARK) == A.APP_DARK.danger
        @test A.fixed(21.0, 0) == "21" && A.fixed(5.66, 1) == "5.7" && A.fixed(1.0554, 3) == "1.055" &&
              A.fixed(NaN, 1) == "–" && A.fixed(-0.5, 1) == "-0.5"
        # the glass: its polygons are there, and fill
        @test length(A.GLASS_BODY) > 20 && iseven(length(A.GLASS_BODY)) && A.GLASS_HEIGHT > 30
        list = DrawList(4096)
        w = A.glass!(list, 10.0f0, 10.0f0, 120.0f0, A.rgba(200, 120, 20))
        @test w > 80 && list.count > 100
    end

    @testset "the desktop entry runs headless with the CPU backend" begin
        rc = BrewQuiverApp.run(SINGLE; backend = Strata.BACKEND_CPU,
                               args = ["--headless", "--backend=cpu", "--frames=3"])
        @test rc == 0
    end

    @testset "a narrow window: the tabs over the quiver, the inspector on its own tab" begin
        st = A.AppState(SINGLE)
        a = A.snapshot(st; width = 412, height = 915)
        @test st.narrow && st.ntab == 1
        @test a.pixels != A.snapshot(A.AppState(SINGLE); width = 1280, height = 800).pixels[1:length(a.pixels)]
        # each tab renders, with and without a selection
        for tab in 1:5, sel in (false, true)
            st = A.AppState(SINGLE)
            st.ntab = Int32(tab)
            sel && A.select_node!(st, 1)
            fb = A.snapshot(st; width = 412, height = 915)
            @test st.narrow && st.ntab == tab
            @test any(!=(fb.pixels[1]), fb.pixels)
        end
        # switching tabs leaves nothing of the last one behind: a canvas the frame does not lay out keeps
        # the rectangle it had, so the graph must not go on being drawn under the Inspect tab, which takes
        # the whole body (only a window that keeps its context between frames shows this, not a snapshot)
        w1 = Window(A.AppState(SINGLE); w = 412, h = 915)         # the Lots tab, with the quiver under it
        w1.st.ntab = Int32(5); frames!(w1, 3)
        fresh = A.AppState(SINGLE); fresh.ntab = Int32(5)
        w2 = Window(fresh; w = 412, h = 915)                      # the Inspect tab from the first frame
        frames!(w2, 3)
        @test w1.list.count == w2.list.count
        # the Lots tab drops its last three columns, and takes them back in a wide window
        st = A.AppState(SINGLE)
        A.snapshot(st; width = 412, height = 915)
        @test st.narrow && length(st.lots.columns) == 3
        A.snapshot(st; width = 1280, height = 800)
        @test !st.narrow && length(st.lots.columns) == 7
    end
end
