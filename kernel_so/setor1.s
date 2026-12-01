@ ====================================================================
@ SETOR 1 (RAM 0..63): BOOTLOADER DO KERNEL (carregado pela BIOS)
@ ====================================================================
    B main_so
    NOP
    NOP
    NOP

@ --- Vetor de Interrupcao (RAM 4..10) ---
isr_vetor:
    NOP
    B isr_dispatcher
    NOP
    NOP
    NOP
    NOP
    NOP

@ --- Entrada apos modo_boot 1 -> 0 (RAM 11) ---
main_so:
    CLI

    @ Carrega Setor 4 -> RAM[64] (init_sistema)
    MOV r8, #1000
    MOV r9, #4
    STR r9, [r8, #0]
    MOV r8, #1001
    MOV r9, #64
    STR r9, [r8, #0]
    MOV r8, #1002
    MOV r9, #1
    STR r9, [r8, #0]
espera_s4:
    MOV r8, #1003
    LDR r9, [r8, #0]
    MOV r10, #0
    SUB r0, r9, r10
    BEQ
    B espera_s4

    @ Carrega Setor 7 -> RAM[128] (isr_dispatcher)
    MOV r8, #1000
    MOV r9, #7
    STR r9, [r8, #0]
    MOV r8, #1001
    MOV r9, #128
    STR r9, [r8, #0]
    MOV r8, #1002
    MOV r9, #1
    STR r9, [r8, #0]
espera_s7:
    MOV r8, #1003
    LDR r9, [r8, #0]
    MOV r10, #0
    SUB r0, r9, r10
    BEQ
    B espera_s7

    B init_sistema
.tenta_atual:
    LDR r3, [r8, #9]
    SUB r5, r3, r4
    BEQ
    B .todos_finalizados
    B .carrega_pcb
.todos_finalizados:
    MOV r0, #1007
    MOV r1, #0
    STR r1, [r0, #0]
    CLI
.idle_fim:
    B .idle_fim
.usa_pcb2:
    MOV r8, #470
    B .salva_ctx