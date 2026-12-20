@ ====================================================================
@ SETOR 1 DO HD -> COPIADO PELA BIOS PARA RAM DE INSTRUCOES [0..63]
@ Unico arquivo Assembly do SO: Bootloader + Trampolim de Interrupcao
@ ====================================================================
    B boot_so                       @ RAM de instrucoes [0]: salta para o boot
    NOP                             @ [1] preenchimento para alinhar vetor em 4
    NOP                             @ [2]
    NOP                             @ [3]

@ --- Vetor de Interrupcao na RAM de instrucoes [4..10] ---
isr_vetor:
    NOP                             @ [4] hardware forca PC <= 4 na interrupcao
    B isr_trampolim                 @ [5] desvia para salvar contexto e escalonar
    NOP                             @ [6..10] alinhamento para boot_so cair em [11]
    NOP
    NOP
    NOP
    NOP

@ --- Entrada apos modo_boot 1 -> 0 (EXATAMENTE EM RAM DE INSTRUCOES [11]) ---
boot_so:
    CLI                             @ Desabilita interrupcoes durante o boot
    MOV r3, #2                      @ Setor inicial do so.c no HD (Setor 2)
    MOV r4, #64                     @ Endereco inicial na RAM de instrucoes
    MOV r5, #27                     @ Limite exclusivo (copia Setores 2..26 do HD)
    MOV r8, #1000                   @ Base MMIO do DMA (portas 1000..1003)
    MOV r6, #1                      @ Constante 1 para disparo do DMA
.boot_dma:
    STR r3, [r8, #0]                @ MMIO 1000 = setor origem no HD
    STR r4, [r8, #1]                @ MMIO 1001 = destino na RAM de instrucoes
    STR r6, [r8, #2]                @ MMIO 1002 = dispara copia DMA (64 palavras)
.boot_wait:
    LDR r9, [r8, #3]                @ MMIO 1003 = status dma_busy (0 = terminou)
    SUBI r0, r9, #0
    BEQ                             @ Se dma_busy == 0, avanca para proximo setor
    B .boot_wait
    ADDI r3, r3, #1                 @ Proximo setor do HD
    ADDI r4, r4, #64                @ Avanca 64 palavras na RAM de instrucoes
    SUB r0, r3, r5
    BEQ                             @ Terminou de copiar Setores 2..26 (so.c)
    B .boot_dma
    MOV sp, #510                    @ Pilha inicial do Shell (PID 0) na RAM de dados [334..510]
    STI                             @ Habilita interrupcoes (Timer ainda desligado)
    B main                          @ Salta para main() do so.c na RAM de instrucoes

@ --- Inicio da Troca de Contexto (chamada via PC <= 4 em Timer ou HALT) ---
isr_trampolim:
    MOV r8, #310                    @ Usa r8..r10 para nao sobrescrever r0..lr do processo
    LDR r9, [r8, #0]                @ r9 = PID_ATUAL lido da RAM de dados [310]
    MOV r10, #10                    @ Cada PCB ocupa 10 palavras na RAM de dados
    MUL r8, r9, r10
    ADDI r8, r8, #200               @ r8 = 200 + PID_ATUAL * 10 (base da PCB na RAM de dados)
    STR r0, [r8, #0]                @ Congela r0..r4, fp, sp, lr na PCB (RAM de dados)
    STR r1, [r8, #1]
    STR r2, [r8, #2]
    STR r3, [r8, #3]
    STR r4, [r8, #4]
    STR fp, [r8, #5]
    STR sp, [r8, #6]
    STR lr, [r8, #7]
    MOV r1, #1000                   @ Base MMIO (1005 = Timer, 1008 = EPC)
    LDR r5, [r1, #8]                @ Le EPC (endereco na RAM de instrucoes salvo pelo HW)
    STR r5, [r8, #8]                @ Salva EPC no offset +8 da PCB (RAM de dados)
    MOV r0, #0
    STR r0, [r1, #5]                @ Pausa Timer (MMIO 1005 = 0) durante a ISR
    MOV sp, #190                    @ Pilha isolada da ISR na RAM de dados [146..189]
    BL escalonador                  @ Chama escalonador() em C- (grava EPC em 1008 e retorna PCB em r0)
    CPY r8, r0                      @ r8 = base da nova PCB na RAM de dados (200 + novo_PID * 10)
    LDR r0, [r8, #0]                @ Restaura registradores do proximo processo
    LDR r1, [r8, #1]
    LDR r2, [r8, #2]
    LDR r3, [r8, #3]
    LDR r4, [r8, #4]
    LDR fp, [r8, #5]
    LDR sp, [r8, #6]                @ Troca para a pilha isolada do proximo processo (RAM de dados)
    LDR lr, [r8, #7]
    RETI                            @ PC <= EPC (RAM de instrucoes) e interrupt_enable <= 1
@ Ponto exato em que o SO entrega o controle da CPU ao processo de usuario ou ao Shell
    NOP
    NOP
.data

.text
.global main

    BR main
escalonador:
    SUBI sp, sp, #2
    STR fp, [sp, #0]
    STR lr, [sp, #1]
    ADDI fp, sp, #2
    SUBI sp, sp, #42
    SUB r1, r1, r1
    ADDI r1, r1, #310
    LDR r0, [r1, #0]
    STR r0, [fp, #-3]
    LDR r0, [fp, #-3]
    STR r0, [fp, #-4]
    SUB r1, r1, r1
    ADDI r1, r1, #1009
    LDR r0, [r1, #0]
    STR r0, [fp, #-5]
    LDR r0, [fp, #-5]
    STR r0, [fp, #-6]
    LDR r0, [fp, #-6]
    SUB r1, r1, r1
    ADDI r1, r1, #2
    SUB r2, r0, r1
    BNE
    BR .L_asm_0
    SUB r2, r2, r2
    BR .L_asm_1
.L_asm_0:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_1:
    STR r2, [fp, #-7]
    LDR r0, [fp, #-7]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L0
    LDR r0, [fp, #-4]
    SUB r1, r1, r1
    ADDI r1, r1, #10
    MUL r2, r0, r1
    STR r2, [fp, #-8]
    SUB r0, r0, r0
    ADDI r0, r0, #200
    LDR r1, [fp, #-8]
    ADD r2, r0, r1
    STR r2, [fp, #-9]
    LDR r0, [fp, #-9]
    STR r0, [fp, #-10]
    LDR r0, [fp, #-10]
    SUB r1, r1, r1
    ADDI r1, r1, #9
    ADD r2, r0, r1
    STR r2, [fp, #-11]
    LDR r0, [fp, #-11]
    SUB r1, r1, r1
    ADDI r1, r1, #0
    STR r1, [r0, #0]
    BR L1
L0:
L1:
    SUB r0, r0, r0
    ADDI r0, r0, #1006
    SUB r1, r1, r1
    ADDI r1, r1, #1
    STR r1, [r0, #0]
    LDR r0, [fp, #-4]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    ADD r2, r0, r1
    STR r2, [fp, #-12]
    LDR r0, [fp, #-12]
    STR r0, [fp, #-4]
    LDR r0, [fp, #-4]
    SUB r1, r1, r1
    ADDI r1, r1, #11
    SUB r2, r0, r1
    BNE
    BR .L_asm_2
    SUB r2, r2, r2
    BR .L_asm_3
.L_asm_2:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_3:
    STR r2, [fp, #-13]
    LDR r0, [fp, #-13]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L2
    SUB r0, r0, r0
    ADDI r0, r0, #0
    STR r0, [fp, #-4]
    BR L3
L2:
L3:
    LDR r0, [fp, #-4]
    SUB r1, r1, r1
    ADDI r1, r1, #10
    MUL r2, r0, r1
    STR r2, [fp, #-14]
    SUB r0, r0, r0
    ADDI r0, r0, #200
    LDR r1, [fp, #-14]
    ADD r2, r0, r1
    STR r2, [fp, #-15]
    LDR r0, [fp, #-15]
    STR r0, [fp, #-10]
L4:
    LDR r0, [fp, #-10]
    SUB r1, r1, r1
    ADDI r1, r1, #9
    ADD r2, r0, r1
    STR r2, [fp, #-16]
    LDR r1, [fp, #-16]
    LDR r0, [r1, #0]
    STR r0, [fp, #-17]
    LDR r0, [fp, #-17]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    SUB r2, r0, r1
    BEQ
    BR .L_asm_4
    SUB r2, r2, r2
    BR .L_asm_5
.L_asm_4:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_5:
    STR r2, [fp, #-18]
    LDR r0, [fp, #-18]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L5
    LDR r0, [fp, #-4]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    ADD r2, r0, r1
    STR r2, [fp, #-19]
    LDR r0, [fp, #-19]
    STR r0, [fp, #-4]
    LDR r0, [fp, #-4]
    SUB r1, r1, r1
    ADDI r1, r1, #11
    SUB r2, r0, r1
    BNE
    BR .L_asm_6
    SUB r2, r2, r2
    BR .L_asm_7
.L_asm_6:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_7:
    STR r2, [fp, #-20]
    LDR r0, [fp, #-20]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L6
    SUB r0, r0, r0
    ADDI r0, r0, #0
    STR r0, [fp, #-4]
    BR L7
L6:
L7:
    LDR r0, [fp, #-4]
    SUB r1, r1, r1
    ADDI r1, r1, #10
    MUL r2, r0, r1
    STR r2, [fp, #-21]
    SUB r0, r0, r0
    ADDI r0, r0, #200
    LDR r1, [fp, #-21]
    ADD r2, r0, r1
    STR r2, [fp, #-22]
    LDR r0, [fp, #-22]
    STR r0, [fp, #-10]
    BR L4
L5:
    SUB r0, r0, r0
    ADDI r0, r0, #310
    LDR r1, [fp, #-4]
    STR r1, [r0, #0]
    SUB r0, r0, r0
    ADDI r0, r0, #1007
    LDR r1, [fp, #-4]
    STR r1, [r0, #0]
    SUB r1, r1, r1
    ADDI r1, r1, #311
    LDR r0, [r1, #0]
    STR r0, [fp, #-23]
    LDR r0, [fp, #-23]
    SUB r1, r1, r1
    ADDI r1, r1, #0
    SUB r2, r0, r1
    BNE
    BR .L_asm_8
    SUB r2, r2, r2
    BR .L_asm_9
.L_asm_8:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_9:
    STR r2, [fp, #-24]
    LDR r0, [fp, #-24]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L8
    SUB r0, r0, r0
    ADDI r0, r0, #1005
    SUB r1, r1, r1
    ADDI r1, r1, #1
    STR r1, [r0, #0]
    BR L9
L8:
L9:
    LDR r0, [fp, #-10]
    SUB r1, r1, r1
    ADDI r1, r1, #8
    ADD r2, r0, r1
    STR r2, [fp, #-25]
    LDR r1, [fp, #-25]
    LDR r0, [r1, #0]
    STR r0, [fp, #-26]
    LDR r0, [fp, #-26]
    STR r0, [fp, #-6]
    SUB r0, r0, r0
    ADDI r0, r0, #1008
    LDR r1, [fp, #-6]
    STR r1, [r0, #0]
    LDR r0, [fp, #-10]
    LDR lr, [fp, #-1]
    LDR r4, [fp, #-2]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
dma_copia:
    SUBI sp, sp, #2
    STR fp, [sp, #0]
    STR lr, [sp, #1]
    ADDI fp, sp, #2
    SUBI sp, sp, #42
    STR r0, [fp, #-3]
    STR r1, [fp, #-4]
    SUB r0, r0, r0
    ADDI r0, r0, #1000
    LDR r1, [fp, #-3]
    STR r1, [r0, #0]
    SUB r0, r0, r0
    ADDI r0, r0, #1001
    LDR r1, [fp, #-4]
    STR r1, [r0, #0]
    SUB r0, r0, r0
    ADDI r0, r0, #1002
    SUB r1, r1, r1
    ADDI r1, r1, #1
    STR r1, [r0, #0]
    SUB r1, r1, r1
    ADDI r1, r1, #1003
    LDR r0, [r1, #0]
    STR r0, [fp, #-5]
    LDR r0, [fp, #-5]
    STR r0, [fp, #-6]
L10:
    LDR r0, [fp, #-6]
    SUB r1, r1, r1
    ADDI r1, r1, #0
    SUB r2, r0, r1
    BEQ
    BR .L_asm_10
    SUB r2, r2, r2
    BR .L_asm_11
.L_asm_10:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_11:
    STR r2, [fp, #-7]
    LDR r0, [fp, #-7]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L11
    SUB r1, r1, r1
    ADDI r1, r1, #1003
    LDR r0, [r1, #0]
    STR r0, [fp, #-8]
    LDR r0, [fp, #-8]
    STR r0, [fp, #-6]
    BR L10
L11:
    LDR lr, [fp, #-1]
    LDR r4, [fp, #-2]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
hd_read:
    SUBI sp, sp, #2
    STR fp, [sp, #0]
    STR lr, [sp, #1]
    ADDI fp, sp, #2
    SUBI sp, sp, #42
    STR r0, [fp, #-3]
    SUB r0, r0, r0
    ADDI r0, r0, #1010
    LDR r1, [fp, #-3]
    STR r1, [r0, #0]
    SUB r1, r1, r1
    ADDI r1, r1, #1011
    LDR r0, [r1, #0]
    STR r0, [fp, #-4]
    LDR r0, [fp, #-4]
    LDR lr, [fp, #-1]
    LDR r4, [fp, #-2]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
hd_write:
    SUBI sp, sp, #2
    STR fp, [sp, #0]
    STR lr, [sp, #1]
    ADDI fp, sp, #2
    SUBI sp, sp, #42
    STR r0, [fp, #-3]
    STR r1, [fp, #-4]
    SUB r0, r0, r0
    ADDI r0, r0, #1010
    LDR r1, [fp, #-3]
    STR r1, [r0, #0]
    SUB r0, r0, r0
    ADDI r0, r0, #1011
    LDR r1, [fp, #-4]
    STR r1, [r0, #0]
    LDR lr, [fp, #-1]
    LDR r4, [fp, #-2]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
find_slot:
    SUBI sp, sp, #2
    STR fp, [sp, #0]
    STR lr, [sp, #1]
    ADDI fp, sp, #2
    SUBI sp, sp, #42
    STR r0, [fp, #-3]
    SUB r0, r0, r0
    ADDI r0, r0, #0
    STR r0, [fp, #-4]
L12:
    LDR r0, [fp, #-4]
    SUB r1, r1, r1
    ADDI r1, r1, #10
    SUB r2, r0, r1
    BCS
    BR .L_asm_12
    SUB r2, r2, r2
    BR .L_asm_13
.L_asm_12:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_13:
    STR r2, [fp, #-5]
    LDR r0, [fp, #-5]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L13
    LDR r0, [fp, #-4]
    SUB r1, r1, r1
    ADDI r1, r1, #6
    MUL r2, r0, r1
    STR r2, [fp, #-6]
    LDR r0, [fp, #-6]
    STR r0, [fp, #-7]
    LDR r0, [fp, #-7]
    BL hd_read
    STR r0, [fp, #-8]
    LDR r0, [fp, #-8]
    LDR r1, [fp, #-3]
    SUB r2, r0, r1
    BNE
    BR .L_asm_14
    SUB r2, r2, r2
    BR .L_asm_15
.L_asm_14:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_15:
    STR r2, [fp, #-9]
    LDR r0, [fp, #-9]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L14
    LDR r0, [fp, #-7]
    LDR lr, [fp, #-1]
    LDR r4, [fp, #-2]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
    BR L15
L14:
L15:
    LDR r0, [fp, #-4]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    ADD r2, r0, r1
    STR r2, [fp, #-10]
    LDR r0, [fp, #-10]
    STR r0, [fp, #-4]
    BR L12
L13:
    SUB r0, r0, r0
    ADDI r0, r0, #99
    LDR lr, [fp, #-1]
    LDR r4, [fp, #-2]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
alocar_pid:
    SUBI sp, sp, #2
    STR fp, [sp, #0]
    STR lr, [sp, #1]
    ADDI fp, sp, #2
    SUBI sp, sp, #42
    SUB r0, r0, r0
    ADDI r0, r0, #1
    STR r0, [fp, #-3]
L16:
    LDR r0, [fp, #-3]
    SUB r1, r1, r1
    ADDI r1, r1, #11
    SUB r2, r0, r1
    BCS
    BR .L_asm_16
    SUB r2, r2, r2
    BR .L_asm_17
.L_asm_16:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_17:
    STR r2, [fp, #-4]
    LDR r0, [fp, #-4]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L17
    LDR r0, [fp, #-3]
    SUB r1, r1, r1
    ADDI r1, r1, #10
    MUL r2, r0, r1
    STR r2, [fp, #-5]
    SUB r0, r0, r0
    ADDI r0, r0, #200
    LDR r1, [fp, #-5]
    ADD r2, r0, r1
    STR r2, [fp, #-6]
    LDR r0, [fp, #-6]
    SUB r1, r1, r1
    ADDI r1, r1, #9
    ADD r2, r0, r1
    STR r2, [fp, #-7]
    LDR r1, [fp, #-7]
    LDR r0, [r1, #0]
    STR r0, [fp, #-8]
    LDR r0, [fp, #-8]
    SUB r1, r1, r1
    ADDI r1, r1, #0
    SUB r2, r0, r1
    BNE
    BR .L_asm_18
    SUB r2, r2, r2
    BR .L_asm_19
.L_asm_18:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_19:
    STR r2, [fp, #-9]
    LDR r0, [fp, #-9]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L18
    LDR r0, [fp, #-3]
    LDR lr, [fp, #-1]
    LDR r4, [fp, #-2]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
    BR L19
L18:
L19:
    LDR r0, [fp, #-3]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    ADD r2, r0, r1
    STR r2, [fp, #-10]
    LDR r0, [fp, #-10]
    STR r0, [fp, #-3]
    BR L16
L17:
    SUB r0, r0, r0
    ADDI r0, r0, #0
    LDR lr, [fp, #-1]
    LDR r4, [fp, #-2]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
alocar_blocos:
    SUBI sp, sp, #2
    STR fp, [sp, #0]
    STR lr, [sp, #1]
    ADDI fp, sp, #2
    SUBI sp, sp, #42
    STR r0, [fp, #-3]
    SUB r0, r0, r0
    ADDI r0, r0, #0
    STR r0, [fp, #-4]
L20:
    LDR r0, [fp, #-4]
    SUB r1, r1, r1
    ADDI r1, r1, #12
    SUB r2, r0, r1
    BCS
    BR .L_asm_20
    SUB r2, r2, r2
    BR .L_asm_21
.L_asm_20:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_21:
    STR r2, [fp, #-5]
    LDR r0, [fp, #-5]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L21
    SUB r0, r0, r0
    ADDI r0, r0, #320
    LDR r1, [fp, #-4]
    ADD r2, r0, r1
    STR r2, [fp, #-6]
    LDR r1, [fp, #-6]
    LDR r0, [r1, #0]
    STR r0, [fp, #-7]
    LDR r0, [fp, #-7]
    STR r0, [fp, #-8]
    SUB r0, r0, r0
    ADDI r0, r0, #0
    STR r0, [fp, #-9]
    LDR r0, [fp, #-8]
    SUB r1, r1, r1
    ADDI r1, r1, #0
    SUB r2, r0, r1
    BNE
    BR .L_asm_22
    SUB r2, r2, r2
    BR .L_asm_23
.L_asm_22:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_23:
    STR r2, [fp, #-10]
    LDR r0, [fp, #-10]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L22
    SUB r0, r0, r0
    ADDI r0, r0, #1
    STR r0, [fp, #-9]
    BR L23
L22:
    LDR r0, [fp, #-8]
    SUB r1, r1, r1
    ADDI r1, r1, #10
    MUL r2, r0, r1
    STR r2, [fp, #-11]
    SUB r0, r0, r0
    ADDI r0, r0, #200
    LDR r1, [fp, #-11]
    ADD r2, r0, r1
    STR r2, [fp, #-12]
    LDR r0, [fp, #-12]
    SUB r1, r1, r1
    ADDI r1, r1, #9
    ADD r2, r0, r1
    STR r2, [fp, #-13]
    LDR r1, [fp, #-13]
    LDR r0, [r1, #0]
    STR r0, [fp, #-14]
    LDR r0, [fp, #-14]
    SUB r1, r1, r1
    ADDI r1, r1, #0
    SUB r2, r0, r1
    BNE
    BR .L_asm_24
    SUB r2, r2, r2
    BR .L_asm_25
.L_asm_24:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_25:
    STR r2, [fp, #-15]
    LDR r0, [fp, #-15]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L24
    SUB r0, r0, r0
    ADDI r0, r0, #1
    STR r0, [fp, #-9]
    BR L25
L24:
L25:
L23:
    LDR r0, [fp, #-9]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    SUB r2, r0, r1
    BNE
    BR .L_asm_26
    SUB r2, r2, r2
    BR .L_asm_27
.L_asm_26:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_27:
    STR r2, [fp, #-16]
    LDR r0, [fp, #-16]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L26
    LDR r0, [fp, #-3]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    SUB r2, r0, r1
    BNE
    BR .L_asm_28
    SUB r2, r2, r2
    BR .L_asm_29
.L_asm_28:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_29:
    STR r2, [fp, #-17]
    LDR r0, [fp, #-17]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L28
    LDR r0, [fp, #-4]
    LDR lr, [fp, #-1]
    LDR r4, [fp, #-2]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
    BR L29
L28:
L29:
    LDR r0, [fp, #-4]
    SUB r1, r1, r1
    ADDI r1, r1, #11
    SUB r2, r0, r1
    BCS
    BR .L_asm_30
    SUB r2, r2, r2
    BR .L_asm_31
.L_asm_30:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_31:
    STR r2, [fp, #-18]
    LDR r0, [fp, #-18]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L30
    SUB r0, r0, r0
    ADDI r0, r0, #320
    LDR r1, [fp, #-4]
    ADD r2, r0, r1
    STR r2, [fp, #-19]
    LDR r0, [fp, #-19]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    ADD r2, r0, r1
    STR r2, [fp, #-20]
    LDR r1, [fp, #-20]
    LDR r0, [r1, #0]
    STR r0, [fp, #-21]
    LDR r0, [fp, #-21]
    STR r0, [fp, #-8]
    LDR r0, [fp, #-8]
    SUB r1, r1, r1
    ADDI r1, r1, #0
    SUB r2, r0, r1
    BNE
    BR .L_asm_32
    SUB r2, r2, r2
    BR .L_asm_33
.L_asm_32:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_33:
    STR r2, [fp, #-22]
    LDR r0, [fp, #-22]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L32
    LDR r0, [fp, #-4]
    LDR lr, [fp, #-1]
    LDR r4, [fp, #-2]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
    BR L33
L32:
L33:
    LDR r0, [fp, #-8]
    SUB r1, r1, r1
    ADDI r1, r1, #10
    MUL r2, r0, r1
    STR r2, [fp, #-23]
    SUB r0, r0, r0
    ADDI r0, r0, #200
    LDR r1, [fp, #-23]
    ADD r2, r0, r1
    STR r2, [fp, #-24]
    LDR r0, [fp, #-24]
    SUB r1, r1, r1
    ADDI r1, r1, #9
    ADD r2, r0, r1
    STR r2, [fp, #-25]
    LDR r1, [fp, #-25]
    LDR r0, [r1, #0]
    STR r0, [fp, #-26]
    LDR r0, [fp, #-26]
    SUB r1, r1, r1
    ADDI r1, r1, #0
    SUB r2, r0, r1
    BNE
    BR .L_asm_34
    SUB r2, r2, r2
    BR .L_asm_35
.L_asm_34:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_35:
    STR r2, [fp, #-27]
    LDR r0, [fp, #-27]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L34
    LDR r0, [fp, #-4]
    LDR lr, [fp, #-1]
    LDR r4, [fp, #-2]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
    BR L35
L34:
L35:
    BR L31
L30:
L31:
    BR L27
L26:
L27:
    LDR r0, [fp, #-4]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    ADD r2, r0, r1
    STR r2, [fp, #-28]
    LDR r0, [fp, #-28]
    STR r0, [fp, #-4]
    BR L20
L21:
    SUB r0, r0, r0
    ADDI r0, r0, #99
    LDR lr, [fp, #-1]
    LDR r4, [fp, #-2]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
carregar_programa:
    SUBI sp, sp, #2
    STR fp, [sp, #0]
    STR lr, [sp, #1]
    ADDI fp, sp, #2
    SUBI sp, sp, #42
    STR r0, [fp, #-3]
    LDR r0, [fp, #-3]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    ADD r2, r0, r1
    STR r2, [fp, #-4]
    LDR r0, [fp, #-4]
    BL hd_read
    STR r0, [fp, #-5]
    LDR r0, [fp, #-5]
    STR r0, [fp, #-6]
    LDR r0, [fp, #-3]
    SUB r1, r1, r1
    ADDI r1, r1, #2
    ADD r2, r0, r1
    STR r2, [fp, #-7]
    LDR r0, [fp, #-7]
    BL hd_read
    STR r0, [fp, #-8]
    LDR r0, [fp, #-8]
    STR r0, [fp, #-9]
    SUB r0, r0, r0
    ADDI r0, r0, #1005
    SUB r1, r1, r1
    ADDI r1, r1, #0
    STR r1, [r0, #0]
    BL alocar_pid
    STR r0, [fp, #-10]
    LDR r0, [fp, #-10]
    STR r0, [fp, #-11]
    LDR r0, [fp, #-11]
    SUB r1, r1, r1
    ADDI r1, r1, #0
    SUB r2, r0, r1
    BNE
    BR .L_asm_36
    SUB r2, r2, r2
    BR .L_asm_37
.L_asm_36:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_37:
    STR r2, [fp, #-12]
    LDR r0, [fp, #-12]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L36
    SUB r0, r0, r0
    ADDI r0, r0, #1005
    SUB r1, r1, r1
    ADDI r1, r1, #1
    STR r1, [r0, #0]
    SUB r0, r0, r0
    ADDI r0, r0, #0
    LDR lr, [fp, #-1]
    LDR r4, [fp, #-2]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
    BR L37
L36:
L37:
    LDR r0, [fp, #-9]
    BL alocar_blocos
    STR r0, [fp, #-13]
    LDR r0, [fp, #-13]
    STR r0, [fp, #-14]
    LDR r0, [fp, #-14]
    SUB r1, r1, r1
    ADDI r1, r1, #99
    SUB r2, r0, r1
    BNE
    BR .L_asm_38
    SUB r2, r2, r2
    BR .L_asm_39
.L_asm_38:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_39:
    STR r2, [fp, #-15]
    LDR r0, [fp, #-15]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L38
    SUB r0, r0, r0
    ADDI r0, r0, #1005
    SUB r1, r1, r1
    ADDI r1, r1, #1
    STR r1, [r0, #0]
    SUB r0, r0, r0
    ADDI r0, r0, #0
    LDR lr, [fp, #-1]
    LDR r4, [fp, #-2]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
    BR L39
L38:
L39:
    SUB r0, r0, r0
    ADDI r0, r0, #256
    STR r0, [fp, #-16]
    LDR r0, [fp, #-16]
    SUB r1, r1, r1
    ADDI r1, r1, #8
    MUL r2, r0, r1
    STR r2, [fp, #-17]
    LDR r0, [fp, #-14]
    SUB r1, r1, r1
    ADDI r1, r1, #64
    MUL r2, r0, r1
    STR r2, [fp, #-18]
    LDR r0, [fp, #-17]
    LDR r1, [fp, #-18]
    ADD r2, r0, r1
    STR r2, [fp, #-19]
    LDR r0, [fp, #-19]
    STR r0, [fp, #-16]
    SUB r0, r0, r0
    ADDI r0, r0, #0
    STR r0, [fp, #-20]
L40:
    LDR r0, [fp, #-20]
    LDR r1, [fp, #-9]
    SUB r2, r0, r1
    BCS
    BR .L_asm_40
    SUB r2, r2, r2
    BR .L_asm_41
.L_asm_40:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_41:
    STR r2, [fp, #-21]
    LDR r0, [fp, #-21]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L41
    LDR r0, [fp, #-6]
    LDR r1, [fp, #-20]
    ADD r2, r0, r1
    STR r2, [fp, #-22]
    LDR r0, [fp, #-20]
    SUB r1, r1, r1
    ADDI r1, r1, #64
    MUL r2, r0, r1
    STR r2, [fp, #-23]
    LDR r0, [fp, #-16]
    LDR r1, [fp, #-23]
    ADD r2, r0, r1
    STR r2, [fp, #-24]
    LDR r0, [fp, #-22]
    LDR r1, [fp, #-24]
    BL dma_copia
    SUB r0, r0, r0
    ADDI r0, r0, #320
    LDR r1, [fp, #-14]
    ADD r2, r0, r1
    STR r2, [fp, #-25]
    LDR r0, [fp, #-25]
    LDR r1, [fp, #-20]
    ADD r2, r0, r1
    STR r2, [fp, #-26]
    LDR r0, [fp, #-26]
    LDR r1, [fp, #-11]
    STR r1, [r0, #0]
    LDR r0, [fp, #-20]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    ADD r2, r0, r1
    STR r2, [fp, #-27]
    LDR r0, [fp, #-27]
    STR r0, [fp, #-20]
    BR L40
L41:
    LDR r0, [fp, #-11]
    SUB r1, r1, r1
    ADDI r1, r1, #10
    MUL r2, r0, r1
    STR r2, [fp, #-28]
    SUB r0, r0, r0
    ADDI r0, r0, #200
    LDR r1, [fp, #-28]
    ADD r2, r0, r1
    STR r2, [fp, #-29]
    LDR r0, [fp, #-29]
    STR r0, [fp, #-30]
    LDR r0, [fp, #-30]
    SUB r1, r1, r1
    ADDI r1, r1, #8
    ADD r2, r0, r1
    STR r2, [fp, #-31]
    LDR r0, [fp, #-31]
    LDR r1, [fp, #-16]
    STR r1, [r0, #0]
    LDR r0, [fp, #-30]
    SUB r1, r1, r1
    ADDI r1, r1, #6
    ADD r2, r0, r1
    STR r2, [fp, #-32]
    LDR r0, [fp, #-11]
    SUB r1, r1, r1
    ADDI r1, r1, #100
    MUL r2, r0, r1
    STR r2, [fp, #-33]
    SUB r0, r0, r0
    ADDI r0, r0, #490
    LDR r1, [fp, #-33]
    ADD r2, r0, r1
    STR r2, [fp, #-34]
    LDR r0, [fp, #-32]
    LDR r1, [fp, #-34]
    STR r1, [r0, #0]
    LDR r0, [fp, #-30]
    SUB r1, r1, r1
    ADDI r1, r1, #9
    ADD r2, r0, r1
    STR r2, [fp, #-35]
    LDR r0, [fp, #-35]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    STR r1, [r0, #0]
    SUB r0, r0, r0
    ADDI r0, r0, #1005
    SUB r1, r1, r1
    ADDI r1, r1, #1
    STR r1, [r0, #0]
    LDR r0, [fp, #-11]
    LDR lr, [fp, #-1]
    LDR r4, [fp, #-2]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
exec_cmd:
    SUBI sp, sp, #2
    STR fp, [sp, #0]
    STR lr, [sp, #1]
    ADDI fp, sp, #2
    SUBI sp, sp, #42
    STR r0, [fp, #-3]
    BTN
    IN r2
    STR r2, [fp, #-4]
    LDR r0, [fp, #-4]
    STR r0, [fp, #-5]
    LDR r0, [fp, #-5]
    SUB r1, r1, r1
    ADDI r1, r1, #0
    SUB r2, r0, r1
    BEQ
    BR .L_asm_42
    SUB r2, r2, r2
    BR .L_asm_43
.L_asm_42:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_43:
    STR r2, [fp, #-6]
    LDR r0, [fp, #-6]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L42
    LDR r0, [fp, #-5]
    BL find_slot
    STR r0, [fp, #-7]
    LDR r0, [fp, #-7]
    STR r0, [fp, #-8]
    LDR r0, [fp, #-8]
    SUB r1, r1, r1
    ADDI r1, r1, #99
    SUB r2, r0, r1
    BEQ
    BR .L_asm_44
    SUB r2, r2, r2
    BR .L_asm_45
.L_asm_44:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_45:
    STR r2, [fp, #-9]
    LDR r0, [fp, #-9]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L44
    LDR r0, [fp, #-8]
    BL carregar_programa
    STR r0, [fp, #-10]
    LDR r0, [fp, #-10]
    STR r0, [fp, #-11]
    LDR r0, [fp, #-3]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    SUB r2, r0, r1
    BNE
    BR .L_asm_46
    SUB r2, r2, r2
    BR .L_asm_47
.L_asm_46:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_47:
    STR r2, [fp, #-12]
    LDR r0, [fp, #-12]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L46
    LDR r0, [fp, #-11]
    SUB r1, r1, r1
    ADDI r1, r1, #0
    SUB r2, r0, r1
    BEQ
    BR .L_asm_48
    SUB r2, r2, r2
    BR .L_asm_49
.L_asm_48:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_49:
    STR r2, [fp, #-13]
    LDR r0, [fp, #-13]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L48
    SUB r0, r0, r0
    ADDI r0, r0, #311
    SUB r1, r1, r1
    ADDI r1, r1, #1
    STR r1, [r0, #0]
    SUB r0, r0, r0
    ADDI r0, r0, #1004
    SUB r1, r1, r1
    ADDI r1, r1, #1
    STR r1, [r0, #0]
    SUB r0, r0, r0
    ADDI r0, r0, #1005
    SUB r1, r1, r1
    ADDI r1, r1, #1
    STR r1, [r0, #0]
    LDR r0, [fp, #-11]
    SUB r1, r1, r1
    ADDI r1, r1, #10
    MUL r2, r0, r1
    STR r2, [fp, #-14]
    SUB r0, r0, r0
    ADDI r0, r0, #209
    LDR r1, [fp, #-14]
    ADD r2, r0, r1
    STR r2, [fp, #-15]
    LDR r0, [fp, #-15]
    STR r0, [fp, #-8]
L50:
    LDR r1, [fp, #-8]
    LDR r0, [r1, #0]
    STR r0, [fp, #-16]
    LDR r0, [fp, #-16]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    SUB r2, r0, r1
    BNE
    BR .L_asm_50
    SUB r2, r2, r2
    BR .L_asm_51
.L_asm_50:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_51:
    STR r2, [fp, #-17]
    LDR r0, [fp, #-17]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L51
    SUB r0, r0, r0
    ADDI r0, r0, #0
    STR r0, [fp, #-18]
    BR L50
L51:
    SUB r0, r0, r0
    ADDI r0, r0, #311
    SUB r1, r1, r1
    ADDI r1, r1, #0
    STR r1, [r0, #0]
    SUB r0, r0, r0
    ADDI r0, r0, #500
    STR r0, [fp, #-18]
    LDR r0, [fp, #-18]
    LDR r1, [fp, #-18]
    ADD r2, r0, r1
    STR r2, [fp, #-19]
    SUB r0, r0, r0
    ADDI r0, r0, #1004
    LDR r1, [fp, #-19]
    STR r1, [r0, #0]
    SUB r0, r0, r0
    ADDI r0, r0, #1005
    SUB r1, r1, r1
    ADDI r1, r1, #1
    STR r1, [r0, #0]
    BR L49
L48:
    LDR r0, [fp, #-11]
    OUT r0
L49:
    BR L47
L46:
    LDR r0, [fp, #-11]
    OUT r0
L47:
    BR L45
L44:
L45:
    BR L43
L42:
L43:
    LDR lr, [fp, #-1]
    LDR r4, [fp, #-2]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
init_so:
    SUBI sp, sp, #2
    STR fp, [sp, #0]
    STR lr, [sp, #1]
    ADDI fp, sp, #2
    SUBI sp, sp, #42
    SUB r0, r0, r0
    ADDI r0, r0, #200
    STR r0, [fp, #-3]
L52:
    LDR r0, [fp, #-3]
    SUB r1, r1, r1
    ADDI r1, r1, #335
    SUB r2, r0, r1
    BCS
    BR .L_asm_52
    SUB r2, r2, r2
    BR .L_asm_53
.L_asm_52:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_53:
    STR r2, [fp, #-4]
    LDR r0, [fp, #-4]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L53
    LDR r0, [fp, #-3]
    SUB r1, r1, r1
    ADDI r1, r1, #0
    STR r1, [r0, #0]
    LDR r0, [fp, #-3]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    ADD r2, r0, r1
    STR r2, [fp, #-5]
    LDR r0, [fp, #-5]
    STR r0, [fp, #-3]
    BR L52
L53:
    SUB r0, r0, r0
    ADDI r0, r0, #206
    SUB r1, r1, r1
    ADDI r1, r1, #510
    STR r1, [r0, #0]
    SUB r0, r0, r0
    ADDI r0, r0, #208
    SUB r1, r1, r1
    ADDI r1, r1, #64
    STR r1, [r0, #0]
    SUB r0, r0, r0
    ADDI r0, r0, #209
    SUB r1, r1, r1
    ADDI r1, r1, #1
    STR r1, [r0, #0]
    SUB r0, r0, r0
    ADDI r0, r0, #1007
    SUB r1, r1, r1
    ADDI r1, r1, #0
    STR r1, [r0, #0]
    SUB r0, r0, r0
    ADDI r0, r0, #500
    STR r0, [fp, #-6]
    LDR r0, [fp, #-6]
    LDR r1, [fp, #-6]
    ADD r2, r0, r1
    STR r2, [fp, #-7]
    SUB r0, r0, r0
    ADDI r0, r0, #1004
    LDR r1, [fp, #-7]
    STR r1, [r0, #0]
    SUB r0, r0, r0
    ADDI r0, r0, #1006
    SUB r1, r1, r1
    ADDI r1, r1, #1
    STR r1, [r0, #0]
    SUB r0, r0, r0
    ADDI r0, r0, #1005
    SUB r1, r1, r1
    ADDI r1, r1, #1
    STR r1, [r0, #0]
    LDR lr, [fp, #-1]
    LDR r4, [fp, #-2]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
main:
    SUBI sp, sp, #2
    STR fp, [sp, #0]
    STR lr, [sp, #1]
    ADDI fp, sp, #2
    SUBI sp, sp, #42
    SUB r0, r0, r0
    ADDI r0, r0, #32
    STR r0, [fp, #-3]
    BL init_so
L54:
    SUB r0, r0, r0
    ADDI r0, r0, #1
    SUB r1, r1, r1
    ADDI r1, r1, #1
    SUB r2, r0, r1
    BNE
    BR .L_asm_54
    SUB r2, r2, r2
    BR .L_asm_55
.L_asm_54:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_55:
    STR r2, [fp, #-4]
    LDR r0, [fp, #-4]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L55
    SUB r0, r0, r0
    ADDI r0, r0, #1012
    SUB r1, r1, r1
    ADDI r1, r1, #0
    STR r1, [r0, #0]
    BTN
    IN r2
    STR r2, [fp, #-5]
    LDR r0, [fp, #-5]
    STR r0, [fp, #-6]
    SUB r0, r0, r0
    ADDI r0, r0, #1012
    LDR r1, [fp, #-6]
    STR r1, [r0, #0]
    LDR r0, [fp, #-6]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    SUB r2, r0, r1
    BNE
    BR .L_asm_56
    SUB r2, r2, r2
    BR .L_asm_57
.L_asm_56:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_57:
    STR r2, [fp, #-7]
    LDR r0, [fp, #-7]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L56
    SUB r0, r0, r0
    ADDI r0, r0, #0
    STR r0, [fp, #-8]
L58:
    LDR r0, [fp, #-8]
    SUB r1, r1, r1
    ADDI r1, r1, #10
    SUB r2, r0, r1
    BCS
    BR .L_asm_58
    SUB r2, r2, r2
    BR .L_asm_59
.L_asm_58:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_59:
    STR r2, [fp, #-9]
    LDR r0, [fp, #-9]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L59
    LDR r0, [fp, #-8]
    SUB r1, r1, r1
    ADDI r1, r1, #6
    MUL r2, r0, r1
    STR r2, [fp, #-10]
    LDR r0, [fp, #-10]
    BL hd_read
    STR r0, [fp, #-11]
    LDR r0, [fp, #-11]
    STR r0, [fp, #-12]
    LDR r0, [fp, #-12]
    SUB r1, r1, r1
    ADDI r1, r1, #0
    SUB r2, r0, r1
    BEQ
    BR .L_asm_60
    SUB r2, r2, r2
    BR .L_asm_61
.L_asm_60:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_61:
    STR r2, [fp, #-13]
    LDR r0, [fp, #-13]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L60
    LDR r0, [fp, #-12]
    OUT r0
    BTN
    IN r2
    STR r2, [fp, #-14]
    LDR r0, [fp, #-14]
    STR r0, [fp, #-15]
    BR L61
L60:
L61:
    LDR r0, [fp, #-8]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    ADD r2, r0, r1
    STR r2, [fp, #-16]
    LDR r0, [fp, #-16]
    STR r0, [fp, #-8]
    BR L58
L59:
    BR L57
L56:
L57:
    LDR r0, [fp, #-6]
    SUB r1, r1, r1
    ADDI r1, r1, #2
    SUB r2, r0, r1
    BNE
    BR .L_asm_62
    SUB r2, r2, r2
    BR .L_asm_63
.L_asm_62:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_63:
    STR r2, [fp, #-17]
    LDR r0, [fp, #-17]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L62
    BTN
    IN r2
    STR r2, [fp, #-18]
    LDR r0, [fp, #-18]
    STR r0, [fp, #-15]
    LDR r0, [fp, #-15]
    SUB r1, r1, r1
    ADDI r1, r1, #0
    SUB r2, r0, r1
    BEQ
    BR .L_asm_64
    SUB r2, r2, r2
    BR .L_asm_65
.L_asm_64:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_65:
    STR r2, [fp, #-19]
    LDR r0, [fp, #-19]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L64
    LDR r0, [fp, #-15]
    BL find_slot
    STR r0, [fp, #-20]
    LDR r0, [fp, #-20]
    SUB r1, r1, r1
    ADDI r1, r1, #99
    SUB r2, r0, r1
    BNE
    BR .L_asm_66
    SUB r2, r2, r2
    BR .L_asm_67
.L_asm_66:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_67:
    STR r2, [fp, #-21]
    LDR r0, [fp, #-21]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L66
    SUB r0, r0, r0
    ADDI r0, r0, #0
    BL find_slot
    STR r0, [fp, #-22]
    LDR r0, [fp, #-22]
    STR r0, [fp, #-23]
    LDR r0, [fp, #-23]
    SUB r1, r1, r1
    ADDI r1, r1, #99
    SUB r2, r0, r1
    BEQ
    BR .L_asm_68
    SUB r2, r2, r2
    BR .L_asm_69
.L_asm_68:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_69:
    STR r2, [fp, #-24]
    LDR r0, [fp, #-24]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L68
    LDR r0, [fp, #-23]
    LDR r1, [fp, #-15]
    BL hd_write
    BR L69
L68:
L69:
    BR L67
L66:
L67:
    BR L65
L64:
L65:
    BR L63
L62:
L63:
    LDR r0, [fp, #-6]
    SUB r1, r1, r1
    ADDI r1, r1, #3
    SUB r2, r0, r1
    BNE
    BR .L_asm_70
    SUB r2, r2, r2
    BR .L_asm_71
.L_asm_70:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_71:
    STR r2, [fp, #-25]
    LDR r0, [fp, #-25]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L70
    BTN
    IN r2
    STR r2, [fp, #-26]
    LDR r0, [fp, #-26]
    STR r0, [fp, #-15]
    LDR r0, [fp, #-15]
    SUB r1, r1, r1
    ADDI r1, r1, #0
    SUB r2, r0, r1
    BEQ
    BR .L_asm_72
    SUB r2, r2, r2
    BR .L_asm_73
.L_asm_72:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_73:
    STR r2, [fp, #-27]
    LDR r0, [fp, #-27]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L72
    LDR r0, [fp, #-15]
    BL find_slot
    STR r0, [fp, #-28]
    LDR r0, [fp, #-28]
    STR r0, [fp, #-23]
    LDR r0, [fp, #-23]
    SUB r1, r1, r1
    ADDI r1, r1, #99
    SUB r2, r0, r1
    BEQ
    BR .L_asm_74
    SUB r2, r2, r2
    BR .L_asm_75
.L_asm_74:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_75:
    STR r2, [fp, #-29]
    LDR r0, [fp, #-29]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L74
    BTN
    IN r2
    STR r2, [fp, #-30]
    LDR r0, [fp, #-30]
    STR r0, [fp, #-31]
    LDR r0, [fp, #-23]
    LDR r1, [fp, #-31]
    BL hd_write
    BR L75
L74:
L75:
    BR L73
L72:
L73:
    BR L71
L70:
L71:
    LDR r0, [fp, #-6]
    SUB r1, r1, r1
    ADDI r1, r1, #4
    SUB r2, r0, r1
    BNE
    BR .L_asm_76
    SUB r2, r2, r2
    BR .L_asm_77
.L_asm_76:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_77:
    STR r2, [fp, #-32]
    LDR r0, [fp, #-32]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L76
    BTN
    IN r2
    STR r2, [fp, #-33]
    LDR r0, [fp, #-33]
    STR r0, [fp, #-15]
    LDR r0, [fp, #-15]
    SUB r1, r1, r1
    ADDI r1, r1, #0
    SUB r2, r0, r1
    BEQ
    BR .L_asm_78
    SUB r2, r2, r2
    BR .L_asm_79
.L_asm_78:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_79:
    STR r2, [fp, #-34]
    LDR r0, [fp, #-34]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L78
    LDR r0, [fp, #-15]
    BL find_slot
    STR r0, [fp, #-35]
    LDR r0, [fp, #-35]
    STR r0, [fp, #-23]
    LDR r0, [fp, #-23]
    SUB r1, r1, r1
    ADDI r1, r1, #99
    SUB r2, r0, r1
    BEQ
    BR .L_asm_80
    SUB r2, r2, r2
    BR .L_asm_81
.L_asm_80:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_81:
    STR r2, [fp, #-36]
    LDR r0, [fp, #-36]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L80
    LDR r0, [fp, #-23]
    SUB r1, r1, r1
    ADDI r1, r1, #0
    BL hd_write
    BR L81
L80:
L81:
    BR L79
L78:
L79:
    BR L77
L76:
L77:
    LDR r0, [fp, #-6]
    SUB r1, r1, r1
    ADDI r1, r1, #5
    SUB r2, r0, r1
    BNE
    BR .L_asm_82
    SUB r2, r2, r2
    BR .L_asm_83
.L_asm_82:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_83:
    STR r2, [fp, #-37]
    LDR r0, [fp, #-37]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L82
    SUB r0, r0, r0
    ADDI r0, r0, #0
    BL exec_cmd
    BR L83
L82:
L83:
    LDR r0, [fp, #-6]
    SUB r1, r1, r1
    ADDI r1, r1, #6
    SUB r2, r0, r1
    BNE
    BR .L_asm_84
    SUB r2, r2, r2
    BR .L_asm_85
.L_asm_84:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_85:
    STR r2, [fp, #-38]
    LDR r0, [fp, #-38]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    BR L84
    SUB r0, r0, r0
    ADDI r0, r0, #1
    BL exec_cmd
    BR L85
L84:
L85:
    BR L54
L55:
    HALT
