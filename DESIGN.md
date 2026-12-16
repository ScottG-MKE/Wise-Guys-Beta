# WISE GUYS — Game Design Document (v0.6)

*Original 1970s New York crime saga for Windows PC. Built in Godot 4.3. Visual target: Uncharted-style cinematic third person.*

*Last updated: December 16, 2026 (v0.6 in progress). Creative director: Scott. This document is the source of truth for story, systems and interface; `HANDOFF.md` covers the code.*

> Tone reference: the mob-film genre and story-driven crime games (open city, cops, a crew, a fall from grace).
> Everything here is original: our own characters, names, plot, dialogue, businesses, cars, guns and music.
> No real people, no real companies, no licensed songs.

---

## 1. The pitch

Brooklyn, 1967 to 1980. Three guys from the same block climb a crew run by an old-school capo, pull the biggest cash robbery in American history at a Queens cargo terminal, and then watch it eat them alive. You switch between them for the main story. Between missions you run your own life: rackets, side hustles, money to clean, a wife who wants you home for dinner, a girlfriend who wants a fur coat, a capo who wants his envelope, and a detective who wants you on a wire.

Every conversation is played by **vibe, not wording**: at each decision you get four moods to choose from. Every choice nudges your meters (Respect, Family, Crew Trust, Ego, Heat/Fed), and you see it happen. Those meters decide which of **six endings** you get.

**Cold open:** the game starts at the end. December 1978, the *Global Express heist*. Smash cut after the getaway to *"Eleven years earlier..."*, then Johnny's narration over the old neighborhood (section 4).

**Content rules (Scott):** everything original (no film or TV characters, names, plot beats or famous lines; no real people). Dialogue swears for real, never censored. The burlesque ending never mocks trans people.

---

## 2. The crew (playable)

### Johnny "Boy" Taylor (main lead)
- **Who:** Irish father (a city bus driver who drank), Neapolitan mother who sewed wedding dresses out of the front room. Grew up on Crescent Avenue, Brooklyn (fictional). Got the nickname at 14 running numbers slips for the neighborhood bookie because "Johnny Boy's too young to arrest."
- **Personality:** charming, quick, a born salesman. Loves the life more than the money. Can't say no to anybody, which is the problem.
- **Ceiling:** because of his Irish surname he can never be *made*. He knows it. It eats at him.
- **Gameplay role:** the social character. Best at dialogue, deals, dating, fencing, laundering. Unlocks the business fronts.
- **Home life:** married to **Donna** (a nurse from Bay Ridge, sharp, nobody's fool). Has a girlfriend, **Gina Russo**, a cocktail waitress with Manhattan taste.

### Bobby McCormick (the planner)
- **Who:** older, Irish, Hell's Kitchen orphan raised in a Catholic boys' home. Did a nickel in Dannemora before he was 25. Truck hijacker turned planner. Generous tipper, never sits with his back to the door.
- **Personality:** warm on the surface, cold underneath. Thinks three moves ahead. Will smile at you the day he decides you're a liability.
- **Gameplay role:** the heist character. Planning boards, crew selection, casing jobs, truck hijacks, getaway routes. Best driver.
- **Arc:** after the Global Express score, Bobby's paranoia drives the back half of the story. Whether he trusts Johnny is the game's central tension.

### Frankie Vinchenzo (the enforcer)
- **Who:** Sicilian family from Gravesend. Short, loud, funny, and genuinely dangerous. Wants to be made more than anything in the world. His mother still makes him Sunday gravy.
- **Personality:** a comedian with a hair trigger. Loyal to a fault until he feels disrespected. Frankie takes everything as a test of his manhood, keeps a running scorebook of every slight in a little green notebook, and tells long stories that end in violence.
- **Gameplay role:** the combat character. Collections, shakedowns, bar fights, gunfights. Highest health and weapon handling, worst with cops (his heat rises faster).
- **Arc:** a running clash with a made guy from a rival crew. Whether Frankie gets made, gets clipped, or gets talked down depends on the player.

### Switching
- Story missions are assigned to a character. In free roam, switch any time with **7 Johnny, 8 Bobby, 9 Frankie** (Scott rejected F1-F3), and the camera flies to where that guy is.
- One shared save, one shared world. Money is per-character, dirty and clean tracked separately.

---

## 3. Supporting cast

All originals. Names marked *(proposed)* are placeholders Scott can rename.

| Character | Who they are | Story / side-mission line |
|---|---|---|
| **Sal "Uncle Sally" Carbone** | The capo. Slow-moving, soft-spoken, holds court at a sidewalk table outside Carbone Florist on Pike Ave. Hates drugs, loves tomatoes. | Envelopes and "favors." Late payments cost Respect. The drug subplot is about hiding a side business from him. |
| **Carmine "Big Carm" Russo** | A made guy home from Dannemora, holds the back booth at the Evergreen. Needles Frankie every time they meet. | A tense escalation chain across Acts I and II. Defuse it with dialogue, or it ends in a body that can bring the whole story down. |
| **Sonny** *(surname TBD)* | A mission character, a charming hustler who attaches himself to the crew in Act II. | Branches on your choices: you find out who he really is, he whacks you, or he gets the Feds on you early. Getting caught dealing blow by Sonny is one road to the burlesque ending. |
| **Dom Ferrante** *(proposed)* | Boss of a North Jersey crew who runs a truck stop and freight depot off the turnpike. Old-school, polite, terrifying. | The Jersey runs. Later, a side mission where you can ask him to make a hit for you, with Pine Barrens body disposal. |
| **Uncle Aldo Pescatore** *(proposed)* | The family's uncle figure in Miami: beach-strip hotels, boats, a smile you can't read. Nobody fully trusts him. | The Miami arc. A later decision: whack him or not. If he gets you first, his name is in your death scene. |
| **The Tramonte crew** *(proposed)* | A rival Bensonhurst crew, led by Vincent "Vinnie Socks" Tramonte, moving in on Uncle Sal's rackets. | Act II rival-crew war: sabotage, sit-downs, and a choice between peace and blood. |
| **Dutch** | Bartender at the Evergreen Lounge. | Sells guns from the back room (Quiet .22 $400, Sawed-off $600, Tommy Gun $2,500); knows everything about everyone. |
| **Rocco** | Owns Rocco's Pizzeria. Neighborhood gossip. | Rumors and side-job leads. |
| **Lenny Bellafiore** | Owner of the Manhattan supper club *The Silver Slipper*. Gambling problem, in deep to the crew. | Skim the place dry and torch it, or get Lenny clean and keep a legit club as your best laundering front. |
| **Murray Feld** | Carpet and furniture store owner in Canarsie, talks too much. Fronted seed money for the heist and wants it back loudly. | Keep him quiet: pay him, scare him, or worse. Wrong choice feeds the Feds. |
| **Nicky "Two-Times" Lombardo** | Says everything twice. The crew's best wheelman. | Getaway driving challenges. Later: do you warn him Bobby is cleaning house? |
| **Walt** | Night supervisor at the Global Express terminal, gambling debts. | The heist's inside man (Act III build-up). |
| **Det. Ray Kowalski** | Brooklyn narcotics detective, patient, takes no bribes. | Tails you in free roam later in the story. |
| **AUSA Ellen Marsh** | Federal prosecutor. | Interrogation scenes that drive the WITSEC endings. |
| **Donna Taylor** | Johnny's wife, a nurse from Bay Ridge. | Home life (section 8). |
| **Gina Russo** | Johnny's girlfriend, a cocktail waitress. | Dating and spoiling (section 8). |

---

## 4. Story outline

### Prologue: The Global Express Heist (December 11, 1978, cold open)
Playable as **Bobby**, Uncharted-style dramatic opener that doubles as the tutorial (section 11). Pre-dawn, Queens International Airport cargo terminal, Building 261. Walk in through the open door, talk the night supervisor Walt into opening the cage (vibe dialogue that can go wrong), grab the take ($5.8 million in cash, gold and stones), fight Port Authority guards back to the van, lose the cops, and crush the van at Kowal Bros. Auto Salvage. Bobby's V.O.: money like that doesn't make you rich, it makes you nervous. *"Eleven years earlier..."*

### Opening narration (Scott's monologue, Johnny V.O.)
Plays right after the flash-forward, over the East River skyline, Uncle Sal's table, the Evergreen Lounge and the El, before the "Crescent Avenue, Brooklyn, September 1967" title:

> Ever since I was a boy, ever since I watched my pops lose everything, I knew I could never be an ordinary schmuck.
> Guys like Uncle Sal and Big Carm? No one took shit from them. People listened when they talked. They paid their cut, and they knew they had protection.
> It was a symbiotic relationship. And everything was good... until we got greedy.
> One thing about us wise guys: we make a big score, we don't trust no one with the cut, or with what we know.
> If I had to do it all over again, knowing the consequences... would I? No doubt.
> But you keep your friends close, you keep your enemies closer, and you never mix the two.
> Such is the life of a wise guy.

### Act I: Rising (1967 to 1968) — playable now
Johnny's early twenties. Tutorial-paced; introduces the neighborhood, dirty vs clean money, cops, the crew switch and home life.

**Timeline rule:** nobody says "airport" or "Global Express" in Act I. The build-up is gradual: the crew has to be built first.

1. **Tonight** (Johnny, September 1967). Pick up a pie at Rocco's and get home to Donna by 8 PM; meet Bobby at the Evergreen; meet Frankie at Rocco's; optional gift from Goldstar Jewelers (buy it or don't pay for it).
2. **The Numbers** (Johnny, October 1967). Uncle Sal's table. Collect policy slips from Mrs. Tedesco's candy store, Augie's barbershop and Mickey's newsstand. Mickey is $40 short.
3. **Off the Back of a Truck** (Bobby, April 1968). Tail a tobacco van from Pier 9 to the Bayview Diner, deal with the driver, sell the load to Stosh at Kowal Bros.
4. **Sore Loser** (Frankie, August 1968). Eddie Fusco skips out on an $800 card debt at the Evergreen. Chase him down and decide how Frankie collects.

End of Act I: "Three guys from Crescent Avenue just became a crew." The player chooses to keep the how-to tips or turn them off.

### Act II: Living (1969 to 1972) — next to build (v0.6)
The good years, and the first cracks.
- **The crew rises under Uncle Sal.** Bigger jobs, the first business front, the envelope gets heavier.
- **Big Carm** is home and hungry; his feud with Frankie boils.
- **A rival crew** (the Tramontes) moves on Sal's rackets: sabotage, a sit-down, then peace or war.
- **Jersey runs:** hijacked cigarette and liquor loads over the bridges to Dom Ferrante's depot.
- **Sonny** enters as a mission character and the branches start (who he really is, whether he turns on you, whether he brings the Feds early).
- **Harbor and warehouse side jobs** with an Uncharted-style crew, rising in difficulty each time. (Side-mission crews are not hireable; they belong to the job.)
- First seeds of the airport: a cargo job and Walt's gambling debt, late in the act.

### Act III: The Score (1973 to 1978)
The Miami arc (fly down; Uncle Aldo; the strip and the beach; speedboat runs for loads). Planning the Global Express job as Bobby: casing the terminal, recruiting Walt, picking the crew. Then the night of the heist from the other side.

### Act IV: The Fall (1979 to 1980)
The money makes everyone crazy. Bobby starts cleaning house. Johnny is side-dealing what the capo forbade. Kowalski closes in. Every choice from the whole game cashes out here.

---

## 5. Meters

Shown in the ledger (Tab) and explained in Esc > The Story. Every change pops up on screen ("RESPECT -2 ... earn it back"), so the player always knows what a choice cost. Losing points never forces a restart.

| Meter | Goes up when | Goes down when |
|---|---|---|
| **Respect** | Jobs done right, standing up for yourself the right way | Asking for hints (1 point, 2 in OG mode), snitching, getting caught dealing, disrespecting the wrong guy |
| **Money** (dirty / clean, per character) | Jobs, scores, fronts | Buying, bribes, getting busted (cops take your dirty cash) |
| **Family** (Donna) | Home on time, honesty, gifts | Lies, missed dinners, getting caught with Gina |
| **Crew Trust** | Loyalty, fair cuts, keeping your mouth shut | Skimming, freelancing, talking |
| **Ego** | Flash, robberies, showing off | Humility, laying low |
| **Heat / Fed pressure** | Reported crimes, killing cops, big visible dirty spending | Time, laying low, clean living |
| **Gina** (affection) | Dates, gifts, the apartment | Neglect |

---

## 6. Endings

Six endings, developed over time; v0.6 adds playable test versions of three (marked ✱).

| Ending | How you get it | Final scene |
|---|---|---|
| **The Schoolteacher** ✱ (best) | Flip at the right time, keep Donna and the kids, testify clean. | WITSEC, a small desert town. Johnny, in a cardigan, teaching sophomore English. A kid asks "Have you ever met a real gangster?" He grins: "Read the chapter." |
| **Oh Boy** ✱ (comedy) | Lose your family's respect: snitching, getting caught dealing blow by Sonny, or letting Respect fall too low, then blow your WITSEC cover. The Marshals get creative. | A Quantum-Leap-style twist. Backstage at a burlesque club in Reno: eyeliner, sequins. He checks the mirror: "Oh boy." The curtain opens and he absolutely kills it. The joke is on Johnny's ego, never on the performers, the audience, or trans people. |
| **Locked Up** | Get convicted. | A twenty-year bid; gray-haired Johnny running the prison library's book-and-cigarette exchange. |
| **Blaze of Glory** | Refuse to flip, Ego and Heat maxed. | Last stand in the Evergreen Lounge, Christmas lights blinking through the gunsmoke. |
| **Get Your Shine Box** | Burn Crew Trust and fail to earn Frankie's or the capo's respect. | Demoted to errand boy, shining shoes at the social club while they laugh at your old jokes. |
| **The Ride** ✱ (clipped) | The crew decides you're a liability before you can act. | A friendly car ride across the bridge to Jersey "to see a guy." The radio's playing. Fade to black. |

---

## 7. Dialogue, cutscenes and death

**Vibe dialogue (Tex-Murphy / Pandora-Directive style, original look).**
- Every decision offers **four moods** (e.g. Charming, Wiseguy, Respectful, Lie, Threaten, Crack a Joke, Play Dumb, Come Clean, Walk Away). The character then says what that mood means in the moment.
- Each mood shows a short hint of what it risks. Some moods only appear if you've done something (found a ledger, know a secret).
- Results: **continue** (meters shift), **rebuttal** (shut down, that mood greys out), or **fatal** (whacked or busted).
- "Once" topics let you ask around for gossip before you commit.

**Filming.** Decisions play in **first person**: the other character looks straight into the lens, head-and-shoulders, with a slow push-in and key/rim lights. Your own lines cut to an over-the-shoulder reverse. Conversations with no choices play as **cinematic cutscenes** (two-shots, close-ups, sit-down table scenes), with name cards and letterbox. One-line barks on the street also cut to a quick close-up.

**Saving (v0.6).** Manual save points, not checkpoints. The game prompts you to save before risky decisions and battles (and you can save from the menu when not in danger). Several slots.

**Death scenes (v0.6).** When you die, a Tex-Murphy-style death monologue plays before you return to your last save. Example: *"There's a light in the sky... I guess Uncle Aldo had it out for me. Ain't no one you could trust."* Each death scene names whoever did it.

---

## 8. Home life

- **Donna (Family):** wants Johnny home for dinner by 8, money for bills, a gift when he's in trouble, and honesty. Chores show up as tasks (pick up a pie from Rocco's). At rock bottom she can talk to Kowalski.
- **Gina (Affection):** wants dinners out, jewelry, the apartment you pay for. Neglect her and she shows up at Donna's door.
- **Wardrobe, barber, food** are legit purchases and need **clean** money.

---

## 9. Money and business fronts

- Money is easy to get; **clean** money is what matters. Crime pays **dirty** cash, which buys guns, bribes and street stuff. Legit purchases (clothes, food, jewelry, a car on the books) need clean money.
- **Wash it** through fronts: the Evergreen Lounge, a pizzeria, a car wash, a nightclub, a cab company, a construction outfit. Each front has a daily capacity and a cut.
- Big visible dirty spending raises Fed pressure. The capo takes his envelope every week.
- Later: recruit extra crew for money (a separate feature from side-job crews).

---

## 10. Police and heat (1970s rules)

The big idea: **no cop has a radio on his belt**. Radios live in the patrol cars; civilians call it in from payphones.

- **Witnesses** run to the nearest payphone or shop phone; a beat cop must get back to his car. Stop them first and nothing goes out on the air.
- **Noise:** a loud gun is heard for about 75 m; the suppressed .22 about 7 m. Stealth kills raise no heat.
- **Bodies:** only **street** kills need disposal (dumpster, car trunk then the crusher, the river; later the wood chipper and the Pine Barrens). Bodies from a job don't.
- **Fair fights aren't crimes:** roughing up a guy who's already swinging at you, or a mission heavy, isn't phoned in.
- **Heat (1 to 5 flames):** units go to the **last reported location**, not to you. Break line of sight and leave the area to cool off. 1-2 flames: they try to arrest you. 3+: they shoot.
- Killing a cop always raises Fed pressure.
- **Robbing a store:** aim at the clerk until he empties the till. He calls it in after you leave unless you stop him.

---

## 11. Interface, controls and tutorial

**Camera.** Uncharted-style close over-the-shoulder by default (drifts back behind you while you run, tighter when aiming); "Classic wide camera" in Settings. **T** (or middle mouse) swings the camera onto the nearest threat, else the mission target. **V** toggles first person on foot and behind the wheel (with a full period dashboard).

| Action | Key |
|---|---|
| Move / run / jump | WASD, Shift, Space |
| Aim / shoot / reload | Right mouse, left mouse, R |
| Switch weapon / holster | 1-4 or wheel, Q |
| Talk, buy, use, pick up | E |
| Car in/out | F |
| Carry a body | G |
| Center on target | T or middle mouse |
| First person | V |
| Ledger | Tab |
| Crew switch | 7 / 8 / 9 |
| Car: drive, handbrake, horn | WASD, Space, H |
| Radio: tune, on/off | Z / X or wheel, C |
| Pick a mood | 1-4 or click |
| Skip a line or shot | Space or Enter |
| Menu, map, hint | Esc, M, H (costs Respect, press twice) |

**HUD.** Objective panel with a light beam marking the next stop, minimap, money (dirty and clean), heat flames, clock and year, weapon, radio dial in cars. Big center notices for meter changes.

**Menu (Esc).** Resume, Map, Controls, **The Story** (synopsis, how choices and meters work, the six endings, difficulty), Settings, Hint, Restart, Quit.

**Settings.** OG Gangster mode (hard: no aim help, deadlier enemies, hints cost 2 Respect), Auto-aim, Driving assist, Classic wide camera, How-to tips, mouse sensitivity and invert, FOV, subtitles, lighting quality, volumes.

**Tutorial (v0.6).** Built into the play, not a separate level. The heist opener teaches moving, the map, doors and people, the mood menu, grabbing loot, shooting and cover, driving and losing the cops. Act I adds the ledger, crew switching, the radio, first person, heat, bodies, dirty vs clean money and hints. A small how-to card appears the first time each thing comes up, never during conversations or cutscenes. After Act I: "Keep the tips coming" or "I got it."

**No cheap failures.** Nothing falls off the map (invisible edge walls plus a safety net that puts anything that falls back on the nearest sidewalk), and no stars for things nobody saw or would report.

---

## 12. Weapons

| Weapon | Notes |
|---|---|
| .38 Snubnose | 6 shots, loud. Starting gun. |
| .22 Target Pistol, suppressed | Back room of the Evergreen, $400. The stealth gun. |
| .45 Service Automatic | 7 rounds, hard hitting. |
| Sawed-off double barrel | Back room, $600. Devastating up close. |
| Pump shotgun | Police and guards. |
| Tommy Gun (50-round drum) | Back room, $2,500. The power weapon. |
| Later | Pocket knife and other stealth weapons, each with disposal options (wood chipper, Pine Barrens grave). |

## 13. Vehicles

Fictional 1960s/70s makes: **Dorado Brougham**, **Lancaster Continental**, **Comet Sabre**, **Starliner 500**, **Marquis Taxi**, **Paragon Fury** (NYPD radio car), **Hauler Box Van**. Later: speedboats (Miami), ATVs, dirt bikes, crop dusters (rural Jersey), and on the military-base side story, jets and tanks. A rocket pack as a late novelty.

## 14. Radio

Analog dial with static between stations; every station is a "live" broadcast on a shared clock. All songs, artists and DJs are original.

| Dial | Station | Format |
|---|---|---|
| 88.9 | **WDOO Stoop Sounds** | Doo-wop |
| 92.7 | **WCRN The Lounge** | Crooners and big band |
| 96.3 | **WSOL Soul Express** | Soul and funk |
| 99.1 | **WTWG Twang Country** | Honky-tonk country |
| 101.5 | **WGLT Glitter 101** | Disco |
| 104.3 | **WRCK The Rock** | Hard rock |
| 107.5 | **WBRK Brooklyn News Talk** | Call-in talk ("Brooklyn After Dark") |

Combat and chase get an orchestral score; shops and bars have their own venue music.

## 15. The world

- **Now:** a Brooklyn neighborhood (Crescent Ave, Pike Ave, Shore Rd, Bayview Ave; row houses, the Evergreen Lounge, Rocco's Pizzeria, Goldstar Jewelers, Carbone Florist, Kowal Bros. Auto Salvage, Pier 9, the El) and the Queens cargo terminal. Every main business is enterable and dressed for the period.
- **Next (Act II):** Jersey runs over the bridges.
- **Later milestones:** Manhattan, Harlem and the other boroughs; bridges to Philly and DC; Miami (fly in; the strip and the beach; speedboat runs); rural Jersey and the Pine Barrens; an optional **military-base side story** (get in through a job, a tunnel or a parachute; bribe guards; silent takedowns; steal jets and tanks).
- More era NPCs on the streets over time.

## 16. Presentation

- Target: Uncharted-style cinematic third person. Warm sodium streetlights, filmic tonemapping, ambient occlusion, reflections, depth of field in conversations, film grain and a warm '70s grade.
- Characters on the CC0 MakeHuman base with period clothes (no "Victorian/poofy" looks), skin with subsurface scattering and rim light.
- Real '70s Brooklyn architecture rather than generic boxes.
- Voices: placeholder text-to-speech with a New York accent pass until actors record.
- **Trailer (v0.6):** about 90 seconds of cutscenes, action and driving, including the ride across the bridge to Jersey.

## 17. Build history

| Version | Highlights |
|---|---|
| v0.1 | Heist cold open, free roam, 1970s heat, radio, vibe dialogue. |
| v0.2 | Minimap, pause menu and settings, paid hints, heat flames, voice-over, music. |
| v0.3 | MakeHuman characters, NY accents, map doubled, Act I jobs. |
| v0.4 | Period clothes, real '70s storefronts, seven radio stations with original songs, orchestral combat score. |
| v0.5 | Filmed Tex-Murphy-style conversations, first person on foot and driving, rebuilt heist interior. |
| v0.6 (in progress) | Uncharted camera and graphics pass, easier aim/drive and OG mode, story menu, meter notices, Scott's opening narration, built-in tutorial, map-fall and bogus-heat fixes; next: four choices everywhere, manual saves and death scenes, three test endings, Act II, trailer. |
