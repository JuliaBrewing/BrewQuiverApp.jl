# What is compiled when the package is: opening a quiver, brewing it, building the view model,
# selecting, editing, undoing, moving, adding and deleting, and drawing frames, on both fixtures
# (their arrows and nodes differ). Without it the first use of each of these costs seconds (the
# first `open_session` alone, nearly ten), and the window freezes on them.

@setup_workload begin
    dir = joinpath(pkgdir(@__MODULE__), "test", "data")
    for name in ("single_batch.quiver.json", "fullers_partigyle.quiver.json")
        fixture = joinpath(dir, name)
        isfile(fixture) || continue
        @compile_workload begin
            st = AppState(fixture)
            # every kind of node and of arrow, so each kind of detail is compiled
            for i in eachindex(st.model.nodes)
                select_node!(st, i)
            end
            for i in eachindex(st.model.arrows)
                select_arrow!(st, i)
            end
            select_node!(st, 0)
            # the edits and their undo
            lot = findfirst(n -> n.kind == KIND_LOT, st.model.nodes)
            if lot !== nothing
                select_node!(st, lot)
                commit_field!(st, :amount, "2")
                commit_field!(st, :amount, "oops")          # a refusal
                change_ingredient!(st, "Maris Otter")
                begin_drag!(st, lot)
                drag_to!(st, lot, 100.0f0, 100.0f0)
                end_drag!(st)
            end
            a = findfirst(x -> x.kind == "MashRest", st.model.arrows)
            if a !== nothing
                select_arrow!(st, a)
                commit_field!(st, :time, "70")
            end
            add_lot!(st, "Cascade")
            connect_nodes!(st, length(st.model.nodes), 1)
            delete_selection!(st)
            delete_selection!(st)
            add_water!(st)
            add_stage!(st)
            arrange!(st)
            while canundo(st.session)
                undo_edit!(st)
            end
            while canredo(st.session)
                redo_edit!(st)
            end
            # the files, the solver, the preferences (in a temporary directory, never the user's)
            mktempdir() do dir
                st.prefs_path = joinpath(dir, "units.toml")
                save_to!(st, joinpath(dir, "q"))
                open_path!(st, joinpath(dir, "q.quiver.json"))
                import_beerjson!(st, joinpath(dir, "..", "nothing.json"))      # a refusal
                new_from_template!(st, "single batch")
                set_prefs!(st, with_unit(st.prefs, :fermentable, UNIT_CHOICES.fermentable[4]))
                load_prefs!(st)
                choose_model!(st, :bitterness, 2)
                undo_edit!(st)
                st.solve_goal = TextBuffer("1.050")
                st.solve_vary = Int32(1)
                run_solve!(st)
                undo_edit!(st)
            end
            # frames: the table, the history, the timeline, the picker and the windows
            snapshot(st; width = 960, height = 600)
            st.tab = Int32(2)
            snapshot(st; width = 960, height = 600)
            st.tab = Int32(3)
            snapshot(st; width = 960, height = 600)
            st.tab = Int32(4)
            snapshot(st; width = 960, height = 600)
            choose_style!(st, "18B")
            snapshot(st; width = 960, height = 600)
            open_style_chooser!(st)
            snapshot(st; width = 960, height = 600)
            st.style_open = false
            choose_style!(st, "")
            st.tab = Int32(1)
            open_picker!(st, false)
            snapshot(st; width = 960, height = 600)
            st.picker_open = false
            for w in (:solve_open, :prefs_open, :help_open)
                setproperty!(st, w, true)
                snapshot(st; width = 960, height = 600)
                setproperty!(st, w, false)
            end
            st.confirm_action = :new
            snapshot(st; width = 960, height = 600)
            st.confirm_action = :none
        end
    end
end
