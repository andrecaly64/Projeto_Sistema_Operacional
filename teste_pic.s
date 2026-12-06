.data

.text
.global main

    BR main
fatorial:
    SUBI sp, sp, #8
    STR fp, [sp, #0]
    STR lr, [sp, #4]
    ADDI fp, sp, #8
    SUBI sp, sp, #40
    STR r0, [fp, #-12]
    SUB r0, r0, r0
    ADDI r0, r0, #1
    STR r0, [fp, #-16]
L0:
    LDR r0, [fp, #-12]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    SUB r2, r0, r1
    BLS
    BR .L_asm_0
    SUB r2, r2, r2
    BR .L_asm_1
.L_asm_0:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_1:
    STR r2, [fp, #-20]
    LDR r0, [fp, #-20]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L1
    LDR r0, [fp, #-16]
    LDR r1, [fp, #-12]
    MUL r2, r0, r1
    STR r2, [fp, #-24]
    LDR r0, [fp, #-24]
    STR r0, [fp, #-16]
    LDR r0, [fp, #-12]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    SUB r2, r0, r1
    STR r2, [fp, #-28]
    LDR r0, [fp, #-28]
    STR r0, [fp, #-12]
    BR L0
L1:
    LDR r0, [fp, #-16]
    LDR lr, [fp, #-4]
    LDR r4, [fp, #-8]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
main:
    SUBI sp, sp, #8
    STR fp, [sp, #0]
    STR lr, [sp, #4]
    ADDI fp, sp, #8
    SUBI sp, sp, #40
    SUB r0, r0, r0
    ADDI r0, r0, #32
    STR r0, [fp, #-12]
    BTN
    IN r2
    STR r2, [fp, #-16]
    LDR r0, [fp, #-16]
    STR r0, [fp, #-20]
    LDR r0, [fp, #-20]
    BL fatorial
    STR r0, [fp, #-24]
    LDR r0, [fp, #-24]
    OUT r0
    HALT
