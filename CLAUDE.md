# CLAUDE.md

Guidance for Claude Code (claude.ai/code) when working in this repository.

## Project Overview

A replacement **USER AREA** for Lifeboat CP/M 2.2 on the Altair (48K system) that adds a
Processor Technology VDM-1 console. Console output goes to the 88-2SIO serial port and to
the VDM-1; console input stays on serial. It is one 8080 source file, `user.asm`, that
assembles to `build/user.hex` at `ORG BC00H`.

`orig/USER.ASM` is the untouched Lifeboat Version 5.0 source (CR/LF, ^Z padded) read from
`LIFEBOAT-CPM22-48K-ORIG.DSK`. Diff against it to see what changed. Do not edit it.

## Build

```bash
make          # -> build/user.hex and build/user.lis; fails if USRLEN > 0200H
make cpm      # CR/LF + ^Z copies (build/cpm/USER.ASM, USER.HEX) for a CP/M disk
make clean
```

The assembler is z80asm from z80pack, expected at `../z80pack/z80asm/z80asm` (override
with `make Z80ASM=...`). Flags: `-8 -e16 -l -fh`. z80asm writes the listing next to the
source, so the Makefile moves it into `build/`.

## Hard constraints

- **512 bytes, no more.** The USER AREA is `BIOS+500H` = BC00H-BDFFH. BE00H and up are BIOS
  buffers and directory data. `make` prints `USRLEN` and fails when it passes 0200H. The
  current driver uses 01FEH, which leaves 2 bytes. Anything new must pay for itself.
- **The jump table and data area are a fixed ABI.** USER+0 holds CINIT, WINIT, CONST, CONIN,
  CONOUT, LIST, PUNCH, READER and LISTST, followed by the 8-byte data area (LENUA, USRIOB,
  HSTYPE, NULLOC, 3 reserved). The BIOS, CONFIG.COM and SAVEUSER all depend on these offsets.
  Never reorder or resize them.
- **Keep it CP/M ASM.COM compatible** as well as z80asm: 8080 mnemonics only, upper case,
  labels of 8 characters or fewer (as in the original), no macros, no `INCLUDE`, no `IF` nesting, and
  `DB`/`DW`/`EQU` only. The file must still assemble on the target machine.
- **Register contract.** Output routines receive the character in C. They preserve BC, DE
  and HL; A may be destroyed (as in stock TTYOUT). `VIDEO` saves and restores HL, DE and BC itself.
- `MSIZE` drives `BIOS`, `USER` and `OFFSET` (`2580H-USER`, the place in the SYSGEN image at
  900H). If you change `MSIZE`, check that the VDM framebuffer (`VDMBAS`) and the CP/M top of
  memory don't overlap.

## Driver layout (user.asm)

- `UCONOUT` device table: TTY:, BAT: and UC1: go to `VIDOUT`. CRT: stays on `PTROUT`.
- `VIDOUT` = `CALL TTYOUT`, then fall into `VIDEO`.
- `VIDEO` keeps one framebuffer pointer, `VPTR`, instead of a row/column pair:
  - column = `L AND 3FH`
  - CR = `L AND 0C0H`
  - LF = `+40H`
  - the bottom of the screen is detected when the high byte reaches `VDMEPG`.

  Scrolling is done in software (copy 960 bytes, then blank the last row). The hardware
  scroll offset is always 0.
- Escape state is one byte, `VESC`, which `VIDEO` reads and clears on every call:
  0 = normal, 1BH = ESC seen, `'Y'` = row next, `'Z'` = column next. The row byte
  points `VPTR` at column 0 of that row, so the column byte only has to OR in the column.
  Handled: `ESC Y r c`, `ESC H`, `ESC E`, `ESC J`, `ESC K`.
- Cursor = bit 7 of the cell at `VPTR` (inverse video). It is cleared on entry and set again
  in `VDONE`.
- `JXROM` (`TRUE`/`FALSE`, plus `NOJX` = its complement, since ASM.COM has no `ELSE`)
  selects between this driver and the one in a JX monitor ROM at `E000H`
  (`JXVOUT` = `E00FH`, `JXVINI` = `E012H`; the ROM's jump table is a fixed ABI). With
  `JXROM`, `VIDOUT` = `CALL TTYOUT`, then `JMP JXVOUT` if `VIDON` is set. `CINITR`
  sets `VIDON` only when both entries hold a `JMP` (C3H) and then calls `JXVINI`.
  The ROM's driver state lives at `CB00H` (JX `config.mk.rom` `DATA_BASE`), just
  below the framebuffer, so `MSIZE` must be ≤ 50.
  `JXROM EQU FALSE` must keep producing a byte-identical image to the plain build.
- `CINITR` (cold boot only) writes `OUT VDMPRT,0` and clears the screen, then falls through to the
  stock 6850 init (`STRING`). WINIT leaves the screen alone.
- Equates to change for other hardware: `VDMPG` (framebuffer page), `VDMPRT` (VDM-1 display
  control port, set by its DIP switches), and the 2SIO port equates.

## Installing / testing

See README.md for both install paths: DDT + SAVEUSER, or SYSGEN with `R6980`. Testing uses
BitsBy8 through the `mcp__fdcplus__*` tools, with profile `IMSAI 8080 CPM-VDM1@1.0.3`
(88-2SIO at 10H, VDM-1 at CC00H with its control port at FEH, 88-DCDD at 08H, boot PROM at
FF00H).

- Snapshot the disk image (`snapshot_disk_image`) before writing to it.
- A transient instance keeps its writes in an overlay. Commit or save it before you destroy
  the instance.
- Commands typed while CP/M is warm-booting or loading a program get lost. Wait for `A>`.
- Dumping CC00H in DDT scrolls the screen you are reading. Copy the framebuffer first
  (`MCC00,CFFF,2000`), then dump `2000`.

## Reference

- `.claude/skills/VDM-1.skill.md` is the VDM-1 programming reference (framebuffer, control
  port, cursor, scrolling), copied from the JX project. Read it before changing the video code.
- Lifeboat CP/M2 User's Notes (USER AREA contract, CONFIG, SAVEUSER, SYSGEN; Appendix B is
  the original USER.ASM):
  https://deramp.com/downloads/altair/software/8_inch_floppy/CPM/CPM%202.2/Lifeboat%20CPM/Lifeboat%20CPM2%20Users%20Notes.pdf
