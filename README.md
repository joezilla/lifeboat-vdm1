# lifeboat-vdm

A VDM-1 console for Lifeboat CP/M 2.2 on the Altair (48K system).

`user.asm` replaces the Lifeboat **USER AREA**, the 512-byte block of pluggable I/O
drivers at `BIOS+500H`. Console output goes to the 88-2SIO serial port (10H/11H) and
also to a Processor Technology VDM-1 (64x16, framebuffer `CC00H`, control port `C8H`).
Console input stays on serial.

The VDM-1 handles:
- printable characters, with line wrap at column 64
- CR, LF, BS and TAB
- software scrolling
- `^Z` (1AH), which clears the screen and homes the cursor
- a block cursor (bit 7 = inverse video)
- VT52/H19 escape sequences:

  | Sequence | Action |
  |---|---|
  | `ESC Y` row+32 col+32 | move the cursor (rows past 15 go to row 15; a column past 63 leaves the cursor at column 0) |
  | `ESC H` | home |
  | `ESC E` | clear the screen and home |
  | `ESC J` | erase to end of screen |
  | `ESC K` | erase to end of line |

  Other `ESC x` pairs are swallowed. Writing the bottom-right cell wraps and scrolls,
  as on a teletype. Software written for VT52 or H19/Z19 cursor addressing on a 64x16
  screen will work. The ADM-3A codes (`ESC =`, `^K`, `^L`, `^^`) are not handled: the
  USER AREA has 2 bytes to spare and they need about 32. Use `JXROM` (below) to get
  them. VT100/ANSI (`ESC [`) is not supported, and 80x24 programs are clipped.

## Using a JX monitor ROM instead (`JXROM`)

If the machine has a JX monitor ROM at `E000H` (JX's `config.mk.rom`, e.g. on an
88-2SIOJP board), set `JXROM EQU TRUE` in `user.asm`. The VDM-1 driver is then
left out, and the console calls the one in the ROM through its jump table:

| Address | Entry | Use |
|---|---|---|
| `E00FH` | video out | char in C, to the VDM-1 only |
| `E012H` | video init | reset the VDM-1, clear, home (called at cold boot) |

Both preserve BC, DE and HL, like the built-in driver, and support the same VT52
escapes, `^Z` and cursor. The ROM's driver also handles the Lear Siegler ADM-3A codes
(`ESC =` row+32 col+32, `^K` up, `^L` right, `^^` home), so programs installed for an
ADM-3A or Kaypro terminal work too. The USER AREA drops from 01FEH to 0112H, leaving 236
bytes free.

Requirements:
- **`MSIZE` ≤ 50.** The ROM keeps its cursor and escape state in its data
  segment at `CB00H`, just below the VDM-1 framebuffer, which CP/M must leave
  alone. RAM must run from `0000H` through `CBFFH`; nothing is needed above the
  framebuffer.
- **The ROM's port settings must fit the hardware.** The ROM's `VIDEO_CTRL`, not
  `VDMPRT`, now sets the VDM-1 control port.

At cold boot `CINITR` checks for a `JMP` opcode at both entries. If either is
missing (no ROM), console output stays serial-only rather than jumping into
empty memory. With `JXROM EQU FALSE` (the default) the build is the same as
before, and no ROM is needed.

To make room, the original ETX/ACK and XON/XOFF printer handshake and the printer
nulls after CR were removed. `LPT:` now goes straight to the PTR driver. `PUNCH` goes to serial only. The jump table and the 8-byte data area
(`LENUA`/`USRIOB`/`HSTYPE`/`NULLOC`) are unchanged (`HSTYPE` and `NULLOC` are ignored), so CONFIG and SAVEUSER still work.

`orig/USER.ASM` is the untouched file from `LIFEBOAT-CPM22-48K-ORIG.DSK`.

## Memory map (MSIZE=48)

| Address     | Contents                                            |
|-------------|-----------------------------------------------------|
| B700H       | BIOS                                                |
| BBFFH       | MODE byte                                           |
| BC00H-BDFFH | USER AREA (this code, 01FEH bytes; 0112H with JXROM) |
| BE00H-BFFFH | BIOS buffers and directory data (not loaded code)   |
| CC00H-CFFFH | VDM-1 framebuffer                                   |

## Build

    make          # -> build/user.hex; fails if the code passes 512 bytes
    make cpm      # CR/LF + ^Z copies in build/cpm/ (USER.ASM, USER.HEX) for a CP/M disk

The assembler is z80asm from z80pack (`../z80pack/z80asm/z80asm`). The source also
assembles with CP/M `ASM.COM`.

## Install

1. Get `USER.HEX` onto the CP/M disk. Either write it into the image, or at the
   console run `PIP USER.HEX=CON:`, paste the hex records, and end with `^Z`.
2. `DDT USER.HEX` loads the records straight over the live USER AREA at BC00H.
   Check the result, then `G0`.
3. `SAVEUSER`, then press CR. This writes the MODE sector and the 4 USER AREA
   sectors to drive A.
4. Cold boot (FF00H).

The alternative is the SYSGEN procedure from the Lifeboat User's Notes:
`SYSGEN` (source A), `SAVE 40 CPM48.COM`, `DDT CPM48.COM`, `IUSER.HEX`,
`R6980`, `^C`, `SYSGEN` (destination A).

## Test (BitsBy8)

Profile `IMSAI 8080 CPM-VDM1@1.0.3`: 88-2SIO at 10H, VDM-1 at CC00H, 88-DCDD at 08H,
boot PROM at FF00H. Its VDM `dstatPort` is FEH, so `OUT C8H` is a no-op there; set
`VDMPRT` to match real hardware.

Dumping `CC00H` in DDT scrolls the screen while you read it. Copy the framebuffer
first and dump the copy: `MCC00,CFFF,2000` then `D2000,23FF`.
