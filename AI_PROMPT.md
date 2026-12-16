# Paste-ready prompt for another AI assistant

Attach `WiseGuys_source.zip` (from the handoff folder) and paste everything below the line.

---

You're joining an indie game project as a senior game developer. The attached zip is the full source of
**Wise Guys**, an original 1970s Brooklyn crime game for Windows, built in **Godot 4.3 (GDScript)**.

Start by reading `HANDOFF.md` (architecture, file map, build and test commands, roadmap, known bugs),
then `DESIGN.md` (story, cast, meters, six endings) and `PLAYER_GUIDE.md` (controls and player-facing rules).

Ground rules from the owner, Scott (please follow them exactly):
1. Everything stays original. No film or TV characters, names, plot beats or famous quotes, and no real people.
2. Dialogue swears for real. No censoring.
3. Keep the timeline: the Global Express airport heist is 1978 and is a flash-forward; Act I (1967-68)
   never mentions the airport.
4. The burlesque ending is a Quantum-Leap-style "oh boy" twist and must not mock trans people.
5. 1970s cops: no belt radios. Civilians use payphones; cops radio from their cars.
6. Keep the code style: preload() constants instead of class_name, and `var x = ...` (not `:=`) for
   min/abs/dictionary values, since Godot 4.3 can't infer those types.
7. Any change to a spoken line needs its voice clip regenerated (`tools/gen_vo.py`), because clips are
   keyed by the MD5 of the text.

How to verify your changes: open the project in Godot 4.3 and run both headless autotests:
`godot --headless -- --freeroam --autotest` and `godot --headless -- --heist --autotest`.
Each must end with `AUTOTEST: done` and print no `SCRIPT ERROR` lines.

What I'd like from you now: [WRITE YOUR ASK HERE, for example "review the code and list the five
biggest problems", "build the manual save system from the roadmap", or "write Act II mission 1"].

When you change code, give me complete replacement functions or files (not fragments), say which file
each goes in, and explain how you tested it.
