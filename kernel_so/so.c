/* SISTEMA OPERACIONAL UNIFICADO EM C- (kernel_so/so.c)
   Gravado nos Setores 2..26 do HD -> copiado pelo boot.s para RAM de instrucoes [64..1663]
   Gerencias: Processos, Memoria, Arquivos, E/S (DMA/HD) e Shell */

/* 1) GERENCIA DE PROCESSOS: ESCALONADOR ROUND-ROBIN (chamado pelo boot.s na ISR) */
int escalonador(void) {
    int pid;
    int causa;
    int base;

    pid = peek(310);                /* Le PID_ATUAL na RAM de dados [310] */
    causa = peek(1009);             /* Le causa da IRQ via MMIO 1009: 1 = Timer (20s), 2 = HALT */

    if (causa == 2) {
        base = 200 + pid * 10;
        poke(base + 9, 0);          /* HALT: zera status (+9) da PCB na RAM de dados (libera PID e blocos) */
    }

    poke(1006, 1);                  /* Ack via MMIO 1006: limpa pedido irq_timer no timer.v */

    /* Round-Robin circular entre PID 0..10 buscando a proxima PCB com status == 1 na RAM de dados */
    pid = pid + 1;
    if (pid == 11) {
        pid = 0;
    }
    base = 200 + pid * 10;
    while (peek(base + 9) != 1) {   /* Sempre termina pois o Shell (PID 0) mantem status == 1 */
        pid = pid + 1;
        if (pid == 11) {
            pid = 0;
        }
        base = 200 + pid * 10;
    }

    poke(310, pid);                 /* Atualiza PID_ATUAL na RAM de dados [310] */
    poke(1007, pid);                /* Atualiza PID exibido no LCD via MMIO 1007 (P:00..10) */

    if (peek(311) == 0) {           /* Checa flag sem preempcao na RAM de dados [311] */
        poke(1005, 1);              /* Religa Timer (MMIO 1005) apenas se nao estiver em cmd 6 */
    }
    causa = peek(base + 8);         /* Le EPC (endereco na RAM de instrucoes) da nova PCB */
    poke(1008, causa);              /* Grava novo EPC na porta MMIO 1008 para o RETI usar */

    return base;                    /* Devolve endereco da nova PCB (RAM de dados) ao boot.s */
}

/* 2) GERENCIA DE E/S: DRIVER DE DMA (HD -> RAM de instrucoes) E ACESSO DIRETO AO HD */
void dma_copia(int setor_hd, int addr_ram) {
    int busy;
    poke(1000, setor_hd);           /* MMIO 1000: setor de origem no HD (0..63) */
    poke(1001, addr_ram);           /* MMIO 1001: endereco destino na RAM de instrucoes */
    poke(1002, 1);                  /* MMIO 1002: dispara copia DMA de 1 setor (64 palavras) */
    busy = peek(1003);              /* MMIO 1003: le dma_busy (1 = copiando, 0 = concluido) */
    while (busy != 0) {
        busy = peek(1003);
    }
}

int hd_read(int addr) {
    poke(1010, addr);               /* MMIO 1010: escolhe endereco no HD (hd_emulado.v) */
    return peek(1011);              /* MMIO 1011: le a palavra direto do HD */
}

void hd_write(int addr, int val) {
    poke(1010, addr);               /* MMIO 1010: escolhe endereco no HD (hd_emulado.v) */
    poke(1011, val);                /* MMIO 1011: grava val direto no HD (persistente apos reset) */
}

/* 3) GERENCIA DE ARQUIVOS: BUSCA NA TABELA DO SETOR 0 DO HD (10 slots x 6 palavras) */
int find_slot(int target) {
    int i;
    int b;
    i = 0;
    while (i < 10) {
        b = i * 6;                  /* Endereco base do slot i no Setor 0 do HD (0, 6, 12..54) */
        if (hd_read(b) == target) {
            return b;               /* Retorna base do slot encontrado */
        }
        i = i + 1;
    }
    return 99;                      /* 99 = nao encontrado */
}

/* 4) GERENCIA DE PROCESSOS/MEMORIA: ALOCACAO DE PID LIVRE NA TABELA DE PCBs (RAM de dados) */
int alocar_pid(void) {
    int pid;
    pid = 1;                        /* Comeca em 1 pois PID 0 e sempre o Shell */
    while (pid < 11) {
        if (peek(200 + pid * 10 + 9) == 0) {  /* RAM de dados: PCBs em 200, 10 palavras cada, +9 = status */
            return pid;                       /* status == 0 -> PCB livre */
        }
        pid = pid + 1;
    }
    return 0;                       /* 0 = todas as 10 PCBs ocupadas */
}

/* GERENCIA DE MEMORIA (First-Fit): aloca 1 ou 2 blocos contiguos na RAM de instrucoes [2048..2815]
   Mapa de donos dos 12 blocos (blk = 0..11) fica na RAM de dados [320..331] */
int alocar_blocos(int num_setores) {
    int blk;
    int dono;
    int livre;
    blk = 0;
    while (blk < 12) {
        dono = peek(320 + blk);     /* Le na RAM de dados [320+blk] qual PID usou este bloco */
        livre = 0;
        if (dono == 0) {            /* Bloco nunca foi usado -> livre */
            livre = 1;
        } else {
            if (peek(200 + dono * 10 + 9) == 0) {  /* Dono ja encerrou com HALT (status==0) -> reutilizavel */
                livre = 1;
            }
        }
        if (livre == 1) {
            if (num_setores == 1) { /* Programa de 1 setor: 1 bloco ja basta */
                return blk;
            }
            if (blk < 11) {         /* Programa de 2 setores: precisa de 2 blocos contiguos (blk e blk+1) */
                dono = peek(320 + blk + 1);
                if (dono == 0) {
                    return blk;
                }
                if (peek(200 + dono * 10 + 9) == 0) {
                    return blk;
                }
            }
        }
        blk = blk + 1;
    }
    return 99;                      /* 99 = sem blocos livres na RAM de instrucoes */
}

/* 5) GERENCIA DE PROCESSOS: CARREGADOR DE PROGRAMAS (HD -> RAM de instrucoes + cria PCB) */
int carregar_programa(int slot) {
    int setor_ini;
    int num_setores;
    int pid;
    int blk;
    int base_ram;
    int k;
    int pcb;

    setor_ini = hd_read(slot + 1);  /* Le no Setor 0 do HD o setor inicial do binario */
    num_setores = hd_read(slot + 2);/* Le no Setor 0 do HD quantos setores o programa ocupa */
    poke(1005, 0);                  /* Pausa Timer (secao critica durante carga) */

    pid = alocar_pid();
    if (pid == 0) {
        poke(1005, 1);
        return 0;
    }

    blk = alocar_blocos(num_setores);
    if (blk == 99) {
        poke(1005, 1);
        return 0;
    }

    /* Copia setores do HD para RAM de instrucoes [2048 + blk * 64] via DMA */
    base_ram = 256;                 /* ADDI tem 10 bits com sinal (<= 511) */
    base_ram = base_ram * 8 + blk * 64;  /* 256 * 8 = 2048 positivo em 32 bits */
    k = 0;
    while (k < num_setores) {
        dma_copia(setor_ini + k, base_ram + k * 64);
        poke(320 + blk + k, pid);   /* Registra dono do bloco na RAM de dados [320..331] */
        k = k + 1;
    }

    /* Inicializa PCB[pid] na RAM de dados: EPC (RAM de instrucoes), SP (RAM de dados) e status */
    pcb = 200 + pid * 10;
    poke(pcb + 8, base_ram);        /* epc = inicio do programa na RAM de instrucoes */
    poke(pcb + 6, 490 + pid * 100); /* sp = pilha isolada na RAM de dados (590, 690, 790...) */
    poke(pcb + 9, 1);               /* status = 1 (pronto na fila do Round-Robin) */

    poke(1005, 1);                  /* Religa Timer */
    return pid;
}

/* 6) EXECUCAO DE COMANDOS 5 (COM PREEMPCAO) E 6 (SEM PREEMPCAO) */
void exec_cmd(int modo) {
    int a1;
    int a2;
    int b;
    int i;
    a1 = input1();                  /* Le ID do programa desejado nas chaves */
    if (a1 != 0) {
        b = find_slot(a1);          /* Busca o ID na tabela de arquivos do Setor 0 do HD */
        if (b != 99) {
            a2 = carregar_programa(b);  /* Carrega do HD para RAM de instrucoes e cria PCB */
            if (modo == 1) {
                if (a2 != 0) {
                    poke(311, 1);           /* RAM de dados [311] = 1: ativa modo sem preempcao */
                    poke(1004, 1);          /* MMIO 1004 = 1: forca Timer disparar troca imediata */
                    poke(1005, 1);          /* MMIO 1005 = 1: garante Timer ligado para a troca */
                    b = 209 + a2 * 10;      /* Endereco de PCB[a2].status na RAM de dados */
                    while (peek(b) == 1) {  /* Aguarda processo encerrar com HALT (status -> 0) */
                        i = 0;
                    }
                    poke(311, 0);           /* RAM de dados [311] = 0: volta ao modo preemptivo */
                    i = 500;
                    poke(1004, i + i);      /* Restaura quantum = 1000 (~20s) sem estourar 10 bits */
                    poke(1005, 1);          /* Religa Timer */
                } else {
                    output(a2);             /* Exibe 0 se nao houve PID/bloco disponivel */
                }
            } else {
                output(a2);                 /* No cmd 5, exibe o PID alocado no 7-seg */
            }
        }
    }
}

/* 7) INICIALIZACAO DO SO (executada uma vez no inicio da main) */
void init_so(void) {
    int i;
    int t;
    /* Zera na RAM de dados [200..334]: PCBs (200..309), PID_ATUAL (310), flag (311) e blocos (320..331) */
    i = 200;
    while (i < 335) {
        poke(i, 0);
        i = i + 1;
    }
    /* Cria PCB 0 (Shell) na RAM de dados [200..209] */
    poke(206, 510);                 /* sp inicial do Shell na RAM de dados */
    poke(208, 64);                  /* epc inicial na RAM de instrucoes */
    poke(209, 1);                   /* status = 1 (ativo) */

    /* Configura LCD (P:00) e Timer (quantum = 1000 ticks ~ 20s a 50 Hz) */
    poke(1007, 0);                  /* MMIO 1007: LCD exibe P:00 */
    t = 500;
    poke(1004, t + t);              /* MMIO 1004: limit = 1000 (via soma para caber em 10 bits) */
    poke(1006, 1);                  /* MMIO 1006: limpa IRQ pendente */
    poke(1005, 1);                  /* MMIO 1005: liga o Timer */
}

/* 8) SHELL INTERATIVO (PID 0) */
void main(void) {
    int cmd;
    int a1;
    int a2;
    int b;
    int i;
    int sec;

    init_so();

    while (1 == 1) {
        poke(1012, 0);              /* MMIO 1012: atualiza LCD para CMD:00 WAIT */
        cmd = input1();             /* Aguarda usuario escolher comando (1..6) nas chaves */
        poke(1012, cmd);            /* MMIO 1012: exibe comando selecionado no LCD */

        /* cmd 1: Listar todos os programas cadastrados no Setor 0 do HD */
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

        /* cmd 2: Criar programa no Setor 0 do HD (bloqueia ID 0 ou duplicado) */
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

        /* cmd 3: Renomear programa no Setor 0 do HD */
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

        /* cmd 4: Deletar programa no Setor 0 do HD (zera o ID no slot) */
        if (cmd == 4) {
            a1 = input1();
            if (a1 != 0) {
                b = find_slot(a1);
                if (b != 99) {
                    hd_write(b, 0);
                }
            }
        }

        /* cmd 5: Executar programa com preempcao (multitarefa Round-Robin) */
        if (cmd == 5) {
            exec_cmd(0);
        }

        /* cmd 6: Executar programa sem preempcao (dedicado ate HALT) */
        if (cmd == 6) {
            exec_cmd(1);
        }
    }
}