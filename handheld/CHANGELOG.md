# Changelog: Jakey Snakey Studios For ArkOS

## 0.3.0 (December 18, 2026)
Wreck Rally stage 2: Drive The City (Scrap City, part 1).
- Scrap City added to the title screen: drive the web game's whole city in free roam.
- City world ported: all nine districts, streets, buildings, roofs, neon, trees, parks, water, street lamps and traffic lights, with the web game's day/night ambience and weather changes.
- Traffic, buses, trucks, parked cars and pedestrians ported, with the web game's city AI, wreck bounties and heat counter.
- District discovery bonus, city props (hydrants, benches, bins, pumps, crates, cones) and city pickups ported.
- GPS minimap, route arrows and the full City Map ported (pause menu → City Map).
- City end screen ported: Left Town / Wrecked, Total This Visit, earnings cap and XP.
- City music: Thrash Metal and Burning Up.
- Fixed: the 0.2.0 and 0.2.1 packages left the car sprite data file out of the game pack, so cars failed to load on the device. It is packed now, and the packed build is tested before release.

Differences from the web game, forced by the handheld:
- City Map controls use the buttons: D-Pad moves, A sets a route, L1/R1 zoom, X Find Me, Y Clear Route, B Done.
- Soft canvas shadows and glows are drawn as layered shapes; they look close to the web game but not pixel for pixel.
- Parked cars that nobody has touched are not simulated until something hits them, so the city runs on the R36S.

Coming next (not in this update): police and wanted chases, rampage, gangs and locals (0.3.1); street events, Smash Zones, stashes, spots, phone booths, pumps and rivals (0.3.2). Until 0.3.1 the heat counter rises but no police come.

## 0.2.1 (December 18, 2026)
- Skid marks, oil slicks, scorch marks, bullet holes and debris now stay on the track for the whole race, as in the web game (0.2.0 kept only the newest ones). They are drawn once instead of every frame, which lightens the load.
- Medals show the web game's 🥉 🥈 🥇 emoji on the briefing and results screens instead of words.
- Shady Job text no longer runs under the Accept button.

## 0.2.0 (December 18, 2026)
Wreck Rally handheld edition, stage 1 of the faithful port.
- Race rebuilt from the web game's own code: real tracks, drivers, colours, AI tiers, damage, wrecks, guns, mines, rockets, specials, blast, turbo, pickups, props, the train and night lighting.
- Arcade → Quick Race ported: world, track and rivals picker, Mission Briefing (operation name, threat, dossiers with grudges and bounties, Shady Job, pre-race market), results with prize money, medals, XP, levels, grudges and blueprint parts.
- HUD ported: speedometer, damage diagram, position tower, minimap, health bar, cash, takedown messages.
- Title demo race, pause menu and settings from the web game.
- Buttons now match the web game's gamepad layout.
- Removed text and rules that were not in the web game (0.1.0 subtitle, tip and description).
- Port descriptions in the menus reworded to plain, true text.

## 0.1.0 (December 18, 2026)
- First release: studio boot logo, loading screen, EmulationStation theme, studio menu section and a first Wreck Rally port.
