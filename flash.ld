/* Linker script for RISC-V program in QSPI Flash */
/* Flash base address: 0x30000000 (from PROJECT_ANALYSIS.md) */

OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY
{
    /* QSPI Flash: 16MB addressable space */
    FLASH (rx) : ORIGIN = 0x30000000, LENGTH = 16M
}

SECTIONS
{
    /* Code section at Flash start */
    .text : {
        *(.text._start)
        *(.text*)
    } > FLASH

    /* Read-only data */
    .rodata : {
        *(.rodata*)
    } > FLASH

    /* Data section (if needed, but Flash is read-only) */
    .data : {
        *(.data*)
    } > FLASH

    /* BSS section */
    .bss : {
        *(.bss*)
        *(COMMON)
    } > FLASH

    /* Discard unnecessary sections */
    /DISCARD/ : {
        *(.comment)
        *(.eh_frame)
    }
}
