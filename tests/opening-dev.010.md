# Inventory Tetris dev.010 opening benchmark

Adaptive added 0.041–0.079 ms to median later opens on stock GAMMA and SOTA. On Enhanced GUI with a simulated health panel, the medians were within 0.018 ms of Standard. First-open differences varied in direction. The largest first-open p95 increase was on stock GAMMA at 720p, from 6.61 to 7.90 ms. Each first-open p95 rests on only 60 measurements.

All 14,400 ordinary Adaptive reopens reused the sizing plan. In the separate control, clearing just that plan changed median time by at most 0.022 ms in either direction. Both layouts speed up considerably with repeated use. The measurements show little of that improvement comes from caching the sizing calculation alone.

All timings are milliseconds of LuaJIT process CPU time. The timer starts with repopulating the bag and stops after the first complete grid update. The test excludes closing the inventory, loading the Lua scripts, game rendering, native widget construction, animation and the harness's XML validation reads. Window calls and game objects are simulated. These numbers cannot predict the delay between pressing the inventory key and seeing the first frame.

Each test uses the same 60 items, including three rifles, a Field Mk II rig and a military backpack. Adaptive uses Automatic at 100% grid size with 15% gameplay space. Stock and Enhanced use installed GAMMA XML. SOTA uses local UI Rework reference XML. Enhanced + HUD simulates a 664-pixel-wide panel in Enhanced GUI. This measures the cost of allowing for a panel without running a health addon.

The test ran on a Ryzen 7 5800X3D with LuaJIT 2.1, the optimized hover patch and Inventory Sections disabled. The runtime files matched the dev.010 ZIP. Each UI and resolution ran 60 pairs of fresh processes. Layout order alternated between pairs. Every ordinary Adaptive reopen had to reuse the same sizing plan. Both layouts had to produce the complete grid in one update.

## Opening times

First and second opens each have 60 samples per cell. Later opens pool 1,200 samples per cell from opens 22–41, after initial LuaJIT warm-up. P95 is the 95th percentile. A positive delta means Adaptive took longer.

| UI | Resolution | Open | Standard median | Adaptive median | Delta | Standard p95 | Adaptive p95 |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: |
| GAMMA | 720p | First | 5.114 | 5.073 | -0.040 | 6.611 | 7.896 |
| GAMMA | 720p | Second | 3.006 | 3.183 | +0.177 | 4.131 | 3.987 |
| GAMMA | 720p | Later | 0.806 | 0.884 | +0.078 | 2.100 | 2.312 |
| GAMMA | 1080p | First | 5.313 | 5.412 | +0.099 | 7.222 | 7.147 |
| GAMMA | 1080p | Second | 3.185 | 3.104 | -0.081 | 4.599 | 4.339 |
| GAMMA | 1080p | Later | 0.815 | 0.856 | +0.041 | 2.157 | 2.340 |
| SOTA | 720p | First | 5.077 | 5.259 | +0.182 | 6.886 | 6.330 |
| SOTA | 720p | Second | 2.978 | 3.147 | +0.169 | 3.912 | 4.380 |
| SOTA | 720p | Later | 0.815 | 0.880 | +0.065 | 2.167 | 2.339 |
| SOTA | 1080p | First | 5.228 | 5.297 | +0.070 | 6.673 | 6.578 |
| SOTA | 1080p | Second | 3.037 | 3.091 | +0.054 | 3.941 | 4.223 |
| SOTA | 1080p | Later | 0.818 | 0.872 | +0.054 | 2.088 | 2.279 |
| Enhanced + HUD | 720p | First | 5.512 | 5.371 | -0.141 | 7.170 | 7.174 |
| Enhanced + HUD | 720p | Second | 3.359 | 3.316 | -0.043 | 4.633 | 4.102 |
| Enhanced + HUD | 720p | Later | 1.010 | 1.015 | +0.004 | 2.494 | 2.530 |
| Enhanced + HUD | 1080p | First | 5.228 | 5.188 | -0.040 | 7.031 | 7.180 |
| Enhanced + HUD | 1080p | Second | 3.389 | 3.154 | -0.235 | 3.935 | 3.803 |
| Enhanced + HUD | 1080p | Later | 0.990 | 0.972 | -0.018 | 2.478 | 2.501 |

## How much does the sizing cache save?

After the ordinary timing run, each Adaptive process ran 12 extra pairs of opens. One open in each pair cleared only the sizing plan before timing. The other reused it. Pair order alternated. Both retained the discovered HUD names, pooled widgets, placements and warmed LuaJIT state. Each median uses 720 opens. A negative delta favours reuse.

| UI | Resolution | Recalculate | Reuse | Delta |
| --- | ---: | ---: | ---: | ---: |
| GAMMA | 720p | 0.808 | 0.805 | -0.003 |
| GAMMA | 1080p | 0.790 | 0.782 | -0.008 |
| SOTA | 720p | 0.812 | 0.800 | -0.012 |
| SOTA | 1080p | 0.798 | 0.788 | -0.010 |
| Enhanced + HUD | 720p | 0.962 | 0.984 | +0.022 |
| Enhanced + HUD | 1080p | 0.920 | 0.915 | -0.005 |

## Reproduce

These historical results used the dev.010 runtime and test fixture. The current [benchmark](opening-dev.011.md) repeats the ordinary openings. The extra cache control applies only to dev.010. Run from the project root with GAMMA set to the folder containing mods. Omit sota if the optional UI Rework reference is unavailable.

```sh
python3 tests/opening.py "$GAMMA" --trials 60 --items 60 --hosts stock hud sota > /tmp/it-opening.csv
```

[Runner](opening.py) · [LuaJIT fixture](opening.lua) · [Profile harness](profile.lua)
