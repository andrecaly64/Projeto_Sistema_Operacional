/* Le uma palavra do Setor 0 do HD via portas MMIO 1010 (endereco) e 1011 (dado) */
int hd_read(int addr) {
    poke(1010, addr);
    return peek(1011);
}

/* Grava uma palavra no Setor 0 do HD via portas MMIO 1010 (endereco) e 1011 (dado) */
void hd_write(int addr, int val) {
    poke(1010, addr);
    poke(1011, val);
}

/* Procura na tabela do Setor 0 o slot cujo ID == target. Retorna o deslocamento base ou 99 se nao encontrar. */
int find_slot(int target) {
    int i;
    int b;
    i = 0;
    while (i < 10) {
        b = i * 6;
        if (hd_read(b) == target) {
            return b;
        }
        i = i + 1;
    }
    return 99;
}

/* Executa um programa do Setor 0:*/
void exec_programas(int modo) {
    int a1;
    int a2;
    int b;
    int i;
    a1 = input1();
    if (a1 != 0) {
        b = find_slot(a1);
        if (b != 99) {
            a2 = sysexec(b, 0);
            if (modo == 1) {
                if (a2 != 0) {
                    poke(311, 1);           /* Sinaliza modo sem preempcao para o setor7 */
                    poke(1004, 1);          /* Quantum de 1 tick para trocar imediatamente */
                    poke(1005, 1);          /* Garante Timer ativo para disparar a troca */
                    b = 209 + a2 * 10;      /* Endereco do campo status da PCB[a2] */
                    while (peek(b) == 1) {  /* Aguarda processo encerrar via HALT */
                        i = 0;
                    }
                    poke(311, 0);           /* Restaura modo normal (com preempcao) */
                    i = 500;
                    poke(1004, i + i);      /* Restaura quantum = 1000 sem estourar 10 bits */
                    poke(1005, 1);          /* Religa Timer */
                } else {
                    output(a2);             /* Exibe 0 se nao houver PID/bloco livre */
                }
            } else {
                output(a2);                 /* No cmd 5, exibe o PID alocado no 7-seg */
            }
        }
    }
}

void main(void) {
    int cmd;
    int a1;
    int a2;
    int b;
    int i;
    int sec;

    cmd = 1;
    while (1 == 1) {
        poke(1012, 0);      /* Atualiza LCD para CMD:00 WAIT */
        cmd = input1();
        poke(1012, cmd);    /* Exibe comando selecionado no LCD */

        /* Listar todos os programas cadastrados no Setor 0 */
        if (cmd == 1) {
            i = 0;
            while (i < 10) {
                sec = hd_read(i * 6);
                if (sec != 0) {
                    output(sec);
                    a1 = input1();
                }
                i = i + 1;
            }
        }

        /* Criar programa novo (bloqueia ID 0 ou ID ja existente) */
        if (cmd == 2) {
            a1 = input1();
            if (a1 != 0) {
                if (find_slot(a1) == 99) {
                    b = find_slot(0);
                    if (b != 99) {
                        hd_write(b, a1);
                    }
                }
            }
        }

        /* Renomear programa (troca o ID no Setor 0) */
        if (cmd == 3) {
            a1 = input1();
            if (a1 != 0) {
                b = find_slot(a1);
                if (b != 99) {
                    a2 = input1();
                    hd_write(b, a2);
                }
            }
        }

        /* Deletar programa (zera o ID do slot no Setor 0) */
        if (cmd == 4) {
            a1 = input1();
            if (a1 != 0) {
                b = find_slot(a1);
                if (b != 99) {
                    hd_write(b, 0);
                }
            }
        }

        /* Executar programa com preempcao (multitarefa Round-Robin) */
        if (cmd == 5) {
            exec_programas(0);
        }

        /* Executar programa sem preempcao (execucao exclusiva ate HALT) */
        if (cmd == 6) {
            exec_programas(1);
        }
    }
}