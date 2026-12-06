#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define HD_WORDS 4096
#define ROM_INIT "Processador_ARM/Processador_Quase_gcd_restored/single_port_rom_init.txt"
#define HD_HEX   "Processador_ARM/Processador_Quase_gcd_restored/hd_conteudo.hex"

static unsigned int hd[HD_WORDS];

static int eh_instrucao_asm(const char *linha) {
    int len;
    char tok[64] = "";
    if (sscanf(linha, "%63s", tok) != 1) return 0;
    if (tok[0] == '@' || tok[0] == '\0') return 0;
    len = (int)strlen(tok);
    if (tok[len - 1] == ':') return 0;
    if (tok[0] == '.') return 0;
    return 1;
}

static void anexar_setor_pad(FILE *out, const char *path) {
    int count = 0, i;
    char linha[256];
    FILE *in = fopen(path, "r");
    if (!in) { perror(path); exit(1); }
    while (fgets(linha, sizeof(linha), in)) {
        fputs(linha, out);
        if (linha[strlen(linha) - 1] != '\n') fputc('\n', out);
        if (eh_instrucao_asm(linha)) count++;
    }
    fclose(in);
    if (count > 64) {
        fprintf(stderr, "Erro: %s excedeu 64 instrucoes (%d)\n", path, count);
        exit(1);
    }
    for (i = count; i < 64; i++) {
        fprintf(out, "    NOP\n");
    }
}

static int ler_rom_para_buf(unsigned int *buf, int max_words) {
    int n = 0;
    char linha[256];
    FILE *f = fopen(ROM_INIT, "r");
    if (!f) { perror(ROM_INIT); exit(1); }
    while (fgets(linha, sizeof(linha), f) && n < max_words) {
        linha[strcspn(linha, "\r\n")] = '\0';
        if (strlen(linha) == 32) {
            buf[n++] = (unsigned int)strtoul(linha, NULL, 2);
        }
    }
    fclose(f);
    return n;
}

static void montar_para_hd(const char *asm_path, int org, int setor_dest, int max_setores) {
    unsigned int buf[1024] = {0};
    int i, n;
    char cmd[512];
    snprintf(cmd, sizeof(cmd), "./assembler %s --org %d > /dev/null", asm_path, org);
    if (system(cmd) != 0) {
        fprintf(stderr, "Falha ao montar %s\n", asm_path);
        exit(1);
    }
    n = ler_rom_para_buf(buf, max_setores * 64);
    for (i = 0; i < n; i++) {
        hd[setor_dest * 64 + i] = buf[i];
    }
}

static void compilar_c_para_hd(const char *c_path, int org, int setor_dest, int max_setores) {
    char cmd[256];
    snprintf(cmd, sizeof(cmd), "./compilador %s | sed -n '/^\\.data$/,$p' > /tmp/prog_pc4.s", c_path);
    if (system(cmd) != 0) {
        fprintf(stderr, "Falha ao compilar %s\n", c_path);
        exit(1);
    }
    montar_para_hd("/tmp/prog_pc4.s", org, setor_dest, max_setores);
}

int main(void) {
    int i;
    unsigned int kbuf[192] = {0};
    memset(hd, 0, sizeof(hd));

    /* 1) Kernel completo (Setores 1, 4 e 7) */
    FILE *kf = fopen("kernel_so/kernel_completo.s", "w");
    if (!kf) { perror("kernel_so/kernel_completo.s"); return 1; }
    anexar_setor_pad(kf, "kernel_so/setor1.s");
    anexar_setor_pad(kf, "kernel_so/setor4.s");
    anexar_setor_pad(kf, "kernel_so/setor7.s");
    fclose(kf);

    if (system("./assembler kernel_so/kernel_completo.s --org 0 > /dev/null") != 0) return 1;
    ler_rom_para_buf(kbuf, 192);
    for (i = 0; i < 64; i++) {
        hd[1 * 64 + i] = kbuf[i];
        hd[4 * 64 + i] = kbuf[64 + i];
        hd[7 * 64 + i] = kbuf[128 + i];
    }

    /* 2) sysexec nos Setores 5 e 6 (RAM[896..1023]) */
    montar_para_hd("kernel_so/setor5.s", 1024, 5, 2);

    /* 3) Shell em C- nos Setores 8..14 (RAM[200..647]) */
    compilar_c_para_hd("kernel_so/shell.c", 200, 8, 12);

    /* 4) Programas C- PIC nos Setores 16 e 18 */
    compilar_c_para_hd("teste/teste6.txt", 0, 20, 2);
    compilar_c_para_hd("teste/teste2.txt", 0, 22, 2);

    /* 5) Tabela do Setor 0: (id, setor_inicial, num_setores, flags) */
    hd[0] = 1; hd[1] = 20; hd[2] = 2; hd[3] = 1;  /* ID 1: Fatorial */
    hd[6] = 2; hd[7] = 22; hd[8] = 2; hd[9] = 1;  /* ID 2: MDC      */
    hd[60] = 30;                                  /* Proximo setor livre */

    FILE *out = fopen(HD_HEX, "w");
    if (!out) { perror(HD_HEX); return 1; }
    for (i = 0; i < HD_WORDS; i++) {
        fprintf(out, "%08x\n", hd[i]);
    }
    fclose(out);
    printf("Gerado %s com sucesso!\n", HD_HEX);
    return 0;
}