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