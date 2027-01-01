# Changelog

## 0.0.2

A new layout for the window, so that more of the quiver is on screen and what you need is where you look.

- **The lots have a tab of their own**, the first one, with the columns that suit an ingredient: its type
  (fermentable, hop, culture, agent, water), its amount in the unit of its role, what it feeds, and **what it
  gives to the beer** — its share of the colour, of the gravity and of the bitterness, with the points and the
  IBU it carries. A cell is blank where the measure does not apply: a malt adds no bitterness, a hop no gravity.
- **The quiver is under the tabs**, not beside them, and the boundary between the two is dragged where you want
  it. Each tab remembers where you left it, and the tab shows five lots or vessels before it scrolls.
- **A glass and five dials** stand beside the tabs: the beer as it would look, and OG, FG and ABV over the
  bitterness and the colour, against a BJCP style. They are there from the start — with no style chosen, the
  closest to your beer is shown and marked as a guess, and nothing is written to the file until you choose one.
- **The glass is about a compartment, not about the selection.** It opens on the last one that holds a liquid and
  follows you when you select another, so looking at a lot does not empty it. Its own selector lists the
  compartments that hold a liquid. A vessel in the middle of the brew answers honestly: the kettle has not
  fermented, so its ABV reads zero and the dial says so.
- **The inspector runs along the foot of the window**: what a lot holds, drawn — grains in the colour of the
  malt, a pile for a sugar or a salt, cones for a whole hop and pellets for pellets, cells for a liquid
  culture, berries for a fruit, droplets for a liquor, an acid or a syrup — then its name and the fields you
  type in, then its results, its arrows and its contents, each in a column of its own.
- **The colour is read in EBC**, not in SRM. The preferences still offer SRM and degrees Lovibond.
- **The first line of the window** has the brew, its author and its date, each beside its name — still empty,
  because a `.quiver.json` has nowhere to keep them — and the **logo** of BrewQuiver, with the version, stands
  beside the first three rows.
- **Add a stage** joins Add lot, Delete and Arrange in the toolbar; Save, Undo and Redo leave it, as they are
  already File → Save and Edit → Undo and Edit → Redo.
- The name of a lot's ingredient is no longer written over its title in the inspector when it is a long one.
- The toolbar says **unsaved quiver** for a quiver that has no file — one started from a template, and every
  quiver in the browser — where it used to say *no quiver open* beside an open one.
- **A dark theme and a light one**, of roasted and of pale malt, with the green of hops. The sun, or the moon, on
  the menu bar goes from one to the other, and so do the View menu and the preferences. The choice is not kept
  yet: the application starts in the dark one.
- **On a phone** the window now shows the tabs and the quiver together instead of one panel at a time, the glass
  and the dials have a tab of their own, and the dials wrap instead of being squeezed into a row of five. The
  status bar is no longer cut off at the right edge.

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
