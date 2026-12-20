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
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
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
isr_dispatcher:
    MOV r8, #310
    LDR r9, [r8, #0]        @ r9 = PID_ATUAL (0..10)
    MOV r10, #10            @ multiplicador de tamanho do PCB (mantido ate .rr_loop)
    MUL r8, r9, r10
    ADDI r8, r8, #200       @ r8 = 200 + PID_ATUAL * 10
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

    @ Caso HALT: desativa PCB atual (blocos em 320..329 ficam livres pelo status=0)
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
    STR r9, [r0, #0]        @ atualiza LCD (00..10)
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
    STR r1, [r0, #0]        @ religa Timer (r1 ainda vale 1)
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
    NOP
    NOP
