# Wreck Rally Changelog

## 0.9.15 — 2026-12-18 · iPad Screen Fit
- On the iPad played from the Home Screen, the game no longer runs past the bottom of the screen. The Home Screen fix from Dec 16 (stretch to the full screen height, made for the iPhone's black strip) now runs on phones only; on the iPad it pushed the bottom controls off the screen and made the HUD jump. Same fix as Crumple Zone 0.9.19, which Jacob confirmed on the iPad.

## 0.9.14 — 2026-12-16 · Faster Start
- The engine sound file is half the size (764 KB to 382 KB), so the game starts sooner on a slow connection. It sounds the same: the game already filters the engine above 6 kHz, and the new file keeps everything up to 11 kHz. Each rev loop was resampled as a closed loop, so the loops stay seamless.

## 0.9.13 — 2026-12-16 · Home Screen Fix
- Fills the whole iPhone screen when played from the Home Screen. Newer iOS left a black strip along the bottom that could hide bottom buttons; the game now stretches to the full screen height (the fix Storm Talon got on Dec 13, now in every studio game).
- After turning the phone, full-screen layers no longer keep the height from the other way round (which pushed menus and the turn card's message off the screen).
- The Turn Your Phone card clears promptly after you turn the phone, and looks again once the turn settles, so it can't hang around when iOS reports the old screen size for a moment.

## 0.9.12 — 2026-12-12 · New Music
Jacob: "the music is so bad and fake find some free stufff". He auditioned eleven Pixabay tracks and picked six; all twelve old tracks are gone.
- Races: High Energy Rock, Action Rock, Fast And Strong. Scrap City (and menus): Thrash Metal, Burning Up. Boss fights: Battle.

## 0.9.11 — 2026-12-12 · No Voices, Closer Auto Fire
Jacob: "the voices are terrible take them out. the autofire is a little broken, make it fire when cars are closer".
- The announcer and the Scrap City voice lines are gone (the Announcer setting is removed too). On-screen callouts stay.
- Auto Fire waits until a car is closer: 330 in Scrap City (was 570) and 264 in races (was 456). Auto rockets follow suit (360 city, 288 races).

## 0.9.10 — 2026-12-12 · Real Machine Guns
Jacob: "the machine gun and machine gun 2 sounds are still fake". He auditioned three real weapons from the studio library and picked Option A.
- Every machine gun now fires real AK 5 rounds recorded right beside the shooter (Pole Position, Warfare 2 Library). The heavy gun plays them lower and the minigun higher, as before.

## 0.9.9 — 2026-12-12 · Better Bullet Hits
Jacob: "the bullet hits sound weird" (one of the 0.9.8 sources turned out to be pitched-down coins). He auditioned five options and picked Option G.
- Bullet hits are now a hammer striking an oil barrel (Pole Position, Metal Hit Sweeteners): a dull, heavy thunk with no ring.

## 0.9.8 — 2026-12-12 · Every Sound Recorded
Jacob: replace the placeholder and synthesized sounds across the games. Studio rule: recorded or licensed sound only, never synthesized beeps.
- **No more beeps:** the game no longer makes any sound in code. Every Web Audio tone and noise burst is gone, including the fallbacks that played while sounds were loading.
- **Bullet hits:** the ringing metal "ting" on every hit is replaced by recorded bullets hitting a car.
- **Engine:** a recorded Corvette Z06 V8 (the Scrap Dome recording, five loops from idle to top revs) replaces the old engine, which was rendered in code from firing pulses.
- **Tyres:** drifting and sliding play a recorded tyre squeal instead of filtered hiss.
- **Gunfire:** the machine-gun rounds keep their recorded crack and now ring out with a recorded hall tail from the Sonniss library instead of a synth tail. Crashes, wall hits and big booms that had a synth layer mixed under them are rebuilt from the recordings alone, at the same loudness.
- **Menus and pickups:** button clicks are a car headlight switch, pickups a small lever, cash a handful of coins dropping, rank-ups a cinematic hit.
- **Races:** the start countdown is a heavy lever clunk with a coach air horn for GO; a win plays an overdriven guitar sting.
- **Scrap City:** car-jacking opens and slams a real car door; ramps throw a wind whoosh; combos hit the guitar sting; the level crossing rings a real railway bell and the train roars through with its horn; The Tank arrives with a cannon thump; the beam weapon crackles with a recorded electric arc; drift tiers and the results count-up tick with recorded switches.
- New sound sprite `sfx3.mp3` built by `tools/rec_sfx.py`; `eng.wav` is the recorded V8. All sources are listed in CREDITS.md.

## 0.9.7 — 2026-12-12 · Menu Polish, Hints That Retire, Lab Sounds
- Settings, pause and results screens get the same polish as the title and Garage: headings in Title Case instead of all capitals, no text smaller than 13 px, buttons at least 44 px tall on touch screens (Settings buttons were 34 px on phones), numbers that don't shift, long labels and names that wrap instead of being cut off, and the same press and yellow keyboard-focus outline as the title buttons. The pause buttons slide in one after another.
- Results: "After Action Report" is readable (it was about 9 px on phones), "(Already Earned)" and the city payout cap line are in Title Case.
- Control hints retire: "Steer Your Wreck" and "Stop Inside To Hide" stop showing once you've done that move twice. Remembered in your save.
- Physics Lab has sound: brick walls hit with the game's recorded wall impact, glass, barrels and metal with its recorded crashes (same takes as `sfx2.mp3` in the game), wood with the game's recorded wood knock. Quieter further from the car, at most 8 at once, with a Sound On/Off button.

## 0.9.6 — 2026-12-12 · Garage Showroom Fix, Menu Polish
- Garage showroom: flicking quickly through cars no longer flashes the flat 2D car while the 3D one loads. The new car's 3D picture shows first, then its turntable fades in; if nothing for the new car has arrived yet, the last 3D car stays on the stand, dimmed, with "Loading". The next cars in the list are fetched ahead of time, and clicking fast cancels the loads you skipped.
- Title screen: the buttons and tagline slide in one after another, the tagline wraps evenly, buttons press in with a quick, interruptible animation, and keyboard focus shows a yellow outline.
- Garage: cash and stat numbers no longer shift as they change, descriptions wrap without single-word last lines, and the "Race View" label is Title Case and a little larger.
- A tall, narrow computer window no longer turns the whole game sideways; only phones held upright still do.

## 0.9.5 — 2026-12-12 · The Blast, No More Springs, Neon Noir City
- The Shockwave is now the **Blast**: the car digs in and winds up for about 0.7 s (sparks and light pulled into the car, a rising rumble, the screen starting to shake), then lets go of one huge blast with more than twice the old reach (440 vs 190). Everything in range is thrown outward: rivals, city traffic, cops, parked cars, wrecks, crates, barrels, Smash Zone pieces (up to 40 per blast), trees, benches, bins, loose debris and even dropped mines.
- The release lands hard: a Blender-rendered fireball (the Major Invasion flipbook), a white shock front with a dust wall rolling out behind it, embers and sparks, a wide scorch mark, a big flash of light, 120 ms of hit-stop, heavy screen shake and a new recorded boom with a sub-bass layer. Up to three wrecks in the blast cook off into their own explosions.
- Rivals still use the move, with a smaller blast (about 250) and a lighter kick so it isn't unfair.
- Springs removed: the eight coil springs that used to punch out of the car are gone, and so are the coilover springs on the Suspension upgrade (the upgrade still lifts the car). The button now reads Blast.
- Every explosion in the game now uses the Blender fireball flipbook under the old fireball, so booms roll into real smoke.
- Scrap City art pass, "Neon Noir": building walls show rows of lit windows (warm, office blue and neon-tinted) instead of flat navy; each district's roofs carry their own night tint (navy, plum, teal, rust); rooftops get glowing skylights, red aircraft beacons on the tall towers, painted roof numbers and lit billboards; rain puddles on the street catch magenta, cyan and gold neon.
- Cars get a second rim light: cool cyan on one edge and a warm magenta on the other, like neon bouncing off the paint.

## 0.9.4 — 2026-12-12 · Bigger Guns, Bigger Booms
- Main guns reach 50% further in Scrap City (20% further in races), and Auto Fire locks on to any car you can see ahead. It never fires at cars off the screen, so on a short iPhone screen it only shoots what you can see.
- City traffic goes down faster to your guns: everyday cars, buses and junkers take 80% more damage, cops 35% more. A small car is gone in about a second of machine gun.
- Gunfire lights up the city: a bigger, flickering muzzle flash thrown ahead of the car, brighter tracers, and a flash of light wherever a round lands (walls, cars, the street). Most noticeable at night.
- Bigger explosions: a larger fireball, flying embers, more smoke and debris, two shock rings, a wider scorch mark and a brighter light flash. Your own explosions hold the frame for 50 ms (hit-stop) so they land with a thump.
- Explosions smash Smash Zones: fences, walls, crates, stalls, trees, benches and bins near a blast break and fly outward (at most 28 new pieces per blast, so the iPad budget holds).
- Base room names and a few garage headings are in Title Case instead of small capitals.

## 0.9.3 — 2026-12-12 · Smash Zones, Stick Reverse, Auto Secondary Weapons
- Smash Zones in Scrap City, on for everyone (open the game with `?smash=0` to turn them off on a device):
  - Vacant lots, building sites, junkyards, yards, plazas, parks and car lots fill with fences, brick walls, crate stacks, barrels, tyres and market stalls that break into real pieces when you ram or shoot them, then settle as rubble. Smash 40 pieces for a cash drop.
  - No more painted-on scenery or solid fountains: the roundabout islands and plaza fountains are gone, so you can drive straight through; the bush blobs painted on parks and lawns are replaced by real bushes that burst into leaves.
  - Trees and benches break too: ram a tree (or shoot it a few times) and it comes down, trunk and leaves flying; street benches, the benches round the plaza fountains and bins come apart into planks, legs and litter.
- Stick controls: pull the stick behind the car to reverse (steering backwards), push forward to drive again. Before, pulling back spun the car round, so there was no way to back up with the stick.
- Secondary weapons fire on their own with Auto Fire on, like the main gun: rockets at a target in your sights (one every 1.6 s at most), mines when a rival is right behind you, and your special at a target in range. The Shockwave stays on its button.
- Your rockets, mines and special do 60% of their old damage, so auto fire isn't overpowered.

## 0.9.2 — 2026-12-11 · iPad Polish
- Steadier on iPads: the old track's picture is let go before the next race loads, the car paint cache has a size limit, and the garage keeps only one spinning car in memory at a time.
- The touch buttons around the right thumb no longer overlap on iPads, and long names like Shotgun fit on their buttons.
- Race briefing on iPads: the full mission name and track fit at the top, and the rival cards fill the screen.
- The Auto Fire label is bigger on iPads.

## 0.9.1 — 2026-12-10 · Real Music
- The beeping chiptune loop is gone. 12 real rock and metal tracks (CC0, from OpenGameArt): separate shuffles for races, Scrap City, boss fights and menus.
- Settings > Music: play every track and keep or cut it. Cut tracks never play.
- Settings > Music Volume (100% to Off), separate from the main Volume. The announcer still ducks the music.
- Music pauses with the game and stops when the app is in the background.

## 0.9.0 — 2026-12-10 · Release Candidate 1
- Story mode grows from 7 goals to 18: Home Base, Turf Lord, Cold Snap, Collector, Treasure Map, Glitch In The Grid, Gold Standard, Kingpin, Three Heads No Brakes, Fully Loaded and The End Of The Road.
- New Ladder > Records page: every career stat in one place, including play time.
- New Ladder > Trophies: 30 trophies, each with a cash reward to claim.
- Settings: Volume, Reduce Motion, Driver Name (your name on the ladder and driver card) and Credits.
- The title screen shows the version and "Jakey Snakey Studios".
- Bigger sub-tab and edition buttons on iPads.
- App Store build: copies the whole game (it was missing the cars and sounds), studio bundle ID, no developer tools, no Close Game button, new listing and screenshots.
