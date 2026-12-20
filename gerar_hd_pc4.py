import subprocess
from pathlib import Path

# Capacidade total do HD simulado: 64 setores x 64 palavras de 32 bits = 4096 palavras
HD_WORDS = 4096
ROM_INIT = Path("Processador_ARM/Processador_Quase_gcd_restored/single_port_rom_init.txt")
HD_BIN = Path("Processador_ARM/Processador_Quase_gcd_restored/hd_conteudo.txt")

hd = ["0" * 32] * HD_WORDS


def para_bin32(valor: int) -> str:
    """Converte um inteiro para string binária de 32 bits (formato lido pelo $readmemb)."""
    return f"{valor & 0xFFFFFFFF:032b}"


def eh_instrucao_asm(linha: str) -> bool:
    """Retorna True se a linha Assembly gera uma instrução de máquina."""
    tokens = linha.strip().split()
    if not tokens:
        return False
    tok = tokens[0]
    return not (tok.startswith("@") or tok.endswith(":") or tok.startswith("."))


def ler_setor_com_pad(caminho: str) -> str:
    """Lê um arquivo Assembly de 1 setor e completa com NOP até fechar 64 instruções."""
    linhas = Path(caminho).read_text().splitlines(keepends=True)
    qtd = sum(1 for l in linhas if eh_instrucao_asm(l))
    if qtd > 64:
        raise RuntimeError(f"Erro: {caminho} excedeu 64 instrucoes ({qtd})")
    texto = "".join(linhas)
    if texto and not texto.endswith("\n"):
        texto += "\n"
    return texto + ("    NOP\n" * (64 - qtd))


def ler_rom(max_words: int) -> list[str]:
    """Lê as palavras binárias de 32 bits geradas pelo assembler."""
    palavras = [l.strip() for l in ROM_INIT.read_text().splitlines() if len(l.strip()) == 32]
    return palavras[:max_words]


def compilar_c_para_asm(c_path: str) -> str:
    """Compila um arquivo C- e retorna apenas o código Assembly a partir de .data."""
    res = subprocess.run(["./compilador", c_path], check=True, capture_output=True, text=True)
    linhas = res.stdout.splitlines(keepends=True)
    inicio = next(i for i, l in enumerate(linhas) if l.strip() == ".data")
    return "".join(linhas[inicio:])


def montar_para_hd(asm_path: str, org: int, setor_dest: int, max_setores: int) -> None:
    """Monta um arquivo Assembly com endereço base `org` e grava nos setores de destino do HD."""
    subprocess.run(["./assembler", asm_path, "--org", str(org)], check=True, stdout=subprocess.DEVNULL)
    for i, palavra in enumerate(ler_rom(max_setores * 64)):
        hd[setor_dest * 64 + i] = palavra


def compilar_c_para_hd(c_path: str, org: int, setor_dest: int, max_setores: int) -> None:
    """Compila um programa C-, monta e grava nos setores de destino do HD."""
    Path("/tmp/prog_pc4.s").write_text(compilar_c_para_asm(c_path))
    montar_para_hd("/tmp/prog_pc4.s", org, setor_dest, max_setores)


def main() -> None:
    """Monta a imagem completa do HD: boot_isr + so.c, 10 programas C- e tabela do Setor 0."""
    # 1) SO unificado: boot_isr.s (Setor 1 -> RAM[0..63]) + so.c (Setores 2..26 -> RAM[64..1663])
    so_completo = ler_setor_com_pad("kernel_so/boot.s") + compilar_c_para_asm("kernel_so/so.c")
    Path("kernel_so/so_completo.s").write_text(so_completo)
    subprocess.run(["./assembler", "kernel_so/so_completo.s", "--org", "0"], check=True, stdout=subprocess.DEVNULL)

    so_bin = ler_rom(26 * 64)
    if len(so_bin) > 26 * 64:
        raise RuntimeError(f"SO excedeu 26 setores ({len(so_bin)} palavras)")
    for i, palavra in enumerate(so_bin):
        hd[1 * 64 + i] = palavra  # Setor 1 = boot.s; Setores 2..26 = so.c

    # 2) 10 programas de usuário em C- PIC (Setores 27..41)
    programas = [
        (1,  "teste/teste6.c",  27, 2),  # ID 1:  Fatorial
        (2,  "teste/teste2.c",  29, 2),  # ID 2:  MDC
        (3,  "teste/teste5.c",  31, 2),  # ID 3:  Primo
        (4,  "teste/teste7.c",  33, 2),  # ID 4:  Potencia
        (5,  "teste/teste9.c",  35, 1),  # ID 5:  Fibonacci
        (6,  "teste/teste10.c", 36, 2),  # ID 6:  Raiz Inteira
        (7,  "teste/teste11.c", 38, 1),  # ID 7:  Soma 1..N
        (8,  "teste/teste12.c", 39, 1),  # ID 8:  Soma a + b
        (9,  "teste/teste13.c", 40, 1),  # ID 9:  Resto a mod b
        (10, "teste/teste14.c", 41, 1),  # ID 10: Maximo(a, b)0
    ]

    # 3) Grava cada programa no HD e preenche a tabela de arquivos do Setor 0
    for idx, (prog_id, arquivo, setor_ini, num_setores) in enumerate(programas):
        compilar_c_para_hd(arquivo, org=0, setor_dest=setor_ini, max_setores=num_setores)
        base = idx * 6
        hd[base + 0] = para_bin32(prog_id)
        hd[base + 1] = para_bin32(setor_ini)
        hd[base + 2] = para_bin32(num_setores)
        hd[base + 3] = para_bin32(1)  # ativo

    hd[60] = para_bin32(42)  # proximo setor livre

    HD_BIN.write_text("\n".join(hd) + "\n")
    print(f"Gerado {HD_BIN} com sucesso! (SO: {len(so_bin)} palavras / {(len(so_bin)+63)//64} setores)")


if __name__ == "__main__":
    main()