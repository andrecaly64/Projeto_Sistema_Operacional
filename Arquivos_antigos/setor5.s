@ ==============================================================================================================================
@ SETORES 5..6 (RAM 1024..1151): CHAMADA DE SISTEMA sysexec
@ Le setor inicial e tamanho no Setor 0, Aloca um PID livre e 1 ou 2 blocos contiguos livres, Copia o programa PIC do HD via DMA
@ Inicializa PCB[pid], Retorna o PID alocado em r0, Sub-rotina .is_blk_free: retorna r4=1 se livre, 0 se ocupado
@ ==============================================================================================================================
sysexec:
    CPY r7, lr              @ salva retorno no Shell
    SUBI r3, r7, #0
    BCC
    B .lr_ok
    MOV r3, #256
    ADD r3, r3, r3
    ADD r3, r3, r3
    ADD r7, r7, r3          @ corrige extensao de sinal se retorno >= 512
.lr_ok:
    MOV r8, #1010
    ADDI r1, r0, #1
    STR r1, [r8, #0]
    MOV r8, #1011
    LDR r5, [r8, #0]        @ r5 = setor_ini (b + 1)
    MOV r8, #1010
    ADDI r1, r0, #2
    STR r1, [r8, #0]
    MOV r8, #1011
    LDR r6, [r8, #0]        @ r6 = num_setores (b + 2)
    MOV r0, #0
    MOV r8, #1005
    STR r0, [r8, #0]        @ pausa Timer

    @ Procura PID livre (1..10)
    MOV r1, #1
    MOV r9, #10
.find_pid:
    MUL r8, r1, r9
    ADDI r8, r8, #200
    LDR r2, [r8, #9]
    SUB r3, r2, r0
    BEQ
    B .next_pid
    B .got_pid
.next_pid:
    ADDI r1, r1, #1
    SUBI r3, r1, #11
    BEQ
    B .find_pid
    B .exec_fail

.got_pid:
    @ Procura bloco contiguo livre em 320..331 (1280..2047)
    MOV r2, #0
.find_blk:
    CPY r8, r2
    BL .is_blk_free
    SUBI r3, r4, #1
    BEQ
    B .next_blk
    SUBI r3, r6, #1
    BEQ
    B .chk_b2
    B .got_blk
.chk_b2:
    SUBI r3, r2, #11
    BCC
    B .next_blk
    ADDI r8, r2, #1
    BL .is_blk_free
    SUBI r3, r4, #1
    BEQ
    B .next_blk
    B .got_blk
.next_blk:
    ADDI r2, r2, #1
    SUBI r3, r2, #12
    BEQ
    B .find_blk
.exec_fail:
    MOV r0, #1
    MOV r8, #1005
    STR r0, [r8, #0]
    MOV r0, #0
    CPY pc, r7

.got_blk:
    @ base_ram (r10) = 1280 + blk * 64
    MOV r8, #64
    MUL r10, r2, r8
    MOV r8, #320
    ADD r10, r10, r8
    ADD r10, r10, r8
    ADD r10, r10, r8
    ADD r10, r10, r8
    CPY r4, r10
.dma_loop:
    MOV r8, #1000
    STR r5, [r8, #0]
    MOV r8, #1001
    STR r4, [r8, #0]
    MOV r8, #1002
    MOV r3, #1
    STR r3, [r8, #0]
.w_dma:
    MOV r8, #1003
    LDR r3, [r8, #0]
    SUB r3, r3, r0
    BEQ
    B .w_dma
    ADDI r8, r2, #320
    STR r1, [r8, #0]
    ADDI r2, r2, #1
    ADDI r5, r5, #1
    ADDI r4, r4, #64
    SUBI r3, r6, #1
    CPY r6, r3
    BEQ
    B .dma_loop

    @ Inicializa PCB (200 + pid * 10)
    MUL r8, r1, r9
    ADDI r8, r8, #200
    STR r10, [r8, #8]       @ epc = base_ram
    SUBI r3, r1, #1
    MOV r4, #100
    MUL r3, r3, r4
    MOV r4, #500
    ADD r3, r3, r4
    ADDI r3, r3, #90
    STR r3, [r8, #6]        @ sp = 590 + (pid - 1) * 100
    MOV r3, #1
    STR r3, [r8, #9]        @ status = 1
    MOV r8, #1005
    STR r3, [r8, #0]        @ religa Timer
    CPY r0, r1              @ retorna PID
    CPY pc, r7

.is_blk_free:
    ADDI r8, r8, #320
    LDR r3, [r8, #0]
    SUB r4, r3, r0
    BEQ
    B .chk_st
    MOV r4, #1
    CPY pc, lr
.chk_st:
    MUL r8, r3, r9
    ADDI r8, r8, #200
    LDR r4, [r8, #9]
    SUB r4, r4, r0
    BEQ
    B .blk_busy
    MOV r4, #1
    CPY pc, lr
.blk_busy:
    MOV r4, #0
    CPY pc, lr