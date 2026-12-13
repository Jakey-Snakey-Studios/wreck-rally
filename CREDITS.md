# Wreck Rally Credits

## Car Models
Most cars are built on low-poly models by Daniel Zhabotinsky (Sketchfab), licensed CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/):
Asti Stradale '89, Cheetah '84, Compact '07, Conquer '89 Pickup, Duke '69, Fairheaven LT '80, Fairheaven SW '84, Hazer Turbo '81, Illinois '90, Kiri '86, Kiri '94, LCT 3000 '95, LCT 3000 '07, Lightbody Lifted '85, Phoenix 455 '71, Saba V12 '95, Shvan '92, Thunderbolt '96, Tiara GT '83 Tuned, Urban '10 Cop Enforcer.

Newer cars (Pipsqueak to Vault) use more of Daniel Zhabotinsky's models, also CC BY 4.0: Ace '11, APX '70, Bokaroo '67, Doutrive '78, Duntov '57, Eugene MK6 '65, Exterminator '00, JDM Sport '99, Lasley '67, Libeccio V6 '91, Lightbody '90 MD Flatbed, Lightbody '90 MD Tow Truck, Lolita '91, Maureen '67, MD '84 Armored, Negotiator '80, NFR '90, Palomino Special '67, Rancher '80 Lifted, Roadster '00, Shvan '92 Traveller, Tozzo '98 Tuned, Trinity '03 and Urban '10. Full links: crumple-zone/assets/CREDITS.txt in this repo.

"Fictional supercar - V12 Goblin" by ollitei (Sketchfab), licensed CC BY 4.0.

Changes: re-centred, scaled, textures resized and compressed, repainted, renamed in game, with added wheels-and-weapons kit, lights, neon, extras and upgrade parts.

Other cars use CC0 models: Quaternius LowPoly Cars and Free Low Poly Vehicles Pack by Rgsdev.

## Ground Textures
Asphalt, grass, dirt, concrete and sand textures from Poly Haven (polyhaven.com), CC0. Resized and tinted.

three.js, MIT licence (lib/THREE-LICENSE.txt).

## Music
All CC0 (public domain), from OpenGameArt.org via the zuujis-cc0 mirror on GitHub. Trimmed, level-matched to about -16 LUFS and re-encoded for the game.
- Super Wreck Roadway by Umplix
- Speedway by Umplix
- Rock Run by Umplix
- Electric Rock by Pro Sensory (Alex McCulloch)
- Hot Roadway by MintoDog
- Downtown Destruction by Ragnar Random
- Rock City Ransom by Ragnar Random
- W4CK (Punk Metal) by madworldgames
- Plutonian Thrash by Ragnar Random
- Boss Battle 8 (Metal) by nene
- Boss Battle 9 (Metal) by nene
- Untitled Metal Track by Kistol

## Blast Move (0.9.5)
- Boom and sub-bass layer: the studio's Major Invasion explosion set (BigSoundBank by Joseph Sardin, CC0, and Sonniss GDC bundle explosions, royalty-free). Mixed and pitched for Wreck Rally (`blast.mp3`).
- Fireball flipbook (`fx/explflip.webp`, `fx/explflip_s.webp`): simulated and rendered in Blender (Mantaflow fire and smoke, Cycles) by Jakey Snakey Studios for Major Invasion.

## Sound Effects (0.9.8: every sound recorded)
Built into `sfx3.mp3` by `tools/rec_sfx.py`. Nothing is synthesized.
- Gunfire, crashes, metal, glass, explosions, launches and specials: CC0 recordings collected in EternityForest/Free-SFX (Superpowers asset packs and rubberduck on OpenGameArt) and Joseph Sardin, BigSoundBank (bigsoundbank.com), CC0 — the Scrap Dome sound set.
- From Jacob's Sonniss GDC Game Audio Bundle library (royalty free, no credit required): Pole Position, The Indoor Gun Acoustics 2 Library (MP5 hall tail on gunfire) and The Vehicle Doors and More Library (Man Lions coach horn, race GO); 344 Audio, Car Foley Vol. 1 (headlight switch, button clicks); BluezoneCorp, Industrial Lever Switch (pickups, countdown and ticks) and High Voltage (beam weapon arc); Mechanical Wave, Cinematic Feel (rank-up hit); Rogue Waves, Metal Tensions (overdriven guitar sting); Bryan Gold, 1967 Corvette Convertible Work-Up (car door, car-jacking); Rescopic Sound, Distinct Whooshes (ramp jump).
- Freesound.org, all CC0 1.0:
  - "bullet hits the car" by BorekPL — https://freesound.org/s/399550/ (bullet hits)
  - "bullet impacts" by pushkin — https://freesound.org/s/144444/ (bullet hits)
  - "Chrysler LHS tire squeal 02" by audible-edge — https://freesound.org/s/71737/ (tyre squeal loop)
  - "Drop Coins 2" by FlatHill — https://freesound.org/s/211454/ (cash)
  - "Railway Crossing Warning Bell / Signal" by mycompasstv — https://freesound.org/s/457125/ (level crossing)
  - "Train Passing By 155 with Horn, Engine" by FunWithSound — https://freesound.org/s/593092/ (train)

## Engine (0.9.8)
Engine sound made from "Chevrolet Corvette Z06 - engine and exhaust sound" by Odonnell Chevy Buick (YouTube), via Wikimedia Commons, licensed CC BY 3.0 (creativecommons.org/licenses/by/3.0). Changed: cut into five loops, held to a steady pitch, levelled and filtered (scrap-dome `src/eng_rec.py`), shared with Scrap Dome.
