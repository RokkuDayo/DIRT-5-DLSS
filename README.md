# DIRT 5 DLSS v1.20

A ReShade add-on that adds NVIDIA DLSS Super Resolution and DLAA to the Windows DirectX 12 version of DIRT 5. It requires an NVIDIA GeForce RTX GPU.

## Install

1. Close DIRT 5. Install ReShade 6.8.0 with **full add-on support** for `DIRT5.exe`. In the installer, select **DirectX 10/11/12**. [ReShade downloads](https://reshade.me/)
2. Place the v1.20 `Dirt5DLSS.addon64` beside `DIRT5.exe`. If you downloaded the source archive, build the add-on using the instructions below. If you are upgrading from an older build named `Dirt5DLAA.addon64`, remove that copy from the game folder.
3. **Download NVIDIA’s `nvngx_dlss.dll` separately and manually copy it into the DIRT 5 game folder beside `DIRT5.exe` and `Dirt5DLSS.addon64`.** The release packages omit NVIDIA’s DLL. The tested version is **310.9.16**, from `lib/Windows_x86_64/rel/` in NVIDIA’s SDK. Use **Download raw file** on the linked page to get the Windows x64 release DLL. [NVIDIA DLSS runtime 310.9.16](https://github.com/NVIDIA/DLSS/blob/v310.9.16/lib/Windows_x86_64/rel/nvngx_dlss.dll)
4. Launch the game, press **Home** to open ReShade, and select **DIRT 5 DLSS**. Depending on your ReShade layout, it may first appear as a floating panel that you can dock to the tab bar. ReShade saves your choices automatically.

The game folder should contain these files:

```text
DIRT5.exe
Dirt5DLSS.addon64
nvngx_dlss.dll
```

## Configure

- **Anti-aliasing** selects automatic DLAA / DLSS, stock TAA, or the unfiltered RGB diagnostic. Restart the game after changing it.
- **NVIDIA model preset** offers NVIDIA default and presets J, K, L, and M. Changing the preset applies in-game and resets temporal history.
- **Sharpening** applies live. The range is 0–100%, and 0% disables it.
- **Trace jitter** enables diagnostic logging in stock TAA and unfiltered modes after a restart. The automatic mode always verifies jitter.

| In-game resolution settings | Automatic behavior |
| --- | --- |
| Render and History match | DLAA at the selected resolution |
| Render is smaller than History | DLSS Super Resolution for supported ratios |
| Render is larger than History | DLAA at Render Resolution, then downsampling into the history buffer |
| Final differs from History | DIRT 5 handles final scaling and UI composition |

For a first run, set **Render, History, and Final** to **1920 × 1080** and turn off **Dynamic Resolution**. To try upscaling, set **Render** to **1920 × 1080** and **History** and **Final** to **2560 × 1440** if the game offers those options. The 1080p native path was verified in-game. Unequal resolutions were exercised in standalone RTX 2070 tests, and continuous Dynamic Resolution still needs in-game validation.

Check `ReShade.log` beside the game executable. The `NGX DLAA initialized` or `NGX DLSS initialized` line reports the sizes and preset hint. Recurring `DLAA submitted` or `DLSS submitted` lines confirm that the feature is running. Unsupported ratios and unrecognized frame layouts fall back to stock TAA. If NGX fails to initialize, check the NVIDIA DLL filename and location from step 3.

## Gameplay motion blur

In the **DIRT 5 DLSS** tab, choose **DriveClub (1/150 s)** or **Short (1/300 s)** under **Gameplay motion blur**. The setting applies live in automatic DLAA / DLSS mode and defaults to **Off**. The motion-vector debug view takes priority when enabled.

The DriveClub Recomp logs and two shaders in the local 1.28 cache show a projection-based per-object blur. The shaders use the lower six bits of a surface tag to select one of 64 transform entries and reject taps tagged for a different object. One shader takes five jittered taps and the other takes twelve, with an extra per-tap weight from a fourth texture. The Recomp’s exposure patch changes the blur coefficient using simulation time. [DriveClub Recomp exposure implementation](https://github.com/OverkillLabs3/driveclub-recomp/pull/216/files)

The DIRT 5 version writes the base instance index into the alpha channel of the existing motion pass for the verified shader and root layout. It retains the game's XYZ motion and reuses the existing texture copy. Other motion draws use their original alpha. The post-DLAA/DLSS pass applies exposure in clip space before perspective division. Scenery with little world-space motion can blur across instance IDs, with a soft depth falloff. At moving silhouettes, the pass gives the surviving scenery taps more weight so the blur continues to the edge. Independently moving surfaces use same-ID taps and a tighter depth check. When upscaling, each tap checks the render-resolution footprint under the reconstructed color. The pass uses up to nine taps. Exposure uses the interval between submitted DLSS evaluations.

Look for `Enabled motion surface IDs in MotionVectors_PS` in `ReShade.log` to check that the add-on recognized the motion pipeline.

On recognized spinning wheel surfaces, the filter reads the game's current and previous wheel poses and samples around the current axle with the hub fixed. It checks the pose against the motion texture before using spin-only blur. Unrecognized surfaces use the general blur filter.

## Inspect motion vectors

In the **DIRT 5 DLSS** tab, enable **Show DLSS motion vectors** while automatic DLAA / DLSS is active. The view shows the current-to-previous displacement supplied to NGX in render pixels. Gray means zero. Brighter red and green mean right and down, respectively, while darker red and green mean left and up. Blue increases with magnitude. Reduce **Motion range** to see small movements or increase it when the colors saturate. The view passes through the game's compositor and turns off on restart.

## Build from source

Use an x64 Visual Studio Developer PowerShell with MSVC and DXC. The build uses ReShade `v6.8.0` with its Dear ImGui submodule initialized, RenoDX revision `43d58747ef7318392cf9385c95bb0ddfba0df09a`, NVIDIA DLSS SDK `v310.9.16`, and MinHook `v1.3.4`.

```powershell
.\build.ps1 -RenoDX C:\src\renodx -ReShade C:\src\reshade -NGX C:\src\DLSS -MinHook C:\src\minhook
```

The script writes `Dirt5DLSS.addon64` to the source folder. Install it using the steps above, including the separate NVIDIA DLL.

Third-party notices are in [licenses/](licenses/).

## Experimental GT7 SDR tonemapper
Toggle GT7 tonemapper (SDR) in the DIRT 5 DLSS tab during gameplay. The status reports the last tracked composite draw. Uncheck for the original shader.
This build targets the 7795-byte HistoryToBackBufferPSMain (CRC32 41177900) with an RGBA8 UNORM or UNORM_SRGB view. Other variants stay unchanged. It retains the game LUT and UI composition. The port assumes linear Rec.709 and maps input 1 to the 250-nit reference before applying the curve. This is an initial exposure calibration.
Reference and license https://blog.selfshadow.com/publications/s2025-shading-course/pdi/supplemental/gt7_tone_mapping.cpp and licenses/Polyphony-GT7.txt.


With GT7 enabled, DIRT 5 Color Grading keeps 0% LUT luminance, 100% saturation and 100% hue. No Color Grading bypasses the LUT. Custom shows the three sliders and remembers them when switching presets. Input exposure and Auto night boost remain available in every mode. Reset selects DIRT 5 Color Grading, 0 EV and 0.70 EV night boost while retaining Custom values.

The local build also supports the captured SDR photo preview during processing. Saved file output is unverified. The source archive excludes captured game code. For the optional preview variant, run the photo-tools scripts in the workspace with your own captured Photo/CreatePipelineState_3893-4633.asm and matching DXBC. Use DXC to compile transform.hlsl with -T ps_6_0 -E transform -Fc transform.ll, run node photo.cjs, then compile and run assemble.cpp with dxcompiler.lib and dxcompiler.dll. Run node photo-header.cjs to create build/gt7-photo.inc before building with -BuildDir build. Regenerate after shader changes. A clean build without this header uses the original photo preview.

Auto night boost sets a maximum shadow lift of 0 to 1.50 EV (default 0.70). Set it to zero for the v1.18 response. It uses two view constants in the captured lighting and particle passes, with smooth transitions based on their values. These are proxies for low light. Other weather, tunnels and twilight may behave differently. Bright pixels receive less lift. The original tonemapper is unaffected.
