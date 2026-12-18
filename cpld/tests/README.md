# CPLD regression tests

Run from the repository root with GNU Make and a POSIX shell. The default
simulator is Icarus Verilog (`iverilog` and `vvp`). Use `SIM=modelsim` with
`vlib`, `vlog` and `vsim` on PATH. Each test runs `cpld/rtl/top.v` in a
separate simulation, independent of the experimental bench in `cpld/tb`.

```sh
make -C cpld/tests
make -C cpld/tests gs_bus
make -C cpld/tests ym_read VCD=1
make -C cpld/tests SIM=modelsim
make -C cpld/tests SIM=modelsim ym_read VCD=1
make -C cpld/tests clean
```

To make ModelSim the default locally, put `SIM = modelsim` in
`cpld/tests/Makefile.local`. Override it with `SIM=icarus` on the command line.

Use `-j4` for parallel runs. Make continues with the remaining tests after
a failure and returns a nonzero exit code if any test fails. With `VCD=1`,
open `cpld/tests/build/<test>.vcd` to inspect the DUT signals.

| Test | Coverage |
| --- | --- |
| `gs_bus` | Bidirectional transfers, port selection, flag release and interrupt acknowledge |
| `gs_flags`, `gs_matrix` | Overlapping ZX and GS cycles, then the flag truth table with forced internal events |
| `gs_memory` | ROM and RAM windows, page mirrors and 1/2 MiB bank coverage |
| `gs_interrupt`, `clocks` | Interrupt period, pulse width, reset, clock phases and volume counter |
| `ym_read` | YM reads across ZX timings and AYtest02 detection at 125 clock offsets |
| `ym_write`, `saa_write` | Commands, data, chip selection, setup and hold across eight sequencer slots |
| `ports`, `config_ports` | Bus release, address aliases, masked /IORQ and ROM lock |
| `dac` | GS volume and sample writes, conversion and all four DAC output streams |
| `soundrive`, `covox`, `beeper` | Port decoding, enable bits, GS overlap and reset |

## Bus timing

`zx_timing(speed, skew)` in `common.svh` sets the timing for subsequent ZX
cycles. The default is `ZX_14` with zero skew. All times below are in ns.
The read sample is relative to the falling edge of /RD. The setup check
measures how long the data has been stable at that point.

| Profile | /RD or /WR width | Request period | Read sample | Setup |
| --- | ---: | ---: | ---: | ---: |
| `ZX_3M5` | 714.286 | 3142.857 | 571.429 | 50 |
| `ZX_7` | 357.143 | 1571.429 | 285.714 | 30 |
| `ZX_14` | 178.571 | 785.714 | 142.857 | 12 |
| `ZX_14_STRETCHED` | 321.426 | 1071.429 | 281.426 | 12 |

YM, SAA, GS, SounDrive, Covox and beeper tests sweep these profiles with /IORQ
10 ns early, aligned and 10 ns late relative to /RD or /WR. The same skew
applies to GS I/O, which follows the 16 MHz `gclk` output. ZX write data
arrives 10, 20 or 30 ns before /WR falls and is held for 1 ns after both
strobes end. YM and SAA writes start 250 ps either side of both `clk32`
edges in each of the eight sequencer slots.

`ym_read` models a 200 ns response, except for the unstretched 14 MHz
profile which uses a synthetic fast device (80 ns). A 200 ns device would
miss that profile's deadline. The separate AYtest02 replay keeps its
original stretched cycles and 200 ns response. These are RTL stimuli.
They do not execute the TAP or model physical delays, slew rate or noise.

## Adding tests

To add a test, name the module after its `.sv` file, use a 1 ns time unit
with 1 ps precision and include `common.svh` inside the module. Use
`$fatal(1, ...)` for failures and `$finish(0)` after the last check.
