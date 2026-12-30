# FIJ: Fault-Injection IP for an IoT SoC on Xilinx Zynq-7000

VHDL IP that injects **controlled, reproducible faults** into a data stream, used to measure how well a secure
IoT node detects corrupted frames. Target: **ZedBoard (Zynq-7000)**, Vivado/Vitis 2023.2.

Team project (3 people), ENSIT, 2026. The IP is one of the 10 blocks of a shared secure IoT SoC.

## Where it sits in the system

```mermaid
flowchart LR
    SRC[Source<br/>TGEN / SPI / DMA] --> MUX[MUX] --> FIJ[FIJ<br/>fault injector] --> FILT[FILT] --> ANOM[ANOM] --> RLE[RLE] --> DMA[DMA → DDR]
    FIJ -. "event bus / irq" .-> EVT[EVT]
    CPU[ARM Cortex-A9<br/>driver] -- "AXI4-Lite" --> FIJ
```

When it is not armed, the FIJ is **fully transparent**: frames pass through unchanged.

## Features

- **6 fault types** on TPF frames: bit flip, word deletion, word duplication, delay, MAGIC corruption and truncation.
- **Deterministic targeting** (frame and word index) or **pseudo-random targeting** from a seed, so every scenario can be reproduced.
- **Protected arming:** a key is required, and the configuration is locked while the IP is armed, so no fault can be injected by accident.
- **Interfaces:** AXI4-Lite for configuration (32-bit registers), AXI4-Stream (32-bit) for data in and out, at **100 MHz**. The AXI4-Stream protocol is respected under back-pressure.
- **Observability:** a `LAST_INJ` register, an event bus output and an interrupt to the CPU.
- **C driver** (`driver/`) and a **fault campaign** application (`campaign/`) that builds the fault → detection coverage matrix. The campaign can also run on a PC with stub drivers (`campaign/test_pc/`).

## Verification

- **Test plan:** 37 tests, written before the RTL, with the expected detection for each fault. See [`doc/test_plan.md`](doc/test_plan.md).
- **Self-checking VHDL-2008 testbench** (`tb/tb_tp_10_fij.vhd`):
  - AXI4-Lite master model;
  - AXI4-Stream source and sink models with random back-pressure;
  - frame monitors and expected-output files (`tb/vectors/`).
- **Current results with GHDL 4.1:** `RESULTAT : PASS`.
  - **52 checks passed, 0 failed.** These cover register tests R-01 to R-06 and functional tests F-01 to F-03.
  - In transparency mode, **1,000 frames** came out with **0 differences**.

```bash
sim/run_ghdl.sh
```

## Repository layout

```
rtl/         tp_10_fij.vhd — the IP (AXI4-Lite registers + AXI4-Stream fault pipeline)
tb/          self-checking testbench + input/expected frame vectors
driver/      register map (tp_regs_10.h) and C driver (tp_10.c)
campaign/    fault campaign (board and PC versions) + coverage-matrix extraction script
doc/         functional specification and test plan (French)
framework/   shared interfaces and verification models of the SoC, provided by the course
sim/         GHDL simulation script
```

`framework/` contains the common files that every block of the SoC uses: the shared package, the AXI4-Lite register core, the AXI4-Stream register slice, the bus models and the C headers. They are included so that the IP can be simulated on its own.

## Tech stack

VHDL-2008 · AXI4-Lite / AXI4-Stream · Xilinx Zynq-7000, Vivado/Vitis 2023.2 · GHDL · C (bare-metal driver) · Python
