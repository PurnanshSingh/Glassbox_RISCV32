# Physical implementation

[Project overview](../README.md) · [Measured report fields](metrics/) · [All configurations](../results/physical.json)

Each design used the SKY130 high-density library, a 50 ns clock constraint, 5 ns input and output delays, 35% initial core utilization, and a placement density target of 0.55. The recorded timing corner was typical, 25 °C, 1.80 V. The selected builds used different repairs.

| Design | Selected run | Die area (mm²) | Estimated maximum (MHz) | Setup / hold slack (ns) |
|---|---|---:|---:|---:|
| A | optimized_v1 | 2.1930 | 32.5619 | 19.2893 / 0.4676 |
| B | optimized_v4 | 2.3659 | 31.6568 | 18.4113 / 0.4386 |
| C | optimized_v3 | 2.3253 | 30.7285 | 17.4570 / 0.4477 |
| D | optimized_v1 | 2.2246 | 31.5098 | 18.2638 / 0.4511 |
| E | optimized_v3 | 2.2270 | 31.2949 | 18.0459 / 0.4417 |

The estimates come from static timing reports. The clock target was 20 MHz for all designs. The selected reports show zero setup, hold, slew, fanout, capacitance, antenna and KLayout DRC violations. Synthesized-to-final equivalence and the project's accelerated LVS comparison passed. The latter used custom netlist simplification. Standard independent LVS and foundry signoff remain outside these claims.

## Comparing storage

![Equal-scale location maps of C and E](../docs/images/04-physical-placement.png)

These are selected flip-flop origins from [the final DEFs](placement.csv). Each crop spans 750 × 560 µm. C uses 992 timestamp bits and 31 validity bits. E uses three coded bits per writable register. The marks show location. They are symbolic in size.

[Full E layout](../paper/figures/gds/GDS-E.png) · [6× E detail](../paper/figures/gds/GDS-E-detail.png) · [Image manifests](manifests/)

The KLayout renders use a common 1,560 µm square frame. The E detail spans x from 495 to 755 µm and y from 535 to 795 µm. Each JSON records the original GDS digest and image hashes. The repository includes the six paper images. The larger exports and the original GDS, ODB and SPEF files stay outside Git.

## Start a new base build

Run from the repository root on Linux or WSL with Docker available. Use a fresh work directory on the Linux filesystem. This example stages the exact source sets for all five designs and synthesizes E.

```sh
work="$HOME/glassbox-orfs"
python3 physical/prepare.py "$work"
bash physical/flow.sh E synth "$work"
```

To continue the base flow, use `bash physical/flow.sh E finish "$work"`. For other variants, replace E with A, B, C or D. Stage a new destination when you change the RTL. The script copies files, so edits made afterward do not propagate. Each stage may take substantial CPU time and disk space.

[inputs.json](inputs.json) maps repository modules to the names used by the original OpenROAD build. [flow.sh](flow.sh) selects the locally tested ORFS image by digest. Set `ORFS_IMAGE` to override it. The original report identifies OpenROAD 26Q4-2853-g93e80ffb10. Different tool builds can change synthesis, placement and routing.

A fresh synthesis of E with this source set and the pinned image matched the original base netlist byte for byte. The SHA-256 digest of `results/sky130hd/rv32_E/base/1_2_yosys.v` was `a829e357a7f6e726f55e17d0d785f9d0f54c50eb022257c6b2e00bf7fbcd540f`.

## Interpreting the optimized variants

The script starts a base flow. Reproducing the selected layouts exactly would also require the original checkpoints and repair sequence.

- A and D used 20% slew and capacitance repair margins.
- Later B, C and E runs used 30% margins and additional antenna repair iterations.
- The [v3 ECO](eco_v3/targeted_eco.tcl) strengthened selected drivers. C also split 13 loads from a high-fanout net. The [v4 ECO](eco_v4/targeted_eco.tcl) includes B's additional XNOR changes.

The ECO scripts refer to mapped instance names in particular checkpoints. Inspect the driver types and connectivity before reusing them on a different netlist. They are preserved for inspection and are never applied by the base runner.

The [metric extracts](metrics/) retain selected fields from each run's final report, using the explicit standard-cell area key. The Python checks validate metrics and image hashes. DRC, equivalence, and accelerated LVS flags are saved outcomes from the historical runs.

## Render the stored runs again

If you have the original hierarchy of GDS files, point `layouts` at the directory containing `rv32_A/optimized_v1/6_final.gds` and the other four selected variants. The [renderer](render_gds.py) expects KLayout 0.30.14 with Python bindings. From the repository root run the following with the same ORFS image as the build.

```sh
out=$(mktemp -d)
image=openroad/orfs@sha256:be5461e2aef206922b50193c3535e5812fd91677cacd758efebec71072d9e094
docker run --rm -i --network none -u "$(id -u):$(id -g)" -v "${layouts:?Set layouts to the selected run directory}:/inputs:ro" -v "$out:/out" --entrypoint /opt/orfs-python/bin/python3 "$image" - < physical/render_gds.py
echo "$out"
```
