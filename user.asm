; USER AREA for CP/M2 on Altair - with VDM-1 console.
; Based on Lifeboat USER.ASM Version 5.0 of July 23, 1981.
; Copyright (C) 1981 Lifeboat Associates (original).

; Console output goes to the 88-2SIO serial port AND to a
; Processor Technology VDM-1 (64x16 memory-mapped display).
; Console input stays on the serial port.

; VDM-1 features: printable chars, CR, LF, BS, TAB (8),
; software scroll, ^Z (1AH) clears screen, block cursor
; (bit 7 = inverse video on the cursor cell).

; To make room in the 512-byte USER AREA, the ETX/ACK and
; XON/XOFF printer handshaking of the original was removed.
; LPT: now goes straight to the PTR driver (with nulls).
; The HSTYPE byte is kept in the data area but ignored.

; Source assembles with CP/M ASM.COM and with z80asm -8.

; Change MSIZE to the desired CP/M memory size in K.
MSIZE	EQU	48		; This system

; These equates are automatically changed by MSIZE.
BIOS	EQU	(MSIZE*1024)-900H ; Memory location of BIOS
USER	EQU	BIOS+500H	; and of this USER AREA
OFFSET	EQU	2580H-USER	; To overlay SYSGEN image

; Misc standard equates.
IOBYT	EQU	3		; Storage location
CR	EQU	0DH		; Carriage return.
LF	EQU	0AH		; Line feed.
BS	EQU	08H		; Back space.
TAB	EQU	09H		; Horizontal tab.
CLS	EQU	1AH		; ^Z clears the VDM screen.

; VDM-1 equates. VDMPG is the high byte of the 1K
; framebuffer (CCH = CC00H). VDMPRT is the VDM-1 display
; control port (scroll offset); set to match its DIP
; switches (C8H here, FEH on a Sol-20 style setup).
VDMPG	EQU	0CCH		; Framebuffer page
VDMBAS	EQU	VDMPG*256	; Framebuffer start
VDMEPG	EQU	VDMPG+4		; Page just past framebuffer
VDMPRT	EQU	0C8H		; Display control port
VCOLS	EQU	64		; Characters per line

; Hardware equates for Altair 88-2SIO using
; active HIGH hardware as used in CONFIG.COM Terminal #0.

; Hardware equates for console input (TTY).
TISPT	EQU	16		; "1" TTY input status port
TDAMSK	EQU	1		; "2" Data available mask
TDAFLG	EQU	1		; "3" Hardware active HIGH
TDIPT	EQU	17		; "4" TTY data input port

; Hardware equates for console output (TTY).
TOSPT	EQU	16		; "5" TTY output status port
TBEMSK	EQU	2		; "6" Tx buffer empty mask
TBEFLG	EQU	2		; "7" Hardware active HIGH
TDOPT	EQU	17		; "8" TTY data output port

; Hardware equates for printer output (PTR).
POSPT	EQU	18		; "9" PTR output status port
PBEMSK	EQU	2		; "A" Tx buffer empty mask
PBEFLG	EQU	2		; "B" Hardware active HIGH
PDOPT	EQU	19		; "C" PTR data output port

; Hardware equates for PTR input (CRT: console input).
PISPT	EQU	18		; "D" PTR input status port
PDAMSK	EQU	1		; "E" Data available mask
PDAFLG	EQU	1		; "F" Hardware active HIGH
PDIPT	EQU	19		; "G" PTR input data port

HAND	EQU	0FFH		; "H" Handshaking (ignored)
DEFIOB	EQU	0		; "I" Default IOBYT
NULLS	EQU	0		; "J" Printer nulls


	ORG	USER		; Start of USER AREA

; JUMP TABLE - Jumps MUST remain here in same order.
CINIT	JMP	CINITR		; Cold boot init
WINIT	JMP	WINITR		; Warm boot init
CONST	JMP	UCONST		; Console status
CONIN	JMP	UCONIN		; Console input
CONOUT	JMP	UCONOUT		; Console output
LIST	JMP	ULIST		; Printer output
PUNCH	JMP	TTYOUT		; Punch output to serial
READER	JMP	UCONIN		; Reader input to console
LISTST	JMP	ULISTST		; Printer status

; This 8 byte data area used externally MUST remain.
LENUA:	DW	USRLEN		; Length of USER AREA
USRIOB:	DB	DEFIOB		; "I" Initial IOBYT
HSTYPE:	DB	HAND		; "H" Handshaking type
NULLOC:	DB	NULLS		; "J" Printer nulls
	DB	0,0,0		; Reserved

; These routines use IOBYT to select CP/M CONSOLE and LIST.

UCONST:
	LDA	IOBYT
	CALL	DEVSEL
	DW	TTYIST		; TTY:
	DW	PTRIST		; CRT:
	DW	TTYIST		; BAT:
	DW	TTYIST		; UC1:

UCONIN:
	LDA	IOBYT
	CALL	DEVSEL
	DW	TTYIN		; TTY:
	DW	PTRIN		; CRT:
	DW	TTYIN		; BAT:
	DW	TTYIN		; UC1:

UCONOUT:
	LDA	IOBYT
	CALL	DEVSEL
	DW	VIDOUT		; TTY: serial + VDM-1
	DW	PTROUT		; CRT:
	DW	VIDOUT		; BAT:
	DW	VIDOUT		; UC1:

ULIST:
	LDA	IOBYT
	RLC			; Rotate LIST selection
	RLC			; bits to 0,1
	CALL	DEVSEL
	DW	TTYOUT		; TTY: serial only
	DW	PTROUT		; CRT:
	DW	NULLOUT		; LPT: PTR with nulls
	DW	TTYOUT		; UL1:

ULISTST:
	LDA	IOBYT
	RLC
	RLC
	CALL	DEVSEL
	DW	TTYOST		; TTY:
	DW	PTROST		; CRT:
	DW	PTROST		; LPT:
	DW	TTYOST		; UL1:

DEVSEL:
	; Select routine from table of caller.
	ANI	3		; Mask IOBYT and
	RLC			; mult times 2.
	MOV	E,A
	MVI	D,0
	POP	H		; Get addr of table
	DAD	D		; and add index.
	MOV	E,M
	INX	H
	MOV	D,M
	XCHG
	PCHL			; and transfer control.

; Console Physical Drivers

TTYIST:
	XRA	A
	IN	TISPT		; "1" Read status port
	CMA
	ANI	TDAMSK		; "2"
	XRI	TDAFLG		; "3"
	RZ			; No key was pressed
	MVI	A,0FFH		; Char is ready
	RET

TTYIN:
	CALL	TTYIST
	JZ	TTYIN
	XRA	A
	IN	TDIPT		; "4" Read data port
	ANI	7FH		; Strip parity
	RET

TTYOST:
	XRA	A
	IN	TOSPT		; "5" Read status port
	CMA
	ANI	TBEMSK		; "6"
	XRI	TBEFLG		; "7"
	RZ			; Not ready
	MVI	A,0FFH		; Ready for output
	RET

TTYOUT:
	; Serial output char from register C.
	CALL	TTYOST
	JZ	TTYOUT
	MOV	A,C
	OUT	TDOPT		; "8" Output char
	RET

; Printer Physical Drivers

PTROST:
	XRA	A
	IN	POSPT		; "9" Read status port
	CMA
	ANI	PBEMSK		; "A"
	XRI	PBEFLG		; "B"
	RZ			; Printer busy
	MVI	A,0FFH		; Ready to print
	RET

PTROUT:
	CALL	PTROST
	JZ	PTROUT
	MOV	A,C
	OUT	PDOPT		; "C" Output char
	RET

PTRIST:
	XRA	A
	IN	PISPT		; "D" Read status port
	CMA
	ANI	PDAMSK		; "E"
	XRI	PDAFLG		; "F"
	RZ			; No char avail
	MVI	A,0FFH
	RET

PTRIN:
	CALL	PTRIST
	JZ	PTRIN
	XRA	A
	IN	PDIPT		; "G" Read data port
	ANI	7FH		; Strip parity
	RET

NULLOUT:
	; Printer output with nulls after CR.
	CALL	PTROUT		; Print the char.
	CPI	CR		; Was it a CR?
	RNZ
	LDA	NULLOC		; Number of nulls
	MOV	B,A
	ORA	A
	RZ			; None
	MVI	C,0
NLOOP:
	CALL	PTROUT		; Print a null,
	DCR	B
	JNZ	NLOOP
	MVI	C,CR		; Restore CR to C.
	RET

; VDM-1 Console Driver
; VIDOUT: char in C to serial, then to the VDM-1.
; VIDEO:  char in C to the VDM-1 only.
; Both preserve BC, DE, HL; A is destroyed.
; The cursor is kept as a framebuffer pointer (VPTR):
; column = low 6 bits, row start = pointer AND FFC0H.

VIDOUT:
	CALL	TTYOUT		; Serial first
VIDEO:
	PUSH	H
	PUSH	D
	PUSH	B
	LHLD	VPTR		; HL = cursor cell
	MOV	A,M		; Remove cursor
	ANI	7FH
	MOV	M,A
	MOV	A,C
	ANI	7FH		; Strip parity
	CPI	CR
	JZ	VCR
	CPI	LF
	JZ	VLF
	CPI	BS
	JZ	VBS
	CPI	TAB
	JZ	VTAB
	CPI	CLS
	JZ	VCLS
	CPI	' '
	JC	VDONE		; Ignore other controls
	MOV	M,A		; Store printable char
VADV:
	INX	H		; Advance cursor
	MOV	A,L
	ANI	VCOLS-1
	JNZ	VDONE		; Still on same line
	JMP	VCHK		; Wrapped: check bottom

VTAB:
	MOV	A,L		; Move to column 8n+7
	ORI	7
	MOV	L,A
	JMP	VADV		; and advance one

VCR:
	MOV	A,L		; Column 0
	ANI	0FFH-(VCOLS-1)
	MOV	L,A
	JMP	VDONE

VBS:
	MOV	A,L
	ANI	VCOLS-1
	JZ	VDONE		; Already at column 0
	DCX	H
	JMP	VDONE

VLF:
	LXI	D,VCOLS		; Down one line
	DAD	D
VCHK:
	MOV	A,H		; Past the bottom?
	CPI	VDMEPG
	JC	VDONE		; No
	PUSH	H		; Save new cursor
	LXI	H,VDMBAS+VCOLS	; Scroll rows 1-15 up
	LXI	D,VDMBAS
VSCL:
	MOV	A,M
	STAX	D
	INX	H
	INX	D
	MOV	A,H
	CPI	VDMEPG
	JNZ	VSCL
	XCHG			; HL = start of last row
	CALL	VFILL		; Blank it
	POP	H
	LXI	D,0FFFFH-VCOLS+1 ; Cursor back up one line
	DAD	D
	JMP	VDONE

VCLS:
	LXI	H,VDMBAS	; Blank whole screen
	CALL	VFILL
	LXI	H,VDMBAS	; Home cursor
VDONE:
	MOV	A,M		; Show cursor
	ORI	80H
	MOV	M,A
	SHLD	VPTR
	POP	B
	POP	D
	POP	H
	RET

VFILL:
	; Fill with spaces from HL to end of screen.
	MVI	M,' '
	INX	H
	MOV	A,H
	CPI	VDMEPG
	JNZ	VFILL
	RET

VPTR:	DW	VDMBAS		; Cursor address

WINITR:
	; Any warm boot initialization goes here.
	DB	0,0,0		; Patch room
	RET

CINITR:
	; Hardware initialization on cold boot.
	LDA	USRIOB		; Load initial IOBYT
	STA	IOBYT		; and store.
	XRA	A		; VDM-1: scroll offset 0
	OUT	VDMPRT
	MVI	C,CLS		; Clear screen, home cursor
	CALL	VIDEO
	DB	0,0,0		; Patch room

	; Initialization string for terminal #8
	; of length "L" usually begins at "S" below.
	; In this case, initialization is for 88-2SIO.
STRING:				; "S"
	MVI	A,3		; RESET 6850
	OUT	16		; PROGRAM FOR 8 BITS
	OUT	18
	MVI	A,15H		; 1STOP,NOPARITY, 16X CLOCK
				; NOTE: 2 STOP BITS=11H
	OUT	16
	OUT	18
	IN	17		; CLEAR
	IN	17		; INPUT
	IN	19		; BUFFER
	IN	19
	RET			; DONE

STRLEN	EQU	$-STRING	; "L"

USRLEN	EQU	$-USER		; Length of USER AREA

	END
