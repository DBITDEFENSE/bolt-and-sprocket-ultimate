# One Front | character models

[Cantor](concepts/cantor.png), [Rail Warden](concepts/warden.png) and [Last Toll](concepts/toll.png) have original front references. **All three organic performers are stand-ins pending cleared geometry.** The [source record](concepts/SOURCE.txt) identifies the images. No model weights were downloaded, no gated terms accepted and no generator output shipped. The actor used below is a licensed project baseline.

## Reproduce the Blender proof

Use a full checkout or substitute an absolute path to the actor. The regression test uses temporary copies. The second command stages a full-resolution candidate in an ignored directory. Both run Blender on two CPU threads and leave runtime assets alone.

~~~powershell
$blender = "C:\Program Files\Blender Foundation\Blender 5.1\blender.exe"
$actor = (Resolve-Path "assets/ours/characters/cast/char_bellringer.glb").Path
python -I -B tools_src/blender/characters/test_finish_mz.py $blender $actor
$dest = ".smoke_logs/mz-" + [Guid]::NewGuid().ToString("N")
$flags = "--background --factory-startup --disable-autoexec --threads 2 --python-exit-code 1"
$job = Start-Process -FilePath $blender -WindowStyle Hidden -Wait -PassThru -ArgumentList "$flags -P tools_src/blender/characters/finish_mz.py -- ""$actor"" $dest --limit 9000 --size 1024"
if ($job.ExitCode -ne 0) { throw "Blender failed" }
Get-Content "$dest/report.json"
~~~

Blender 5.1.2, CPU Cycles, 1024² maps, 9,000-triangle cap. The [project-owned cast](../../tools_src/blender/characters/cast/README.md) bellringer starts at 10,400 triangles. Source SHA-256 was **e91205f07e61c128081da757638d44cfdc199e3d22124ea76817b44cb84d5be5**.

| Serialized output | Triangles | Vertices | Joints | Tiny UV faces |
| --- | ---: | ---: | ---: | ---: |
| LOD0 | 8,997 | 5,287 | 19 | 0 |
| LOD1 | 4,495 | 2,895 | 19 | 0 |
| LOD2 | 2,247 | 1,572 | 19 | 0 |

The normal bake rejected 8,722 back-facing pixels out of 1,048,576. The [regression smoke](../../tools_src/blender/characters/test_finish_mz.py) also passed a separate UV unwrap with weight transfer to the same actor stripped of its skin. It rejected a displaced hip joint and an existing destination. This proves the aligned case only. Godot import, gallery playback and live performance remain separate checks for final assets.

## Prepare the actor

1. Supply one opaque, indexed GLB mesh with normals, an embedded base color atlas, one Principled material and UV0. Keep animations and shape keys separate. An A-pose is a design and weighting input. Fit the model in Blender to the arms-down [ZombieRig rest pose](../../tools_src/blender/characters/rig.json), in metres, +Y up and facing −Z in glTF. [Character pipeline §6](../CHARACTER_PIPELINE.md#6-retargeting-onto-the-mz-rig) covers parent names and identity rotations. Convert any Mesh2Motion or Mixamo skeleton first.
2. Use the actor’s fitted MZ skin. Alternatively, for an aligned static actor, supply **--weights-from path/to/char_reference.glb**. The tool transfers nearest-face interpolated weights from a validated MZ donor within 12 cm. Unweighted vertices fail export. Review hands, jaw and separated garments manually. Nearest faces can be anatomically wrong.
3. [finish_mz.py](../../tools_src/blender/characters/finish_mz.py) removes loose vertices and degenerate edges, triangulates, reduces topology by edge collapse, normalizes the four strongest influences and rebuilds the canonical rest axes. Preserve artist-made joint loops in the source and inspect deformations after reduction. Automatic reduction cannot design anatomical edge flow.
4. Keep cast UVs for mixed outfits and faces. **--unwrap** uses Smart UV Project and rebakes through the old UVs for a standalone actor only. Repacking breaks runtime cast region masks. Both modes require a textured source. Cycles embeds baked color in the GLB. The linear PNG sidecars carry projected +Y tangent normals and packed AO, roughness and metallic in RGB. Roughness and metal follow the source values. Back-facing normal rays fall back to the low mesh normal.
5. [check_mz.py](../../tools_src/blender/characters/check_mz.py) reads each serialized GLB and checks rest transforms, inverse binds, parents, four weight slots, attributes, UV regions, atlas, indices and budgets before publishing the candidate. The report includes the source hash and per-LOD counts. Check projection seams, overlapping islands and the painted face visually.

The [body plus kit budget](../../data/gravelight/art/characters.json) gives a default limit of 11,000 triangles. The tool allows an explicit boss ceiling up to 16,000 after zone review. [Performance](../PERFORMANCE.md) budgets 400,000 desktop or 200,000 web triangles and 2,500 draws across the visible zone. A 16,000-triangle boss alone consumes 8% of that web budget. LOD1 and LOD2 target 50% and 25% of actual LOD0. Keep them in **review/**. Godot generates runtime [index-buffer LODs](../gravelight/PERFORMANCE.md) on the single cast mesh.

## Release checks

1. Record SOURCE.txt and LICENSE.txt in the asset folder, run **python -I tools/assets_manifest.py** and check the [asset register](../ASSETS.md), credits and license gate. Keep private MoCap Online sources and retargets separate.
2. Capture the original actor in PreviewCast. Stage only the approved LOD0 GLB and matching sidecars. Keep import UIDs on replacements. Use the emitted preset for a new ID. It enables embedded texture handling 3, named skins, tangents and generated LODs, with animation import disabled.
3. Run Godot import, the [cast check and cache bake](../CHARACTER_PIPELINE.md#replacing-a-single-cast-member) for the selected ID, and **tools/asset_report.sh**. Confirm the entry in **morning/asset_report.md**.
4. Capture the updated actor from the same camera. Check mocap, foot contact, hands, jaw, damage cuts and near/far transitions. Author unique mechanical motion separately. Non-humanoids require their own rig and animation path.

## Local generation and commercial distribution

The RTX 5090 has 32,607 MiB of VRAM. Blender 5.1 and Ubuntu 24.04 WSL2 are installed. No ready generation stack was found in project tools or Windows Python. [Windows supports CUDA](https://docs.nvidia.com/cuda/cuda-installation-guide-microsoft-windows/), while [TRELLIS.2](https://github.com/microsoft/TRELLIS.2#requirements) was tested upstream on Linux with at least 24 GB. A candidate setup uses [WSL2 with the host GPU driver](https://docs.nvidia.com/cuda/wsl-user-guide/index.html), tools and caches under **C:\Tools** and [Blackwell-compatible PyTorch with CUDA 12.8 or later](https://pytorch.org/blog/pytorch-2-7/). WSL GPU execution and extension builds remain untested.

- Microsoft publishes [MIT model weights](https://huggingface.co/microsoft/TRELLIS.2-4B). The [pipeline](https://huggingface.co/microsoft/TRELLIS.2-4B/blob/main/pipeline.json) also loads [gated DINOv3](https://huggingface.co/facebook/dinov3-vitl16-pretrain-lvd1689m) and [BRIA RMBG-2.0](https://huggingface.co/briaai/RMBG-2.0), whose default terms cover noncommercial use only. The account owner would need to review [Meta’s terms](https://github.com/facebookresearch/dinov3/blob/main/LICENSE.md) and request access. Even transparent inputs require bypassing BRIA at [loader construction](https://github.com/microsoft/TRELLIS.2/blob/main/trellis2/pipelines/trellis2_image_to_3d.py#L97-L98).
- The [installer](https://github.com/microsoft/TRELLIS.2/blob/main/setup.sh#L94-L110) includes research-only [nvdiffrast](https://github.com/NVlabs/nvdiffrast/blob/v0.4.0/LICENSE.txt#L48-L53) and [nvdiffrec](https://github.com/JeffreyXiang/nvdiffrec/blob/renderutils/LICENSE.txt#L32-L34). The [export path](https://github.com/microsoft/TRELLIS.2/blob/main/o-voxel/o_voxel/postprocess.py) uses nvdiffrast. A candidate production path would exclude those components entirely, transfer raw triangles to Blender and audit all remaining dependencies before use.
- [Hunyuan3D 2.1 §§1(l) and 5(c)](https://github.com/Tencent-Hunyuan/Hunyuan3D-2.1/blob/main/LICENSE#L44) restrict output distribution in the EU, UK and South Korea. Worldwide release would need different terms.
- [Steam’s content survey](https://partner.steamgames.com/doc/gettingstarted/contentsurvey) covers AI-assisted assets consumed by players. See [the owner handoff](../../morning/NEEDS_DEVIN.md) for artist-supplied meshes or a separately audited local route.
