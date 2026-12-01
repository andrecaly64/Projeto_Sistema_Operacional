init_sistema:
    @ Carrega Usuario 1 (Setor 2 -> 200, Setor 3 -> 264)
    MOV r1, #2
    MOV r2, #200
    MOV lr, #.ret_u1a
    B dma_copia
.ret_u1a:
    MOV r1, #3
    MOV r2, #264
    MOV lr, #.ret_u1b
    B dma_copia
.ret_u1b:

    @ Carrega Usuario 2 (Setor 5 -> 350, Setor 6 -> 414)
    MOV r1, #5
    MOV r2, #350
    MOV lr, #.ret_u2a
    B dma_copia
.ret_u2a:
    MOV r1, #6
    MOV r2, #414
    MOV lr, #.ret_u2b
    B dma_copia
.ret_u2b:

    @ Inicializa PCB1 (450): sp=800, epc=200, ativo=1
    MOV r8, #450
    MOV r9, #300
    STR r9, [r8, #6]
    MOV r9, #200
    STR r9, [r8, #8]
    MOV r9, #1
    STR r9, [r8, #9]

    @ Inicializa PCB2 (470): sp=950, epc=350, ativo=1
    MOV r8, #470
    MOV r9, #440
    STR r9, [r8, #6]
    MOV r9, #350
    STR r9, [r8, #8]
    MOV r9, #1
    STR r9, [r8, #9]

    @ PID_ATUAL = 1, LCD = P:1, Timer quantum = 25
    MOV r8, #499
    STR r9, [r8, #0]
    MOV r8, #1007
    STR r9, [r8, #0]
    MOV r8, #1004
    MOV r10, #200
    STR r10, [r8, #0]
    MOV r8, #1006
    STR r9, [r8, #0]
    MOV r8, #1005
    STR r9, [r8, #0]

    @ Entra no Usuario 1 (RAM[200]) com pilha sp=800
    MOV sp, #300
    MOV r8, #1008
    MOV r10, #200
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
    MOV r10, #0
    SUB r0, r9, r10
    BEQ
    B .dma_wait
    CPY pc, lr