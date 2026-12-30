# Changelog

## 0.0.1

The first version: a graphical interface for [BrewQuiver.jl](https://github.com/JuliaBrewing/BrewQuiver.jl), as a
desktop application and as a static web version that runs in the browser, with no server.

- **Quivers.** Open a `.quiver.json` file (or start from a template), see it as a graph of the lots, vessels and
  steps, and as a table of the vessels with the results of the brew: volume, gravity, ABV, IBU, color, temperature
  and pH.
- **Editing.** Add, change, connect and remove lots and steps; edit amounts, temperatures and times in the units
  of your choice; undo and redo, with a history of the changes. Save the quiver (on the desktop, to the file; in
  the browser, as a download).
- **Recipes.** Import a BeerJSON recipe; when the document has several, choose which one.
- **Solver.** Ask for a target (original gravity, bitterness, ...) and let the solver find the amounts that reach it.
- **Timeline.** The schedule of a brew day.
- **Style.** Compare the beer with a BJCP style, with dials for OG, FG, ABV, bitterness and color.
- **Preferences.** The units shown and typed (kept in a file on the desktop, in the browser's storage on the web)
  and the models of the brew.
- **On a phone** the web version shows one panel at a time, with tabs, and works by touch.

What the web version does not have: the ingredient library for an imported recipe, the warnings of an import, and
the file dialogs of the operating system (the browser's own are used).
