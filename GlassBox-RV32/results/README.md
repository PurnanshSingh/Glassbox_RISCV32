# Reproducing the fault experiments

[Overview](../README.md) · [Architecture](../docs/architecture.md) · [Physical results](physical.json)

Open [report.html](report.html) locally after cloning. It is an offline snapshot and uses relative links to the CSVs. GitHub may show the HTML source in its file viewer.

## Three levels of verification

Run these from the repository root. Python scripts use only the standard library. Tested with Python 3.11 on Windows and Python 3 on Linux. Keep assertions enabled.

| Command | What it does |
|---|---|
| `python3 scripts/verify.py` | Checks source and CSV digests, reconstructs every schedule, validates the recorded outcomes and compares all four summary CSVs. |
| `python3 scripts/audit.py` | Checks the epoch model, enumerates code distances, replays rejection of D code 11 and computes relative physical costs. |
| `python3 scripts/check_layouts.py` | Checks ten metric extracts, image digests, die areas, and C/E history coordinates. |
| `python3 scripts/test.py` | Runs 14 unit and five integration benches using Icarus Verilog 12 and vvp. |
| `python3 scripts/test.py --full` | Adds the standalone E campaign and enables the full campaign inside the D bench. Both sets of 7,936 rows are checked against the archive. |
| `python3 scripts/campaign.py` | Executes all nine Vivado XSim jobs in temporary workspaces. Writes logs and CSVs under build/campaign and compares the rows with this snapshot. |

For Ubuntu install Icarus with `sudo apt-get install iverilog`. For Vivado, use a shell with `xvlog`, `xelab` and `xsim` available or specify the bin directory. The Windows run used Vivado 2025.1. For example, in PowerShell run

```powershell
$env:VIVADO_BIN = "C:\Xilinx\2025.1\Vivado\bin"
python scripts/campaign.py D E --workers 2
```

The [matched testbench](../tb/campaign/campaign_tb.v) expects macros. The runner reads them from each job's manifest and builds a temporary wrapper. Each manifest preserves the hash of every original Verilog input, the dataset, and every result file. Paths were remapped to the repository structure. Only the experiment summaries from simulator logs are retained. These hashes check consistency within this snapshot.

## Experiment matrix

| Job | Tests | Files |
|---|---|---|
| A, B, C | Main delay schedule and immediate reads | data.csv, immediate.csv |
| D, E | Eight-cycle history, same two schedules, phase sweep and history corruption | data.csv, immediate.csv, balanced.csv, metadata.csv |
| D4, E4, D16, E16 | Four- or sixteen-cycle history | data.csv, balanced.csv |

Each main or balanced run pairs 7,936 single-bit injections with controls. The [vectors](../tb/campaign/fault_dataset.mem) contain six bytes per row in order of register, bit, write cycle, validation cycle, injection cycle and dependent read. The delay grid is 1, 2, 4, 7, 8, 9, 16 and 32 cycles. The balanced runs distribute validation across cycles 16–31 to cover every epoch phase. Immediate tests use 992 register/bit pairs with zero delay.

The main schedule writes 10 to the target, copies it to another register, flips one stored source bit, then executes a dependent ADDI. Its control should write 11. A protected trial leaves the destination at 10. Silent corruption here refers only to this observed destination. A's detection cycle is inferred from the frozen PC. B–E also check the recorded evidence for three more clocks.

- [summary.csv](summary.csv) covers each schedule. Negative bounds mean unavailable. Containment is conditional on issuance.
- [same_trials.csv](same_trials.csv) compares the same 5,580 rows. Comparing all issued intervals would drop the longer delays only for the epoch monitors.
- [by_delay.csv](by_delay.csv) splits the schedules into 992-trial groups.
- [metadata_summary.csv](metadata_summary.csv) separates intact references, all tested history bits, and the overlapping subset of bits 0 and 1. Do not sum overlapping groups.

The history experiments cross 31 registers, three ages and six phases. The optional data flip is at cycle 2. A label flip occurs just before use. Across all schedules there are 124,000 data injections, 124,000 controls and 7,812 history runs including 2,232 intact references. These include repeated schedules. The [independent audit](../scripts/audit.py) checks the 48 balanced design, length and delay groups. The results cannot predict how often faults occur in real workloads.
