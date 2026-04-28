# Makefile for RISC-V Flash test program
# Generates .mem file for Vivado simulation

# Toolchain
PREFIX = riscv32-unknown-elf-
CC = $(PREFIX)gcc
AS = $(PREFIX)as
LD = $(PREFIX)ld
OBJCOPY = $(PREFIX)objcopy
OBJDUMP = $(PREFIX)objdump

# Flags
ARCH = rv32i
ABI = ilp32
ASFLAGS = -march=$(ARCH) -mabi=$(ABI)
LDFLAGS = -T flash.ld -nostdlib -nostartfiles

# Files
SRC = test_flash.S
ELF = test_flash.elf
BIN = test_flash.bin
MEM = test_flash.mem
DUMP = test_flash.dump

# Default target
all: $(MEM) $(DUMP)

# Assemble
$(ELF): $(SRC) flash.ld
	$(CC) $(ASFLAGS) $(LDFLAGS) -o $@ $(SRC)
	@echo "=== ELF file created: $@ ==="

# Create binary
$(BIN): $(ELF)
	$(OBJCOPY) -O binary $< $@
	@echo "=== Binary file created: $@ ==="
	@ls -lh $@

# Create .mem file (hex format, one byte per line)
$(MEM): $(BIN)
	@echo "=== Creating .mem file for Vivado simulation ==="
	hexdump -v -e '1/1 "%02x\n"' $< > $@
	@echo "=== Memory file created: $@ ==="
	@wc -l $@

# Create disassembly for debugging
$(DUMP): $(ELF)
	$(OBJDUMP) -d -M numeric $< > $@
	@echo "=== Disassembly created: $@ ==="
	@echo ""
	@echo "=== First 20 instructions: ==="
	@head -30 $@

# Clean
clean:
	rm -f $(ELF) $(BIN) $(MEM) $(DUMP)

# Show memory layout
info: $(ELF)
	@echo "=== Memory layout ==="
	$(PREFIX)size $<
	@echo ""
	@echo "=== Section headers ==="
	$(PREFIX)readelf -S $<

.PHONY: all clean info
