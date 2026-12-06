stub_shell:
    @ Pausa Timer durante o lancamento inicial
    MOV r0, #0
    MOV r1, #1005
    STR r0, [r1, #0]

    @ --- Lanca Arquivo 0 (Setor 0, entrada 0: addr 1 = setor_ini) -> PID 1 em RAM[360] ---
    MOV r8, #1010
    MOV r1, #1
    STR r1, [r8, #0]
    MOV r8, #1011
    LDR r1, [r8, #0]        @ r1 = setor_inicial do arquivo 0
    MOV r2, #360
    MOV lr, #.ret_a0_p1
    B .dma_stub
.ret_a0_p1:
    ADDI r1, r1, #1
    MOV r2, #424
    MOV lr, #.ret_a0_p2
    B .dma_stub
.ret_a0_p2:
    MOV r8, #210            @ PCB 1
    MOV r9, #600
    STR r9, [r8, #6]        @ sp = 550
    MOV r9, #360
    STR r9, [r8, #8]        @ epc = 360
    MOV r9, #1
    STR r9, [r8, #9]        @ status = 1
    MOV r8, #320
    STR r9, [r8, #0]        @ bloco 0 = PID 1
    STR r9, [r8, #1]        @ bloco 1 = PID 1

    @ --- Lanca Arquivo 1 (Setor 0, entrada 1: addr 7 = setor_ini) -> PID 2 em RAM[488] ---
    MOV r8, #1010
    MOV r1, #7
    STR r1, [r8, #0]
    MOV r8, #1011
    LDR r1, [r8, #0]        @ r1 = setor_inicial do arquivo 1
    MOV r2, #488
    MOV lr, #.ret_a1_p1
    B .dma_stub
.ret_a1_p1:
    ADDI r1, r1, #1
    MOV r2, #552
    MOV lr, #.ret_a1_p2
    B .dma_stub
.ret_a1_p2:
    MOV r8, #220            @ PCB 2
    MOV r9, #950
    STR r9, [r8, #6]        @ sp = 598
    MOV r9, #488
    STR r9, [r8, #8]        @ epc = 488
    MOV r9, #1
    STR r9, [r8, #9]        @ status = 1
    MOV r9, #2
    MOV r8, #322
    STR r9, [r8, #0]        @ bloco 2 = PID 2
    STR r9, [r8, #1]        @ bloco 3 = PID 2

    @ Religa Timer e aguarda preempcao
    MOV r0, #1
    MOV r1, #1005
    STR r0, [r1, #0]
.idle:
    NOP
    B .idle

.dma_stub:
    MOV r8, #1000
    STR r1, [r8, #0]
    MOV r8, #1001
    STR r2, [r8, #0]
    MOV r8, #1002
    MOV r9, #1
    STR r9, [r8, #0]
.dma_stub_wait:
    MOV r8, #1003
    LDR r9, [r8, #0]
    MOV r10, #0
    SUB r0, r9, r10
    BEQ
    B .dma_stub_wait
    CPY pc, lr