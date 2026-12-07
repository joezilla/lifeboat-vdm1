# Lifeboat CP/M 2.2 (Altair) USER AREA with VDM-1 console.
Z80ASM ?= ../z80pack/z80asm/z80asm
BUILD  := build

all: $(BUILD)/user.hex

$(BUILD)/user.hex: user.asm
	@mkdir -p $(BUILD)
	$(Z80ASM) -8 -e16 -l -fh -o$@ user.asm
	mv -f user.lis $(BUILD)/user.lis
	@len=$$(awk '/USRLEN[ \t]+EQU/ {print $$1}' $(BUILD)/user.lis); \
	 echo "USRLEN = $${len}H (limit 0200H)"; \
	 if [ $$((16#$$len)) -gt 512 ]; then echo "ERROR: USER AREA overflows 512 bytes"; rm -f $@; exit 1; fi

# CP/M-format copies (CR/LF, ^Z padded) for writing onto a CP/M disk.
# They go in their own directory: on a case-insensitive file system
# build/USER.HEX would be the same file as build/user.hex.
cpm: $(BUILD)/user.hex
	@mkdir -p $(BUILD)/cpm
	awk '{printf "%s\r\n", $$0}' user.asm > $(BUILD)/cpm/USER.ASM && printf '\032' >> $(BUILD)/cpm/USER.ASM
	awk '{printf "%s\r\n", $$0}' $(BUILD)/user.hex > $(BUILD)/cpm/USER.HEX && printf '\032' >> $(BUILD)/cpm/USER.HEX

clean:
	rm -rf $(BUILD)

.PHONY: all cpm clean
