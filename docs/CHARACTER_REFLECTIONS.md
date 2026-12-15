# Character reflections: first implementation

The existing Shadow tab now supports two rendering modes: a black silhouette (legacy default), or a color-preserving projection of the current character frame. No original character JSON or artwork is changed by this patch. Use existing X/Y offsets, flip, scale and skew to position the effect. It is not yet a physical mirror or water surface.

New optional JSON fields:
- `shadow_reflection`: false by default; true keeps base texture colors and ordinary sprite tint.
- `shadow_alpha`: 0..1, defaults to 0.35. Invalid values use the old default.

Example configuration fragment for a custom character (merge with its existing JSON; adjust offset for the actual sprite):
```json
{"shadow":true,"shadow_reflection":true,"shadow_alpha":0.65,"shadow_flip_x":false,"shadow_flip_y":true,"shadow_offset":[0,240],"shadow_scale":[1,1],"shadow_skew":[0,0]}
```

In Psych Lua, the existing nested setProperty API can be used to set character shadowSettings.enabled, shadowSettings.reflection, and shadowSettings.opacity. HScript can access the same settings. Example intended for a custom mod:
```lua
function onBeatHit()
    if curBeat == 128 then
        setProperty('boyfriend.shadowSettings.reflection', true)
        setProperty('boyfriend.shadowSettings.opacity', 0.65)
        setProperty('boyfriend.shadowSettings.enabled', true)
    elseif curBeat == 192 then
        setProperty('boyfriend.shadowSettings.enabled', false)
    end
end
```
Verify scripting against native runtime. This is not a new event or tween API.

The Character Editor retains the existing Shadow tab ID and saves the new fields through its existing JSON writer. Changes to checkboxes now mark the document dirty, and control reloads are guarded against applying changes to another character.

The Animate path keeps its existing no-filter projection for safety; custom shader effects, filtered render targets, exact surface anchoring, reflection masks, water distortion, lighting and physical 3D shadows remain future work.

Test: `python3 tools/test_character_shadow.py` with restored pinned Haxe dependencies. The added assertions cover legacy behavior, invalid opacity, round-trip settings, color preservation, current frames and atlas state. These tests are not claimed to have been executed in this checkpoint.
