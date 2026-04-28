# Simple RISC-V assembly test program for Flash simulation
# This program performs simple operations that are easy to observe in waveforms

.section .text
.globl _start

_start:
    # Initialize x1 with a recognizable pattern
    li x1, 0xAAAA5555      # Load immediate: x1 = 0xAAAA5555

    # Simple arithmetic operations
    li x2, 0x00000001      # x2 = 1
    li x3, 0x00000002      # x3 = 2
    add x4, x2, x3         # x4 = x2 + x3 = 3

    # More operations to create observable patterns
    li x5, 0x12345678      # x5 = 0x12345678
    addi x6, x5, 0x100     # x6 = x5 + 256

    # Shift operations (easy to see in waveforms)
    slli x7, x2, 4         # x7 = x2 << 4 = 16
    srli x8, x5, 8         # x8 = x5 >> 8

    # Loop to create repeated pattern (easy to spot in waveforms)
    li x10, 0              # x10 = loop counter
    li x11, 10             # x11 = loop limit

loop:
    addi x10, x10, 1       # x10++
    blt x10, x11, loop     # if x10 < 10, goto loop

    # Final recognizable value
    li x31, 0xDEADBEEF     # x31 = 0xDEADBEEF (success marker)

    # Infinite loop to halt
halt:
    j halt                 # Jump to self (infinite loop)

.section .data
# No data section needed for this simple test
