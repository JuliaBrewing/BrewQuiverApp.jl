# Changelog

## 0.0.2

A new layout for the window, so that more of the quiver is on screen and what you need is where you look.

- **The lots have a tab of their own**, the first one, with the columns that suit an ingredient: its type
  (fermentable, hop, culture, agent, water), its amount in the unit of its role, and what it feeds. Columns for the
  contributions to the colour and to the gravity of the beer are there and empty, waiting on BrewQuiver.
- **The quiver is under the tabs**, not beside them, and the boundary between the two is dragged where you want it.
  Each tab remembers where you left it.
- **One inspector at the foot of the window**, always there: the glass and the five dials on the left, and on the
  right what used to be the inspector column — the results of the selection, its arrows, its contents, its
  warnings, and the fields you type in.
- **The inspector takes any node, not only the beer.** A selector picks a mash tun, a kettle, a fermentor, the
  bottles, any other stage, or a lot, and so does selecting one in the graph or in a table. A vessel in the middle
  of the brew answers honestly: the kettle has not fermented, so its ABV reads zero and the dial says so.
- **The dials are there from the start.** With no style chosen, the closest to your beer is shown and marked as a
  guess; nothing is written to the file until you choose one.
- **What does not apply is left blank, never zeroed.** A lot of malt or of hops draws the glass empty and all five
  dials blank, and says there is nothing to compare.
- **The logo** of BrewQuiver, with the version, in the corner of the window; and the brew, its author and its date
  on the first line, still empty because a `.quiver.json` has nowhere to keep them.
- **A dark theme and a light one**, of roasted and of pale malt, with the green of hops. The sun, or the moon, on the
  menu bar goes from one to the other, and so do the View menu and the preferences. The choice is not kept yet: the
  application starts in the dark one.
- Save, Undo and Redo leave the toolbar: they are File → Save and Edit → Undo and Edit → Redo.
- **On a phone** the window now shows the tabs and the quiver together instead of one panel at a time, the
  inspector has a tab of its own, and the dials wrap instead of being squeezed into a row of five. The status bar
  is no longer cut off at the right edge.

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
