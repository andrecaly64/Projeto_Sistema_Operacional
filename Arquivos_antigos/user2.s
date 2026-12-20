Analisando o arquivo: teste/teste6.txt
Análise sintática concluída com sucesso.

Árvore sintática gerada:
  TIPO int 
    DECLARACAO DE FUNCAO: fatorial
      TIPO int 
        DECLARACAO DE VARIAVEL: n
      TIPO int 
        DECLARACAO DE VARIAVEL: res
      ATRIBUICAO 
        ID: res
        NUM: 1
      while 
        OPERADOR: > 
          ID: n
          NUM: 1
        ATRIBUICAO 
          ID: res
          OPERADOR: * 
            ID: res
            ID: n
        ATRIBUICAO 
          ID: n
          OPERADOR: - 
            ID: n
            NUM: 1
      return 
        ID: res
  TIPO void 
    DECLARACAO DE FUNCAO: main
      void 
      TIPO int 
        DECLARACAO DE VARIAVEL: n
      ATRIBUICAO 
        ID: n
        CHAMADA DE FUNCAO: input
      CHAMADA DE FUNCAO: output
        CHAMADA DE FUNCAO: fatorial
          ID: n

Tabela de Símbolos:
Name     | Scope        | Tipo ID      | Tipo dado | Linhas
-------------------------------------------------------------
main     | global       | func         | void     | 11 
input    | global       | func         | int      | 14 
res      | fatorial     | var          | int      | 9 6 6 4 3 
n        | main         | var          | int      | 15 14 13 
n        | fatorial     | var          | int      | 7 7 6 5 2 
output   | global       | func         | void     | 15 
fatorial | global       | func         | int      | 15 1 

Código Intermediário:

(LABEL, fatorial, -, -)
(FORMAL_PARAM, n, -, -)
(ASSIGN, 1, -, res)
(LABEL, L0, -, -)
(GT, n, 1, _t0)
(IF_FALSE, _t0, -, L1)
(MULT, res, n, _t1)
(ASSIGN, _t1, -, res)
(SUB, n, 1, _t2)
(ASSIGN, _t2, -, n)
(GOTO, -, -, L0)
(LABEL, L1, -, -)
(RETURN, res, -, -)
(LABEL, main, -, -)
(CALL, input, -, _t3)
(ASSIGN, _t3, -, n)
(PARAM, n, -, -)
(CALL, fatorial, -, _t4)
(PARAM, _t4, -, -)
(CALL, output, -, -)
(HALT, -, -, -)
.data

.text
.global main

    B main
fatorial:
    SUBI sp, sp, #8
    STR fp, [sp, #0]
    STR lr, [sp, #4]
    ADDI fp, sp, #8
    SUBI sp, sp, #40
    STR r0, [fp, #-12]
    SUB r0, r0, r0
    ADDI r0, r0, #1
    STR r0, [fp, #-16]
L0:
    LDR r0, [fp, #-12]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    SUB r2, r0, r1
    BLS
    B .L_asm_0
    SUB r2, r2, r2
    B .L_asm_1
.L_asm_0:
    SUB r2, r2, r2
    ADDI r2, r2, #1
.L_asm_1:
    STR r2, [fp, #-20]
    LDR r0, [fp, #-20]
    SUB r1, r1, r1
    SUB r2, r0, r1
    BNE
    B L1
    LDR r0, [fp, #-16]
    LDR r1, [fp, #-12]
    MUL r2, r0, r1
    STR r2, [fp, #-24]
    LDR r0, [fp, #-24]
    STR r0, [fp, #-16]
    LDR r0, [fp, #-12]
    SUB r1, r1, r1
    ADDI r1, r1, #1
    SUB r2, r0, r1
    STR r2, [fp, #-28]
    LDR r0, [fp, #-28]
    STR r0, [fp, #-12]
    B L0
L1:
    LDR r0, [fp, #-16]
    LDR lr, [fp, #-4]
    LDR r4, [fp, #-8]
    CPY sp, fp
    CPY fp, r4
    CPY r15, r14
main:
    SUBI sp, sp, #8
    STR fp, [sp, #0]
    STR lr, [sp, #4]
    ADDI fp, sp, #8
    SUBI sp, sp, #40
    SUB r0, r0, r0
    ADDI r0, r0, #32
    STR r0, [fp, #-12]
    BTN
    IN r2
    STR r2, [fp, #-16]
    LDR r0, [fp, #-16]
    STR r0, [fp, #-20]
    LDR r0, [fp, #-20]
    MOV r4, #.L_asm_2
    CPY lr, r4
    B fatorial
.L_asm_2:
    STR r0, [fp, #-24]
    LDR r0, [fp, #-24]
    OUT r0
    HALT
