@ ====================================================================================================================
@ SETOR 4 (RAM 64..127): INICIALIZADOR DO SISTEMA (init_sistema)
@ Carrega o Shell, Carrega a syscall sysexec, Zera tabelas do Kernel na RAM de dados, Cria PCB 0, Sub-rotina dma_copia
@ ====================================================================================================================
init_sistema:
    @ Carrega Shell (Setores 8..14 -> RAM[200..647])
    MOV r3, #8
    MOV r4, #200
    MOV r5, #20
.load_sh:
    CPY r1, r3
    CPY r2, r4
    MOV lr, #.next_sh
    B dma_copia
.next_sh:
    ADDI r3, r3, #1
    ADDI r4, r4, #64
    SUB r0, r3, r5
    BEQ
    B .load_sh

    @ Carrega sysexec (Setor 5 -> 896, Setor 6 -> 960)
    MOV r1, #5
    MOV r2, #256
    ADD r2, r2, r2
    ADD r2, r2. r2
    MOV lr, #.ret_s5
    B dma_copia
.ret_s5:
    MOV r1, #6
    ADDI r2, r2, #64
    MOV lr, #.ret_s6
    B dma_copia
.ret_s6:

    @ Zera PCBs (200..309), PID_ATUAL (310) e mapa de blocos (320..329)
    MOV r0, #0
    MOV r8, #200
    MOV r9, #335
.zera_ram:
    STR r0, [r8, #0]
    ADDI r8, r8, #1
    SUB r1, r8, r9
    BEQ
    B .zera_ram

    @ Inicializa PCB 0 (Shell em 200): sp=440, epc=200, status=1
    MOV r8, #200
    MOV r9, #499
    STR r9, [r8, #6]
    STR r8, [r8, #8]
    MOV r9, #1
    STR r9, [r8, #9]

    @ LCD = PID 0 (00), Timer quantum = 500 (~10s)
    MOV r8, #1007
    STR r0, [r8, #0]
    MOV r8, #1004
    MOV r10, #500
    ADD r10, r10, r10
    STR r10, [r8, #0]
    MOV r8, #1006
    STR r9, [r8, #0]
    MOV r8, #1005
    STR r9, [r8, #0]

    @ Entra no Shell (RAM[200]) com pilha sp=499
    MOV sp, #499
    MOV r8, #1008
    MOV r10, #200           @ EPC = 200 (Shell)
    STR r10, [r8, #0]
    RETI

dma_copia:
    MOV r8, #1000
    STR r1, [r8, #0]
    MOV r8, #1001
    STR r2, [r8, #0]
    MOV r8, #1002
    MOV r9, #1
    STR r9, [r8, #0]
.dma_wait:
    MOV r8, #1003
    LDR r9, [r8, #0]
    SUBI r0, r9, #0
    BEQ
    B .dma_wait
    CPY pc, lr