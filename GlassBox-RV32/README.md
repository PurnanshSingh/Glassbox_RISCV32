# GlassBox-RV32

**How much can a debugger trust a processor's account of a register fault?**

A bit flips in x1 at cycle 2. The processor catches it at cycle 11 and blocks the write. A second flip has damaged the register's history, so the diagnostic record points to cycles 9–11. The processor halted correctly, but a debugger following that record would miss the fault.

GlassBox-RV32 is a single-cycle, 32-bit RISC-V research core that checks the history it uses to date register faults. This repository compares five Verilog designs, from a parity-only core to a protected three-bit history per writable register.

[Read the project paper](paper/GlassBox-RV32.pdf) · [Explore the experiment data](results/) · [Run the tests](#run-the-tests) · [Inspect the layouts](physical/)

| A · Parity | B · Write timestamp | C · Access timestamp | D · Epoch | E · GlassBox |
|:---:|:---:|:---:|:---:|:---:|
| [![A full layout](paper/figures/gds/GDS-A.png)](paper/figures/gds/GDS-A.png) | [![B full layout](paper/figures/gds/GDS-B.png)](paper/figures/gds/GDS-B.png) | [![C full layout](paper/figures/gds/GDS-C.png)](paper/figures/gds/GDS-C.png) | [![D full layout](paper/figures/gds/GDS-D.png)](paper/figures/gds/GDS-D.png) | [![E full layout](paper/figures/gds/GDS-E.png)](paper/figures/gds/GDS-E.png) |

*Final SKY130HD layouts rendered in KLayout from the selected GDSII files. Each view spans 1,560 µm per side. Select an image to inspect it.*

## What changed

D and E remember whether a register was checked in the current or previous epoch. D stores two bits per register. E uses three legal codes, each two bits away from the others. Flipping one bit in a legal code always produces an invalid code. When an instruction uses that source, E flags the metadata error, blocks writes, and withholds the interval.

<p align="center"><img src="docs/images/03-fault-outcomes.png" width="670" alt="The cycle 2 fault lies outside the corrupted estimate. Of 1,116 paired combined faults, D returned 558 misleading intervals. E rejected every damaged label."></p>

In **1,116 matched trials per design** with both data and history corruption, D issued 744 intervals. Of those, 558 excluded the injected cycle. GlassBox withheld all 1,116 estimates, including 186 cases where D's estimate would have contained the fault. This protects the diagnosis at the cost of availability. Neither design repairs the corrupted data.

[Trace the x1 example](docs/architecture.md#one-fault-two-diagnoses) · [Inspect the matched counts](results/metadata_summary.csv)

## Results with intact history

All five cores detected **7,936 of 7,936** scheduled single-bit data faults per design. All 39,680 paired controls passed. The following comparison uses eight-cycle epochs in D and E.

| Design | History bits | Bounds available | Matched width¹ (cycles) | Cell area (mm²) | Est. power (mW) |
|---|---:|---:|---:|---:|---:|
| [A · Parity](rtl/variants/rv32_programmable_cpu.v) | 0 | — | — | 0.8594 | 33.63 |
| [B · Write timestamp](rtl/variants/rv32_b.v) | 1,023 | 100% | 16.222 | 0.9342 | 37.04 |
| [C · Access timestamp](rtl/variants/rv32_c.v) | 1,023 | 100% | 5.933 | 0.9228 | 36.10 |
| [D · Epoch](rtl/variants/rv32_d.v) | 62 | 70.31% | 9.222 | 0.8769 | 33.94 |
| [E · GlassBox](rtl/variants/glassbox_rv32.v) | 93 | 70.31% | 9.222 | 0.8787 | 33.82 |

¹ Mean width on the same [5,580 trials](results/same_trials.csv) with an interval in B–E. A provides detection only. Area and power cover the whole selected implementation at a 50 ns constraint. See [physical measurements](results/physical.json).

C gave the tightest bounds. E used **90.91% fewer history bits** and **4.78% less cell area** than C. D and E lost the same 2,356 bounds to expiration. The physical builds underwent different repairs, so the small D–E area difference cannot isolate the cost of protection.

## Run the tests

From the repository root, use Python 3.11 or newer. The first three checks need only the standard library. On Windows, use `python` if `python3` is unavailable.

```sh
python3 scripts/verify.py
python3 scripts/audit.py
python3 scripts/check_layouts.py
```

With Icarus Verilog and `vvp` on PATH, run the quick suite or include both independent injection campaigns.

```sh
python3 scripts/test.py
python3 scripts/test.py --full
```

To rerun the nine matched simulation jobs with Vivado XSim, set `VIVADO_BIN` to your Vivado bin directory or use a Vivado shell.

```sh
python3 scripts/campaign.py
```

The runner writes to `build/campaign/` and compares every CSV field with the archived results. To run only the protected design, append `E`. [Verification and experiment guide](results/README.md)

## Repository guide

| Path | Contents |
|---|---|
| [rtl/](rtl/) | Shared datapath, diagnostics and five processor variants |
| [tb/](tb/) | Unit tests, integration tests, fault vectors and matched testbench |
| [scripts/](scripts/) | Simulation runners, result validation and analytical checks |
| [results/](results/) | Trial records, summaries and an [offline interactive report](results/report.html) |
| [physical/](physical/) | OpenROAD configurations, constraints, repair scripts and GDS provenance |
| [paper/](paper/) | Five-page project manuscript, LaTeX and GDS renders |

## Scope

The campaign forces a dependent read on one source port. It does not estimate real-world failure rates, establish full ISA compliance or cover arbitrary multi-bit upsets. The physical results are tool estimates. The project used an accelerated LVS comparison with custom simplification. Independent signoff and silicon measurement remain open.

**Purnansh Singh** · Student, SRM Institute of Science and Technology, Kattankulathur, India

Independent portfolio project · [Design walkthrough](docs/architecture.md) · [Manuscript status](paper/README.md)
