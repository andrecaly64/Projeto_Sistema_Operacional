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
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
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
    NOP
    NOP
    NOP
    NOP
isr_dispatcher:
    MOV r8, #499
    LDR r9, [r8, #0]        @ r9 = PID_ATUAL (1 ou 2)
    MOV r10, #1
    SUB r8, r9, r10
    BEQ
    B .usa_pcb2
    MOV r8, #450
.salva_ctx:
    @ Salva contexto do processo atual em [r8, #0..8]
    STR r0, [r8, #0]
    STR r1, [r8, #1]
    STR r2, [r8, #2]
    STR r3, [r8, #3]
    STR r4, [r8, #4]
    STR fp, [r8, #5]
    STR sp, [r8, #6]
    STR lr, [r8, #7]
    MOV r0, #1008
    LDR r10, [r0, #0]
    STR r10, [r8, #8]       @ salva EPC

    @ Pausa/zera o Timer durante toda a ISR (evita estouro antes do RETI)
    MOV r0, #0
    MOV r1, #1005
    STR r0, [r1, #0]

    @ Verifica causa em 1009: 1 = Quantum, 2 = HALT
    MOV r0, #1009
    LDR r10, [r0, #0]
    MOV r0, #2
    SUB r1, r10, r0
    BEQ
    B .isr_quantum

    @ Caso HALT: desativa PCB atual (Timer ja foi pausado)
    MOV r0, #0
    STR r0, [r8, #9]
.isr_quantum:
    MOV r0, #1006
    MOV r1, #1
    STR r1, [r0, #0]        @ ack Timer IRQ

    @ Escalonamento Round-Robin entre PID 1 e 2
    MOV r0, #3
    SUB r1, r0, r9          @ r1 = outro PID
    MOV r4, #1
    MOV r2, #450
    SUB r3, r1, r4
    BEQ
    MOV r2, #470

    LDR r3, [r2, #9]        @ outro esta ativo?
    SUB r5, r3, r4
    BEQ
    B .tenta_atual

    CPY r9, r1
    CPY r8, r2

.carrega_pcb:
    MOV r0, #499
    STR r9, [r0, #0]
    MOV r0, #1007
    STR r9, [r0, #0]
    LDR r0, [r8, #8]
    MOV r1, #1008
    STR r0, [r1, #0]        @ restaura EPC na porta 1008
    MOV r0, #1005
    STR r4, [r0, #0]        @ garante Timer ligado (r4 = 1)
    LDR r0, [r8, #0]
    LDR r1, [r8, #1]
    LDR r2, [r8, #2]
    LDR r3, [r8, #3]
    LDR r4, [r8, #4]
    LDR fp, [r8, #5]
    LDR sp, [r8, #6]
    LDR lr, [r8, #7]
    RETI
    NOP
