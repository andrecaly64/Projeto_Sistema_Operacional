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