# Wise Guys (prototype v0.5)

An original 1970s Brooklyn crime saga for Windows, built in **Godot 4.3**. The world is built in code with
generated brick, brownstone, limestone and asphalt textures. People are built on the free CC0 MakeHuman base body,
with procedurally made clothes and hair. Music is original and synthesized;
voices are placeholder text-to-speech (Kokoro, an open-source offline voice model) until real actors record them.
See `DESIGN.md` for the full game design, and `HANDOFF.md` for the code tour, tests and build steps (for reviewers).

## Run it

**Easiest:** double-click `WiseGuys.exe` (if it's in this folder).

**From source:**
1. Download Godot 4.3 for Windows (standard, not .NET): https://godotengine.org/download/archive/4.3-stable/
2. Unzip it, run the Godot `.exe`, click **Import**, and pick this folder's `project.godot`.
3. Press **F5** (or the play button in the top right).

The first launch takes a few seconds while it bakes navigation and synthesizes the radio stations.

## Controls

| Action | Key |
|---|---|
| Move / sprint / jump | WASD, Shift, Space |
| Look | Mouse |
| Aim / shoot / reload | Right mouse, left mouse, R |
| Switch weapon / holster | 1-4 or mouse wheel, Q |
| Talk, buy, use | E |
| Get in or out of a car | F |
| Pick up / dump a body | G |
| Ledger (money and meters) | Tab |
| Switch crew member (Brooklyn only) | 7 Johnny, 8 Bobby, 9 Frankie |
| Car: drive, handbrake, horn | WASD, Space, H |
| Car radio: tune, on/off | Z / X or mouse wheel, C |
| First-person view on foot or behind the wheel | V |
| Pick a mood in a conversation | 1-4 or click |
| Skip a line or a cutscene shot | Space or Enter |
| Pause menu: map, controls, settings, hints | Esc |
| Full map | M |
| Hint (costs 1 Respect, press twice to confirm) | H |

**Vibe dialogue:** when a conversation gives you choices, press 1-4 or click a mood.
Wrong vibe gets you shut down and the conversation restarts with that option greyed out.
Some vibes get you killed.

**Robbing a store:** aim a gun at the clerk and hold it there until he empties the register.
He'll call the cops from the shop phone after you leave, unless you stop him.

## 1970s cop rules

- Nobody has a radio on his belt. Civilians run to a **payphone** (or the shop phone) to report.
  Beat cops run back to their **patrol car** to radio it in. Stop them first and nothing reaches dispatch.
- A loud gun is heard for about 75 m. The **suppressed .22** (back room of the Evergreen Lounge, $400) is heard at about 7 m.
- Bodies get found. Carry them (G) to a **dumpster**, a **car trunk** (then the crusher at Kowal Bros.), or the **river** on Shore Rd.
- Cops head for the **last reported location**, not to you. Break line of sight and leave the area to cool off.
- At 1-2 flames cops try to arrest you (stand still too long and you're BUSTED). At 3+ they shoot. The red circle on the map is where they're searching.

## New in v0.5
- **Conversations are filmed like an interactive movie.** At every decision the camera goes first person: the
  person you're talking to looks straight at you, framed head-and-shoulders, with a slow push-in, a key and rim
  light on their face, a film grade and grain, and subtitles down in the letterbox. A name card says who they are.
- **When your guy talks, it cuts to him.** Your own lines play as a reverse over-the-shoulder shot.
- **Scenes without choices play as cinematic cutscenes** (over-the-shoulders, close-ups and two-shots that keep to
  one side of the line). One-liners from people you walk up to now play as short scenes too.
- **Deeper conversation trees** with "Ask About" topics you can work through before you commit: Rocco (Frankie,
  Big Carm, Kearney, Donna), Dutch (the back booth, Bobby, the register), Bobby (Sal, the trucks), Uncle Sal (why
  you, who had the route before), Big Carm (who your people are), Donna (her night shifts), Walt (the floor).
  Each mood shows a one-line hint of the attitude, and the person reacts ("Sal liked that").
- **First person, anywhere.** V switches to first person on foot (your .38 in your hand) and in any car (you sit
  behind the wheel with a dashboard, lit gauges, chrome and a bench seat; move the mouse to glance around).
- **The Global Express terminal was rebuilt**: corrugated shed with dock doors and sodium lights, steel trusses and
  fluorescent rows, pallet racks loaded with stenciled freight, the supervisor's glass office, and a chain-link
  valuables cage.
- Tester fixes: the money display was off-screen, objective text now sits on a dark backing, the HUD hides during
  scenes, subtitles clear on BUSTED/WHACKED, the title screen is centered, manhole steam is soft instead of
  ghostly squares, the objective beam fades when you're close, street trees are leafier.

## New in v0.4

- **1970s wardrobe.** Men now wear real modeled clothes: sport coats and suits with wide lapels, big open
  disco-era shirt collars worn over the jacket, leather car coats, belted flared trousers, and short 70s haircuts.
- **The crew look the part.** Johnny: lean kid in a camel sport coat and open collar. Bobby: solid, greying,
  navy suit and tie. Frankie: short, black leather coat, maroon shirt, curls and a mustache.
- **More Brooklyn.** Brick row houses with full-height bay windows, aluminum awnings and stoops; frame houses
  with siding, gable roofs and porches; dozens of shop signs (bakery, pork store, OTB, funeral home, social club...),
  neon, roll-down gates with graffiti, faded painted ads on side walls, TV antennas and chimneys on every roof,
  cars parked along every curb, garbage at the curb. New sky with clouds and stars.
- **Radio.** Every station is now a live broadcast on a running clock: tune away and come back and the song has
  kept playing. Three or four original songs per station with DJ breaks, a voiced call-in show, and a new
  station: **Twang Country 99.1** (honky-tonk).
- **Score.** Orchestral fight music kicks in during gunfights and a chase cue when the cops are after you.
- **Fixed:** standing in Rocco's and picking up 2 flames. The click that grabbed the mouse back was also throwing
  a punch at whoever stood in front of you. Shopkeepers now also forgive one accidental shove.

## New in v0.3

- **Real people.** Every character is rebuilt on a proper human body with a skeleton: five body types,
  tailored jackets, shirts and ties, hair styles, eyes, stubble, and real walking, aiming and talking animation.
  Johnny now looks like Johnny.
- **New York accents.** Every voice line is regenerated with a Brooklyn accent pass (dropped R's,
  "cawfee" vowels, "-in'" endings, "dese and dose", "gonna/wanna"), stronger for Frankie and the street guys.
- **Bigger 1970s Brooklyn.** The map is about twice as big: brownstone rows with stoops, tenements with
  fire escapes and cornices, storefront rows with awnings on Bayview Ave, Marlowe St and Corwin St,
  and the Pier 9 freight terminal on the waterfront. Windows have real rooms behind them that light up at night.
- **Act I: Rising (1967-68).** Three early-days jobs, one for each of the crew, after the first night:
  *The Numbers* (Johnny), *Off the Back of a Truck* (Bobby, press 8) and *Sore Loser* (Frankie, press 9).
- **Timeline fixed.** The Global Express job stays a flash-forward. In 1967 nobody's talking about airports.

## New in v0.2

- On-screen radar minimap (bottom left) and a full map (M), with shop icons, cops and the search area.
- Pause menu (Esc) with controls, settings (auto-aim, mouse sensitivity, invert Y, field of view,
  volumes, subtitles, lighting quality) and hints. Settings save automatically.
- New shoulder camera, crosshair, recoil and optional auto-aim that locks onto the nearest threat.
- Heat is shown as flames. Flames blink when the cops have lost sight of you.
- Hints: each one costs 1 Respect, and the game tells you so before you take it.
- Voice-over on every conversation and cutscene line (placeholder TTS).
- Original orchestral act-opening theme, plus music inside the Lounge (swing), Rocco's (tarantella)
  and Goldstar (soft piano).
- Better looking world: rounded characters with faces, car chrome and whitewalls, fire escapes,
  water towers, street trees, manhole steam, damp streets and haze at night.
- Fixes: invisible walls at the edge of the map (no more falling off), clicks that close a
  conversation no longer fire your gun, shop doors are now visible open doorways with OPEN signs,
  and Johnny's front door works.

## What's in this build

1. **Cold open: the Global Express Heist** (Queens International Airport, Dec 1978) as Bobby.
2. **"Eleven years earlier":** Crescent Avenue, Brooklyn, 1967. Free roam as Johnny "Boy" Taylor,
   with Bobby at the Evergreen Lounge and Frankie at Rocco's Pizzeria.
3. Enterable Evergreen Lounge (Christmas lights all year), Rocco's Pizzeria, Goldstar Jewelers.
4. Donna, the pie, and the 8 PM curfew. Big Carm in the back booth (careful).
5. Dirty and clean money, laundering through Dutch at the bar.
6. Six radio stations on a real dial with static between them.

## Project layout

```
project.godot          Godot project (main scene: scenes/main.tscn)
scripts/game.gd        global state: money, meters, weapons, input map
scripts/main.gd        boots everything, cars in/out, death and arrest
scripts/world.gd       builds the map, shops, airport, road graph
scripts/player.gd      playable crew member
scripts/npc.gd         civilians, clerks, cops, guards, crew AI
scripts/car.gd         cars, police cars, AI driving
scripts/police.gd      heat, dispatch, cooling off
scripts/radio.gd       dial radio and music synthesizer
scripts/dialogue.gd    vibe-based conversations
scripts/cutscene.gd    camera shots, letterbox, subtitles
scripts/heist.gd       Global Express heist mission
scripts/freeroam.gd    Brooklyn 1967 chapter
scripts/act1.gd        Act I jobs: The Numbers, Off the Back of a Truck, Sore Loser
scripts/humanoid.gd    character bodies, clothes and procedural animation
models/chars/          generated character bodies (from the CC0 MakeHuman base mesh)
textures/              generated tileable building and street textures
scripts/hud.gd         all UI
```

Developer flags (after `--` on the command line): `--heist`, `--freeroam`, `--autotest`.

## Credits

Character base mesh, skeleton and skin weights: MakeHuman base model, released CC0 by the MakeHuman community.
Voices: Kokoro TTS (Apache 2.0), with a custom New York accent pass. All music (including the radio songs), story and characters are original.
