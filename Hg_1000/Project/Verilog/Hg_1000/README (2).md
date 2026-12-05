# ZIS CPU - Verilog Implementation

## Architecture

ZIS (Zero-One Instruction Set) is a minimal CPU with only 2 instructions:
- **MOV dst, src**: Move data from source to destination
- **JMP cond, target**: Jump to target if condition is zero

## Features

- **32-bit data width**
- **15-bit address space** (128KB unified memory-mapped I/O)
- **Single-bit memory**: All device inputs latched by D flip-flops
- **Pure combinational operations**: ALU, logic, comparator outputs directly readable
- **Unified address space**: RAM, ROM, ALU, IO all mapped to same address space
- **User-defined IO protocols**: 16 general-purpose pins for bit-banging any protocol

## Address Map

| Region | Address Range | Size | Type |
|--------|--------------|------|------|
| BIOS ROM | 0x0000-0x00FF | 256 words | Read-only |
| Reserved | 0x0100-0x03FF | - | - |
| Program RAM | 0x0400-0x4FFF | 20K words | Read/Write |
| Data RAM | 0x5000-0x5FFF | 4K words | Read/Write |
| ALU | 0x6000-0x600F | 16 words | MMIO |
| Logic | 0x6010-0x601F | 16 words | MMIO |
| Comparator | 0x6020-0x602F | 16 words | MMIO |
| Registers | 0x6030-0x603F | 16 words | MMIO |
| Reserved | 0x6040-0x60FF | - | - |
| GPIO/System | 0x6100-0x61FF | 256 words | MMIO |
| Reserved/Expansion | 0x6200-0x6FFF | - | - |
| High-speed Buffer | 0x7000-0x70FF | 256 words | MMIO |
| Reserved | 0x7100-0x7FFF | - | - |

GPIO registers:

| Address | Register |
|---|---|
| 0x6100 | GPIO_DIR (1=output, 0=input) |
| 0x6101 | GPIO_OUT |
| 0x6102 | GPIO_IN (read-only) |
| 0x6103 | GPIO_SET (write 1 sets bits) |
| 0x6104 | GPIO_CLR (write 1 clears bits) |

Hard-disk controller registers:

| Address | Register |
|---|---|
| 0x6200 | HD_LBA (external disk address) |
| 0x6201 | HD_DATA (32-bit sector word) |
| 0x6202 | HD_CMD (write 1 to read, 2 to write) |
| 0x6203 | HD_STATUS (0=idle, 1=busy, 2=complete) |

To transfer a word, software writes `HD_LBA`, writes `HD_DATA` for a write,
then writes `HD_CMD`. The controller asserts `HD_CS` and the corresponding
`HD_RD` or `HD_WR` signal until the external device asserts `HD_READY`. A read
captures `HD_DATA` into the `HD_DATA` register. The external device must provide
the actual storage and obey this handshake.

The hard disk controller is mapped at 0x6200-0x6203. The top-level `zis_top`
module also exposes `HD_DATA[31:0]`, `HD_ADDR[31:0]`, `HD_RD`, `HD_WR`,
`HD_READY`, and `HD_CS` as dedicated physical pins. The controller handles the
basic command handshake; the external device still provides the actual storage.

The simulation model in `src/zis_hard_disk_model.v` provides 1024 addressable
32-bit words and is test-only. It is excluded from synthesis and OpenLane. A
real 4GB Flash device must be connected to the physical HD pins by a device-
specific controller or board-level protocol; the current RTL does not claim to
implement Flash timing or capacity.

## File Structure

```
zis_defines.v   - Global definitions and address constants
zis_alu.v       - ALU module (ADD, SUB, logic, comparator)
zis_memory.v    - RAM + BIOS ROM
 zis_io.v        - IO module (buffers and GPIO pins)
 zis_hard_disk.v - Memory-mapped hard-disk bus controller
 zis_hard_disk_model.v - Simulation-only block storage model
zis_core.v      - CPU core (PC, IR, controller, pipeline)
zis_top.v       - Top-level module connecting all components
zis_tb.v        - Testbench
Makefile        - Build automation
```

## Simulation

```bash
# Run simulation
make sim

# View waveforms
make wave

# Clean
make clean
```

### Water Slides Compiler Regression

Run from this directory:

```bash
make run_compiler
```

The root-level `zisc.cpp` reads the fenced sample input/output from `test.txt`,
generates a sparse ZIS RAM image, and the simulator executes it on the CPU. The
sample ABI stores `V`, `E`, `K`, then each edge's `P`, `Q`, and weight starting
at RAM address `0x5000`; the result is written to `0x5FFF`. Edge weights remain
in RAM and are processed by emitted ALU instructions. This is a sample-focused,
graph-specialized compiler rather than a general C compiler. To fit the current
memory and program regions, it limits sample graphs to `V,E <= 200` and `K <= 10`,
and rejects scores outside the signed 32-bit comparator range.

## Design Philosophy

> "If the universe is a computer, its instruction set is MOV + JMP."

- Minimal attack surface for security
- Understandable in one week
- Extensible via MMIO
- User defines their own protocols via bit-banging

## Future Work

- [ ] PPU (Picture Processing Unit) for graphics
- [x] Sample-specialized ZIS compiler for the Water Slides problem
- [ ] Operating system
- [ ] FPGA implementation
- [x] OpenLane flow configuration for tape-out

## OpenLane

The synthesizable top level is `zis_top`; `src/zis_tb.v` and
`src/zis_hard_disk_model.v` are simulation-only. With OpenLane classic
installed, run from this directory:

```bash
flow.tcl -design .
```

The checked-in `config.tcl` supplies the RTL file list, `clk` clock port, and a
10 ns clock period. GDSII and reports are written under `runs/` by OpenLane.
The large register-array memory implementation may require more area than a
small shuttle normally permits; replacing it with technology-specific SRAM is
an implementation decision, not a functional change to the bus interface.
