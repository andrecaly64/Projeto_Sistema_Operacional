@ ====================================================================
@ PC4 ETAPA 1 - TESTE 06: HALT, CAUSA (1009) E EPC MMIO (1008)
@ ====================================================================
@ Objetivo:
@   1. Carregar programa do usuario (Setor 2) para RAM[200] via DMA
@   2. Configurar EPC = 200 na porta MMIO 1008 e saltar com RETI
@   3. Programa em RAM[200] exibe 77 e executa HALT
@   4. ISR em PC=4 le causa (1009 == 2) e EPC (1008 == 203), sinaliza P:8 / 88
@ ====================================================================

@ --- Vetor de Reset (RAM 0..3) ---
    B main_so
    NOP
    NOP
    NOP

@ --- Vetor de Interrupcao (RAM 4..10) ---
isr_trap:
    NOP
    MOV r0, #1009
    LDR r1, [r0, #0]
    MOV r3, #2
    NOP
    NOP
    B isr_cont

@ --- Rotina Principal do S.O. (RAM 11+) ---
main_so:
    CLI

    MOV r0, #1007
    MOV r1, #1
    STR r1, [r0, #0]

    @ Copia Setor 2 (usuario) para RAM[200]
    MOV r0, #1000
    MOV r1, #2
    STR r1, [r0, #0]
    MOV r0, #1001
    MOV r1, #200
    STR r1, [r0, #0]
    MOV r0, #1002
    MOV r1, #1
    STR r1, [r0, #0]

espera_dma_et1:
    MOV r0, #1003
    LDR r3, [r0, #0]
    MOV r4, #0
    SUB r5, r3, r4
    BEQ
    B espera_dma_et1

    @ Grava EPC = 200 (porta 1008) e transfere controle via RETI
    MOV r0, #1008
    MOV r1, #200
    STR r1, [r0, #0]
    RETI

    @ Continua ISR quando HALT dispara (causa == 2)
isr_cont:
    SUB r4, r1, r3
    BEQ
    B erro_etapa1

    @ Le EPC (porta 1008) para confirmar salvamento (>= 202)
    MOV r0, #1008
    LDR r5, [r0, #0]
    MOV r6, #202
    SUB r7, r5, r6
    BGE
    B erro_etapa1

    MOV r0, #1007
    MOV r1, #8
    STR r1, [r0, #0]
    MOV r2, #88
    OUT r2
fim_ok:
    B fim_ok

erro_etapa1:
    MOV r0, #1007
    MOV r1, #15
    STR r1, [r0, #0]
    MOV r2, #404
    OUT r2
    B erro_etapa1
