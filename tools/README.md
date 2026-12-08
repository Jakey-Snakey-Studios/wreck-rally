# Wreck Rally Car Tools

Blender (bpy) scripts that build the game's 3D cars.

- `carkit.py` builds one car: it loads a generic CC0 car body, measures it, then adds our own wheels, lights, neon, aero parts, upgrade parts, decal patches and weapon mounts.
- `cargen.py` holds the shared part builders (wheels, wings, plows, cages, extras, upgrade options).
- `parts.py` builds the bolt-on weapons and upgrades.
- `build2.py` runs every car in `cars.json` and compresses the results into `../models`.
- `w3d.js` is the in-game module that dresses a car (paint, decals, upgrades, weapons) and draws it, both for the showroom and as a top-down race sprite.

The base bodies are read from `cz/`, a link to `crumple-zone/assets/cars` in this repo.
