| Normal impostor | Octahedral Impostor LOD |
| --- | --- |
| Colour atlas | Colour, normal, depth, roughness, metallic, AO, emission atlases |
| Normals (sometimes) | Lit by the scene, casts and receives shadows |
| Flat card | Writes per-pixel depth, intersects the ground |
| Grid blending of 3 views | Low / Medium / High / Ultra quality levels |
| Single parallax step | Ultra: ray search through baked depth with layer rejection |
| Hemisphere or full sphere | Full sphere switch, hemisphere default |
| Manual LOD switching | Automatic swap by distance or screen size |
| Crossfade on one renderer (if any) | Crossfade on Forward+, Mobile and Compatibility |
| Single-object bake | Bake selection, whole scene (checklist) or group |
| Fixed settings | Presets: Minimal, Fast, Quality, Max |
| | Undoable bakes, re-bake keeps per-card edits |
| | Precise search for thin parts |
| | Back layer for thin geometry |
| | Split parts (each mesh its own card) |
| | Parallax refine for Low and Medium |
| | Half-resolution material maps |
| | Constant materials skip the material map |
| | Custom-shader material capture |
| | Shadow pass with light-chosen view, 1-3 shadow views |
| | Write-depth toggle |
| | Far-field wind in texture space |
| | Per-card tint and depth multiplier |
| | Join into MultiMesh |
| | Adaptive regional join with Morton ordering |
| | Atlas packing without re-baking |
| | Chunk LOD (one card per group on the horizon) |
| | Chunk streaming with frame budget |
| | Time-sliced runtime bake queue with atlas cache |
| | Dedupe of identical objects |
| | Group node with saved settings and precedence |
| | Check Quality: 8-angle comparison against the real mesh |
| | Debug views: quality tint, view index, depth, material, overdraw |
| | On-screen stats HUD with card fill |
| | Coverage measurement tool |
| | Command-line baker |
| | Memory and cost estimates with option warnings |
| | Impostors dock with batch edits |
| | 1024 objects per atlas |
| | Old atlases load and render identically |
