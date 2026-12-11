# Arcane VFX for Godot 4

Three low-poly stylized spell effects, built entirely from code and shaders, with no textures or imported models:

| Effect | Scene | What it does |
|---|---|---|
| **Arcane Missiles** | `vfx/arcane_missiles.tscn` | Channelled spell. Energy spirals into the caster's hand, then five small pink-violet bolts fire one after another, weave and home into the target. Each bolt has braided ribbons, sparkles and a small burst on hit. |
| **Great Fireball** | `vfx/fireball.tscn` | A cone of flame pours from the caster's mouth and swells into a huge, boiling ball of fire. It rolls forward and bursts on contact, with flame blobs, sparks, dark smoke and a scorched crater whose cracks glow and cool. |
| **Arcane Bolt** | `vfx/arcane_bolt.tscn` | The original fast, straight violet missile: crystal core, circling shards, two-layer trail, rune-ring impact. |
| **Arcane Seeker** | `vfx/arcane_seeker.tscn` | The original magenta homing missile. Curves in with three spiralling ribbons; fire several for a volley. |
| **Arcane Comet** | `vfx/arcane_comet.tscn` | A rune circle warns where it will land and fills up. A glowing rock then streaks down in arcane fire. The impact makes a flash, a dome of light, two shockwaves, debris, sparks and smoke. The rune vanishes, leaving a cracked crater that glows and cools. |

Made with Godot 4.5. They should work in Godot 4.3 or newer, and in the Forward+, Mobile and Compatibility renderers.

## Try it

Open the folder in Godot and press Play. The demo scene is `demo/demo.tscn`.

- **1:** Arcane Missiles
- **2:** Arcane Comet
- **3:** Great Fireball
- **4:** Arcane Bolt, **5:** a volley of 3 Arcane Seekers (run with `-- --classic` to auto-play them)
- Move the mouse to aim. **Space** plays the showcase.

## Use it in your game

Copy the `vfx/` folder into your project (keep the path `res://vfx/`, or update the paths at the top of the scripts).

```gdscript
const MISSILES := preload("res://vfx/arcane_missiles.tscn")
const COMET := preload("res://vfx/arcane_comet.tscn")
const FIREBALL := preload("res://vfx/fireball.tscn")

func cast_missiles(hand: Node3D, enemy: Node3D) -> void:
	var m := MISSILES.instantiate()
	get_tree().current_scene.add_child(m)
	m.missile_hit.connect(func(pos, collider): print("hit ", collider))   # once per bolt
	m.channel(hand, enemy.global_position, enemy)   # follows the hand; call m.stop() to interrupt

func cast_fireball(mouth: Vector3, facing: Vector3) -> void:
	var f := FIREBALL.instantiate()
	get_tree().current_scene.add_child(f)
	f.impacted.connect(func(pos, radius): print("burn everything within ", radius))
	f.shake_requested.connect(my_camera.shake)
	f.cast(mouth, facing)

func cast_comet(ground_point: Vector3) -> void:
	var c := COMET.instantiate()
	get_tree().current_scene.add_child(c)
	c.impacted.connect(func(pos): print("boom at ", pos))   # deal area damage here
	c.shake_requested.connect(my_camera.shake)              # (strength, duration)
	c.strike(ground_point)
```

- Missiles and the fireball stop at the first physics body on their path (`use_physics`, `collision_mask`). Set the mask so they skip the caster.
- After a hit, effects let their trails, smoke and sparks fade, then free themselves.
- **Tuning in the Inspector:** `count`, `interval`, `wind_up` and `size` on Arcane Missiles (each bolt is `arcane_missile.gd`: `speed`, `turn_rate`, `launch_spread`, `weave`); `radius`, `speed`, `travel`, `grow_time` and `breath_time` on the Fireball; `warning_time`, `fall_time`, `height`, `approach`, `rock_radius` and `impact_radius` on the Comet.
- **Colours:** the palettes are in `palette()` in `vfx/arcane_fx.gd` (`missile`, `fire`, `comet`, ...). Add your own, such as frost, and set `palette_name`.

## What's in the folder

- `vfx/arcane_fx.gd`: shared pieces: palettes, materials, low-poly mesh generators and a particle preset helper.
- `vfx/arcane_trail.gd`: a camera-facing ribbon trail that keeps fading after its missile is gone.
- `vfx/arcane_projectile.gd`: flight, homing and hit detection for the missile bolts.
- `vfx/arcane_burst.gd`: the arcane impact effect.
- `vfx/shaders/`: glow, trail, spark, rune, ring, rock, smoke, fire and crater shaders, with shared noise.
- `demo/`: the test range.

## Rendering a preview video

Godot's Movie Maker records the showcase frame by frame:

```
godot --path . --write-movie out/frame.png --fixed-fps 30 --quit-after 420 -- --demo
```

Add `--cam=x,y,z,look_x,look_y,look_z` after `--demo` for a different camera angle.
