# Inventory Tetris dev.011 opening benchmark

Across 29,520 openings, the largest median difference between Adaptive and Standard occurred on stock GAMMA at 720p. Adaptive took 0.40 ms longer on the first open and 0.06 ms longer on later opens. With Enhanced GUI and the simulated health panel, later medians were within 0.04 ms of each other.

Removing the sizing cache showed no consistent penalty on later opens. Compared with dev.010, the difference between Adaptive and Standard shifted by at most 0.02 ms on those opens. First opens varied more between runs. On stock GAMMA at 720p the first Adaptive open rose from 5.07 to 5.37 ms, while the other five first-open medians fell.

All timings are milliseconds of LuaJIT process CPU time. The timer starts with repopulating the bag and stops after the first complete grid update. The test excludes closing the inventory, loading the Lua scripts, game rendering, native widget construction, animation and the harness's XML validation reads. Window calls and game objects are simulated. These numbers cannot predict the delay between pressing the inventory key and seeing the first frame.

Each test uses the same 60 items, including three rifles, a Field Mk II rig and a military backpack. Adaptive uses Automatic at 100% grid size with 15% gameplay space. Stock and Enhanced use installed GAMMA XML. SOTA uses local UI Rework reference XML. Enhanced + HUD simulates a 664-pixel-wide panel in Enhanced GUI. This measures the cost of allowing for a panel without running a health addon.

The test ran on a Ryzen 7 5800X3D with LuaJIT 2.1, the optimized hover patch and Inventory Sections disabled. The runtime files matched the dev.011 ZIP. Each UI and resolution ran 60 pairs of fresh processes. Layout order alternated between pairs. The harness checked that closing the inventory cleared Adaptive measurements on every cycle. Both layouts had to produce the complete grid in one update.

## Opening times

First and second opens each have 60 samples per cell. Later opens pool 1,200 samples per cell from opens 22–41, after initial LuaJIT warm-up. P95 is the 95th percentile. A positive delta means Adaptive took longer.

| UI | Resolution | Open | Standard median | Adaptive median | Delta | Standard p95 | Adaptive p95 |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: |
| GAMMA | 720p | First | 4.968 | 5.370 | +0.402 | 6.491 | 6.709 |
| GAMMA | 720p | Second | 2.981 | 3.089 | +0.108 | 3.602 | 3.801 |
| GAMMA | 720p | Later | 0.794 | 0.854 | +0.060 | 2.128 | 2.289 |
| GAMMA | 1080p | First | 5.186 | 5.224 | +0.038 | 6.708 | 6.718 |
| GAMMA | 1080p | Second | 2.964 | 3.030 | +0.065 | 3.788 | 3.820 |
| GAMMA | 1080p | Later | 0.792 | 0.828 | +0.036 | 2.065 | 2.211 |
| SOTA | 720p | First | 4.868 | 5.142 | +0.274 | 6.167 | 6.859 |
| SOTA | 720p | Second | 3.028 | 3.102 | +0.073 | 3.766 | 4.094 |
| SOTA | 720p | Later | 0.801 | 0.850 | +0.050 | 2.106 | 2.314 |
| SOTA | 1080p | First | 5.047 | 5.150 | +0.102 | 6.608 | 7.165 |
| SOTA | 1080p | Second | 2.946 | 3.001 | +0.055 | 3.588 | 4.083 |
| SOTA | 1080p | Later | 0.800 | 0.833 | +0.034 | 2.104 | 2.252 |
| Enhanced + HUD | 720p | First | 5.354 | 5.248 | -0.105 | 7.014 | 6.778 |
| Enhanced + HUD | 720p | Second | 3.384 | 3.262 | -0.122 | 4.509 | 4.497 |
| Enhanced + HUD | 720p | Later | 0.984 | 0.990 | +0.006 | 2.459 | 2.468 |
| Enhanced + HUD | 1080p | First | 5.348 | 5.139 | -0.208 | 6.684 | 6.890 |
| Enhanced + HUD | 1080p | Second | 3.375 | 3.176 | -0.200 | 4.338 | 4.016 |
| Enhanced + HUD | 1080p | Later | 0.980 | 0.944 | -0.036 | 2.457 | 2.400 |

## Change from dev.010

Both runs used the same six scenarios. All 12 combinations of layout, host geometry and resolution kept the same cell pitch. Values below compare Adaptive medians across the two runs. Process timing varies between runs, including for Standard. The final column shows how the difference between Adaptive and Standard changed, using unrounded medians.

| UI | Resolution | Open | dev.010 Adaptive | dev.011 Adaptive | Adaptive change | Standard change | Change in gap |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: |
| GAMMA | 720p | First | 5.073 | 5.370 | +0.298 | -0.146 | +0.443 |
| GAMMA | 720p | Second | 3.182 | 3.089 | -0.094 | -0.025 | -0.068 |
| GAMMA | 720p | Later | 0.884 | 0.854 | -0.030 | -0.011 | -0.019 |
| GAMMA | 1080p | First | 5.412 | 5.224 | -0.188 | -0.127 | -0.062 |
| GAMMA | 1080p | Second | 3.104 | 3.030 | -0.074 | -0.220 | +0.146 |
| GAMMA | 1080p | Later | 0.856 | 0.828 | -0.028 | -0.024 | -0.004 |
| SOTA | 720p | First | 5.259 | 5.142 | -0.116 | -0.209 | +0.092 |
| SOTA | 720p | Second | 3.147 | 3.102 | -0.046 | +0.050 | -0.096 |
| SOTA | 720p | Later | 0.880 | 0.850 | -0.030 | -0.014 | -0.016 |
| SOTA | 1080p | First | 5.298 | 5.150 | -0.148 | -0.180 | +0.032 |
| SOTA | 1080p | Second | 3.092 | 3.001 | -0.090 | -0.091 | +0.000 |
| SOTA | 1080p | Later | 0.872 | 0.833 | -0.039 | -0.018 | -0.020 |
| Enhanced + HUD | 720p | First | 5.371 | 5.248 | -0.122 | -0.159 | +0.036 |
| Enhanced + HUD | 720p | Second | 3.316 | 3.262 | -0.053 | +0.025 | -0.078 |
| Enhanced + HUD | 720p | Later | 1.015 | 0.990 | -0.024 | -0.026 | +0.002 |
| Enhanced + HUD | 1080p | First | 5.188 | 5.139 | -0.048 | +0.120 | -0.168 |
| Enhanced + HUD | 1080p | Second | 3.154 | 3.176 | +0.022 | -0.014 | +0.036 |
| Enhanced + HUD | 1080p | Later | 0.972 | 0.944 | -0.028 | -0.010 | -0.019 |

## Reproduce

Run from the project root with GAMMA set to the folder containing mods. Omit sota if the optional UI Rework reference is unavailable.

```sh
python3 tests/opening.py "$GAMMA" --trials 60 --items 60 --hosts stock hud sota > /tmp/it-opening.csv
```

[Runner](opening.py) · [LuaJIT fixture](opening.lua) · [Profile harness](profile.lua) · [dev.010 results](opening-dev.010.md)
