@ =================================================================================================================================
@ SETOR 7 (RAM 128..191): TRATADOR DE INTERRUPCAO E ESCALONADOR (isr_dispatcher)
@ Salva contexto completo na PCB do PID_ATUAl, Pausa Timer e verifica causa em 1009 (1=Quantum, 2=HALT)
@ Se HALT (2), desativa a PCB atual (status=0) liberando seus blocos, Faz ack do Timer e escolhe o proximo PID ativo em Round-Robin
@ Atualiza PID_ATUAL (310), LCD (1007), EPC (1008) e so religa o Timer
@ se RAM[311] == 0 restaura registradores da nova PCB e devolve a CPU via RETI
@ =================================================================================================================================
isr_dispatcher:
    MOV r8, #310
    LDR r9, [r8, #0]        @ r9 = PID_ATUAL
    MOV r10, #10            @ multiplicador de tamanho do PCB
    MUL r8, r9, r10
    ADDI r8, r8, #200       @ r8 = 200 + PID_ATUAL * 10 e salvando contexto
    STR r0, [r8, #0]
    STR r1, [r8, #1]
    STR r2, [r8, #2]
    STR r3, [r8, #3]
    STR r4, [r8, #4]
    STR fp, [r8, #5]
    STR sp, [r8, #6]
    STR lr, [r8, #7]
    MOV r0, #1008
    LDR r5, [r0, #0]
    STR r5, [r8, #8]        @ salva EPC

    @ Pausa o Timer durante a ISR
    MOV r0, #0
    MOV r1, #1005
    STR r0, [r1, #0]

    @ Verifica causa em 1009: 1 = Quantum, 2 = HALT
    MOV r1, #1009
    LDR r5, [r1, #0]
    SUBI r1, r5, #2
    BEQ
    B .isr_quantum

    @ Caso HALT: desativa PCB atual
    STR r0, [r8, #9]

.isr_quantum:
    MOV r0, #1006
    MOV r1, #1
    STR r1, [r0, #0]        @ ack Timer IRQ

    @ Round-Robin circular entre PID 0..10
.rr_loop:
    ADDI r9, r9, #1
    SUBI r5, r9, #11
    BNE
    MOV r9, #0              @ se r9 == 11, volta para PID 0 (Shell)
    MUL r8, r9, r10
    ADDI r8, r8, #200       @ r8 = 200 + r9 * 10
    LDR r3, [r8, #9]        @ status do candidato
    SUBI r5, r3, #1
    BEQ
    B .rr_loop

.carrega_pcb:
    MOV r0, #310
    STR r9, [r0, #0]        @ atualiza PID_ATUAL
    MOV r0, #1007
    STR r9, [r0, #0]        @ atualiza LCD
    LDR r0, [r8, #8]
    MOV r2, #1008
    STR r0, [r2, #0]        @ restaura EPC na porta 1008
    MOV r0, #311
    LDR r2, [r0, #0]
    SUBI r5, r2, #1
    BEQ
    B .religa_timer
    B .skip_timer
.religa_timer:
    MOV r0, #1005
    STR r1, [r0, #0]        @ religa Timer 
.skip_timer:
    LDR r0, [r8, #0]
    LDR r1, [r8, #1]
    LDR r2, [r8, #2]
    LDR r3, [r8, #3]
    LDR r4, [r8, #4]
    LDR fp, [r8, #5]
    LDR sp, [r8, #6]
    LDR lr, [r8, #7]
    RETI