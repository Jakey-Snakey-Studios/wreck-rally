# Wreck Rally Backlog

Goal: Release 1.0 on the App Store, paid up front, no in-app purchases (Jacob, Dec 10, 2026).
The feel to aim for: a progressive time waster like a good 2000s PC game. One more race, one more upgrade, one more boss.

P1 = blocks 1.0. P2 = Jacob asked for it. P3 = polish.

## Done In 0.9.12 (New Music, Dec 12, 2026)
- [x] Music is bad and fake (Jacob, Dec 12): six Pixabay tracks he picked replace all twelve

## Done In 0.9.11 (No Voices, Closer Auto Fire, Dec 12, 2026)
- [x] Voices are terrible, take them out (Jacob, Dec 12)
- [x] Auto Fire a little broken, fire when cars are closer (Jacob, Dec 12)

## Done In 0.9.10 (Real Machine Guns, Dec 12, 2026)
- [x] Machine guns still sound fake (Jacob, Dec 12): real AK 5 rounds, Option A on the audition page

## Done In 0.9.9 (Bullet Hits, Dec 12, 2026)
- [x] Bullet hits sound weird (Jacob, Dec 12): swapped for the oil-barrel hammer hit he picked (Option G)

## Done In 0.9.8 (Every Sound Recorded, Dec 12, 2026)
- [x] Replace every code-made sound with recordings (Jacob, Dec 12: studio-wide sound sweep): tones, noise bursts, synth fallbacks, the firing-pulse engine and the white-noise skid
- [x] The "shot damage ting": the ringing metal bullet-hit take swapped for recorded bullets hitting a car
- [ ] Jacob's ears: listen on the iPad and iPhone, especially the GO horn, the guitar sting on combos and wins, and the train crossing — say which to swap

## Done In 0.9.7 (Menu Polish, Dec 12, 2026)
- [x] UI pass on Settings, pause and results: Title Case headings, 13 px minimum text, 44 px touch targets, tabular numbers, wrapping instead of clipping, press and focus states
- [x] Control hints retire after the move is done twice ("Steer Your Wreck", "Stop Inside To Hide"; counts saved in `S.mv`)
- [x] Physics Lab sounds from the game's recorded effects (wall and crash takes from `sfx2.mp3`, the game's wood sample as `lab/wood.mp3`)
- [x] Real-device iPad mini / iPhone pass: Jacob, Dec 12, 2026: "The ipad testing is all good"

## Done In 0.9.6 (Garage Fix, Dec 12, 2026)
- [x] Garage: 2D car flashing behind the 3D car when flicking fast (Jacob, Dec 12)
- [x] UI pass on the title and Garage with the audit-suite plugins (Jacob, Dec 12): staggered title entrance, button press and focus states, tabular numbers, text wrapping, Title Case Race View label
- [x] Portrait: a narrow computer window no longer renders the game rotated 90°; phones held upright still rotate (intentional, they play landscape)
- [x] UI pass on Settings, pause and results screens (cut from this session to keep it quick) — 0.9.7

## Done In 0.9.5 (The Blast, Dec 12, 2026)
- [x] Blast move "epic": 0.7 s wind-up, 440 radius, pushes cars, traffic, wrecks, props, Smash pieces, debris and mines; hit-stop, shake, flash, recorded boom (Jacob, Dec 12)
- [x] Explosion flipbook from Blender (was a proposal): reused the Major Invasion bake for the Blast and every explosion
- [x] Springs removed: Shockwave coil springs and Suspension coilovers (Jacob, Dec 12)
- [x] Art pass, Scrap City "Neon Noir": lit window walls, district roof tints, rooftop lights, billboards, neon puddles; dual-colour car rim light (Jacob, Dec 12)
- [ ] Jacob feel-checks the Blast on the iPad mini (wind-up length, radius, how far cars fly, whether rivals' blasts feel fair)
- [ ] Device Bench on the real iPad mini 6 and a computer without a graphics card: the cloud test machine was overloaded (load ~23 on 2 cores), so only relative numbers were possible (Blast costs about 1.4 ms once on release and under 1 ms a frame to draw in software mode)
- [ ] Art pass for the race worlds (tracks are still the flat cartoon look; the city got the pass first)

## Done In 0.9.2 (iPad Polish, Dec 11, 2026)
- [x] Graphics memory: old track canvas freed before the next race, paint-tint cache capped by size (48 MB on the iPad mini profile), turntable sheets decoded one car at a time
- [x] iPad touch wheel: square kit tiles spaced so they no longer overlap, labels fitted to the tile
- [x] iPad race briefing: header fits, rival cards fill the column; Auto Fire tag 13 px
- [x] Still to see on a real iPad mini 6: a 30 minute session with Frame Counter on (memory, heat, frame drops) — Jacob, Dec 12: "The ipad testing is all good"

## Done In 0.9.0 (Release Candidate 1, Dec 10, 2026)
- [x] App build copied only 4 files (the cars, textures and sounds were missing): `app/copy-web.mjs` now copies the whole game
- [x] Bundle ID moved to `com.jakeysnakeystudios.wreckrally` (Capacitor, Xcode project, Codemagic)
- [x] Studio developer tools left out of the App Store build; dev purchase mode off
- [x] Close Game hidden in the App Store build (iOS apps never quit themselves)
- [x] In-game Credits (Settings > Credits) for every CC BY asset
- [x] Driver name is editable (Settings > Driver Name), no longer fixed
- [x] Story mode: 7 goals grew to 18, running through all six worlds, the Base, collections and the city
- [x] Ladder > Records: career stats page (play time, wins, wrecks, earnings, stashes, turfs and more)
- [x] Ladder > Trophies: 30 trophies with cash rewards
- [x] Settings: Volume (100/75/50/25%) and Reduce Motion (Auto/On/Off; turns off screen shake, softens flashes)
- [x] Tap targets: sub tabs and edition chips 44 px on tablets
- [x] Store listing rewritten for 1.0 (paid, current features, no car jacking, review notes), privacy page updated
- [x] New App Store screenshots from this build (iPhone 6.9 inch and iPad 13 inch)

## P1: Before Submitting 1.0
- [x] **Music (0.9.1):** 12 CC0 rock and metal tracks, Music screen to keep or cut, Music Volume. Jacob still to audition and cut what he doesn't like. Was: The race music is a single-oscillator chiptune loop made in code, which fails the studio audio rules. Needs Jacob's 2–3 reference tracks, then a 8–10 track shortlist, an in-game Music screen to audition (keep or cut), separate menu, race and city tracks, and ducking under the announcer
- [x] Music Volume separate from the master Volume
- [x] Real-device pass on the iPad mini and an iPhone: a 30-minute session for heat, memory and frame drops — Jacob, Dec 12: "The ipad testing is all good"
- [ ] First TestFlight build through Codemagic (needs the Apple Developer account; point Codemagic at this repo and fill in `APP_STORE_APPLE_ID`)
- [ ] Game Center: create the 3 leaderboards and 8 achievements in App Store Connect

## P2: Jacob Asked For
- [x] More smashable zones in the city (Jakey loves the destruction) — Smash Zones 0.9.3; explosions now smash them too (0.9.4)
- [x] Main guns: longer range, more dynamic lighting, more damage to city traffic — 0.9.4 (Jacob to feel-check on the iPad mini)

## P3: Polish
- [ ] Garage Race tab on iPad: the Scrap City card leaves empty space on the right; a bigger city map would fill it
- [x] Base room names and a few garage labels still use small tracked capitals; switch to Title Case — 0.9.4
- [x] Control hints that retire after a move is done twice (type rules section 5) — 0.9.7
- [ ] Trophies to Game Center achievements (only 8 of 30 are mapped today)

## Physics Lab (Dec 12, 2026)
- [x] Test page at `lab/` (not linked from the game): one town block with brick walls, picket fences, glass shop fronts, sheds and houses with roofs, market stalls, crate yards and barrels, all breakable with Rapier 2D physics. Same tricks as the Godot PC build: pieces frozen until hit (drawn as one baked picture), a cap on moving pieces (110 on phones and tablets), settled pieces stamped into a rubble picture, and a plough ahead of the car. Roof panels are overhead: driving under one knocks it off. Laptop test at iPad mini size: about 1,870 pieces, physics 2.5 to 3.4 ms per frame, up to 48 pieces moving.
- [x] In the game, test only: Smash Zones in Scrap City (`smash.js`, off unless opened with `?smash=1`, remembered per device; `?smash=0` turns it off). Open blocks (vacant lots, sites, junkyards, yards, plazas, parks, car lots) fill with fences, brick walls, crate stacks, barrels, tyres, market stalls and site glass, built as you drive near and cleared far behind. Cars keep their own handling: kinematic stand-ins push loose pieces and plough frozen ones; bullets break pieces; the game's own recorded wood, wall and crash sounds; a cash drop every 40 pieces. Laptop test at iPad mini size: ~2 ms physics, up to 86 moving, under 50 MB.
- [x] Smash Zones on for everyone (Jacob, Dec 12) — 0.9.3; trees, benches, bins and bushes break; roundabout islands and plaza fountains removed
- [x] Stick reverse, secondary weapons on Auto Fire, player secondary damage to 60% (Jacob, Dec 12) — 0.9.3
- [ ] Jacob tunes Smash Zones on the iPad mini (break strength, how far pieces fly, car slowdown, what each block holds)
- [x] Lab is silent: map the recorded crash sounds from `sfx2.mp3` (brick, wood, glass, metal) — 0.9.7


## Proposals (Jacob To Decide)
- **Destructible city buildings (storefronts and walls on the street edge).** Today bullets stop dead at every building; let shop fronts, glass and garden walls on the outer edge of city blocks break like Smash Zones (Rapier, frozen until hit). Biggest destruction win for Jakey: every street becomes a smash zone. Size: large (3–4 sessions); needs an iPad mini budget pass because the pieces line every street.
- ~~Explosion flipbook from Blender~~ — done in 0.9.5 with the Major Invasion bake; a Wreck Rally-specific straight-down bake is still an option.
- **A recorded shot per gun.** The machine gun, minigun, heavy MG and shredder share one recorded gatling sample at different pitches; give each its own recorded shot plus tail from `Game Assets/Audio` (Warfare, Indoor Gun Acoustics) packed into `sfx2.mp3`. Size: small to medium; needs the library from Jacob's laptop.
- ~~Control hints that retire after a move is done twice (P3)~~ — done in 0.9.7.
