// TOP-LEVEL DO PROCESSADOR RISC + PLATAFORMA DE HARDWARE DO SO (DE2-115)
// Arquitetura Harvard com 4 memorias:
//   - BIOS ROM (bios_rom.v): boot inicial (modo_boot == 1)
//   - HD Emulado (hd_emulado.v): 4096 palavras (64 setores) via hd_conteudo.txt
//   - RAM de Instrucoes (memoria_ram_intrucoes.v): 4096 palavras (12 bits, escrita pelo DMA)
//   - RAM de Dados (memoria_de_dados.v): 1024 palavras (0..999 RAM + 1000..1012 MMIO)
module Processador( clk, clk0, reset, reg_display1, reg_display0, reg_display2, reg_display3, imm8, imm8_2,
seg0, seg1, seg2, seg3, botao_bruto, key, seg4, seg5, seg6, seg7, reg_display4, reg_display5, reg_display6, reg_display7,
lcd_data, lcd_rs, lcd_rw, lcd_en, lcd_on, lcd_blon);
input clk0, reset;
output clk;
wire botao_pressionado;
input botao_bruto;
wire travado;
input key;
wire[1:0] contador;
reg [1:0] contador2;
input [7:0] imm8, imm8_2;
wire escrita_reg, sinal_mult2, escrita_mem, operando_ula, fonte_reg, pc_fonte, entrada_io, controle_out/*, imediato*/;
wire [3:0] operacao;
wire [31:0] instrucao, endereco_escrita, endereco_leitura;
wire [31:0] saida_ula;
wire negativo, positivo, zero;
wire [31:0] operando2, saida_extensor;
wire [31:0] saida_reg2, saida_reg1;
reg [4:0]  rd, cond;
reg [4:0] rn, rm;
reg [1:0] op;
reg [5:0] funct;
wire [31:0] dado_escrita;
wire [31:0] dado_leitura;
wire [31:0] saida_mult2, saida_mult3;
wire [1:0] imediato;
reg [9:0] imm10;
reg [11:0] imm12;
reg [23:0] imm24;
wire [31:0] r3, dado_reg;
wire [11:0] endereco_pc, prox_pc, prox_pc_final;
output [3:0] reg_display1, reg_display0, reg_display2, reg_display3, reg_display4, reg_display5, reg_display6, reg_display7;
output [6:0] seg0, seg1, seg2, seg3, seg4, seg5, seg6, seg7;
wire aguarda_botao;

output wire [7:0] lcd_data;
output wire       lcd_rs;
output wire       lcd_rw;
output wire       lcd_en;
output wire       lcd_on;
output wire       lcd_blon;

always@(*)
begin
contador2 = contador;
end

wire zero_travado, negativo_travado;
 
wire [11:0] pular_endereco;
wire [11:0] alvo_desvio;
 
wire pulso_fim;
wire escrita_reg_real;

// Detecta instrucao CPY pc, lr (r15 <- r14) usada no retorno de funcoes em C-
wire retorno_pc;
assign retorno_pc = (op == 2'b00) && (funct == 6'b000010) && (rd == 5'd15);

// Sincronizador e trava de soltura do botao: exige soltar KEY apos cada BTN
// para evitar multiplas leituras de input1() com o clock acelerado da CPU
reg btn_d1, btn_d2, btn_armado;
always @(posedge clk or posedge reset) begin
	if (reset) begin
		btn_d1 <= 1'b1;
		btn_d2 <= 1'b1;
		btn_armado <= 1'b1;
	end else begin
		btn_d1 <= botao_bruto;
		btn_d2 <= btn_d1;
		if (btn_d2 == 1'b1)
			btn_armado <= 1'b1;      // Botao solto: libera proximo BTN
		else if (!aguarda_botao)
			btn_armado <= 1'b0;      // Saiu de BTN ainda pressionado: desarma ate soltar
	end
end

// Trava o PC durante espera de botao (BTN) ou copia DMA na fase de BIOS
assign travado = (aguarda_botao & (btn_d2 | ~btn_armado)) | espera_dma;

wire pc_fonte_real;
wire [11:0] alvo_final;

// Decodificacao de desvios relativos PIC em 12 bits: BR (funct=000001) e BL (funct=000010)
wire eh_desvio_rel = (op == 2'b10) && (cond == 4'b1110) && ((funct == 6'b000001) || (funct == 6'b000010));
wire eh_bl = (op == 2'b10) && (cond == 4'b1110) && (funct == 6'b000010);
wire [11:0] alvo_b_incond = eh_desvio_rel ? (endereco_pc + imm12) : imm12;

// Bolha de 1 ciclo apos qualquer salto/IRQ/RETI devido a leitura sincrona da RAM de instrucoes
wire eh_pulo = (pc_fonte | retorno_pc | toma_interrupcao | sinal_reti) & ~travado;
reg bolha_fetch;
always @(posedge clk or posedge reset) begin
	if (reset)
		bolha_fetch <= 1'b0;
	else
		bolha_fetch <= eh_pulo & ~bolha_fetch;
end

// Prioridade de proximo PC: 1) Interrupcao -> addr 4 (boot.s), 2) Travado/Bolha -> mantem PC,
// 3) RETI -> EPC (1008), 4) CPY pc,reg -> ULA, 5) Desvios (B/BR/BL/condicional)
assign pc_fonte_real = pc_fonte | retorno_pc | travado | bolha_fetch | toma_interrupcao | sinal_reti;

assign alvo_final = toma_interrupcao ? 12'd4:       //PC <= 4 onde começa a interrupçao - prioridade maxima interrupçao
	(travado | bolha_fetch) ? endereco_pc:           //prioridade 2 - congelar PC
	sinal_reti ? epc:                                //prioridade 3 - retorno de interrupç~ao
	retorno_pc ? saida_ula[11:0]:                    //prioridade 4 - retorno de funçao em c-
		alvo_desvio;                                  //prioridade 5 - desvios normais

assign pular_endereco = prox_pc + 12'd1;
assign alvo_desvio = (cond == 4'b1110) ? alvo_b_incond : pular_endereco;

// Garante 1 unica escrita no banco de registradores por instrucao (bloqueada durante bolha_fetch)
wire precisa_gate_reg = (op == 2'b00) && (funct != 6'b111111);
assign escrita_reg_real = eh_bl ? (~bolha_fetch) :
	(precisa_gate_reg ? (escrita_reg & pulso_fim & ~bolha_fetch) : (escrita_reg & ~bolha_fetch));

always @(*)
begin
rm = instrucao[9:5];
rn = instrucao[19:15];
rd = instrucao[14:10];
cond = instrucao[31:28];
op = instrucao[27:26];
funct = instrucao[25:20];
imm10 = instrucao[9:0];     // Imediato de 10 bits com sinal (-512..+511) para ULA e LDR/STR
imm24 = instrucao[23:0];
imm12 = instrucao[11:0];    // Endereco/offset de 12 bits (0..4095 ou -2048..+2047) para B/BR/BL
end

wire [31:0] dma_rdata;
wire [11:0] hd_addr_wire;
wire [31:0] hd_data_wire;
wire [11:0] dma_ram_addr;
wire [31:0] dma_ram_data;
wire dma_ram_we;
wire dma_busy;

// Multiplexador de leitura de dados vs MMIO (1000..1012):
// 1008=EPC, 1009=Causa IRQ, 1011=Dado HD, >=1000=DMA, <1000=RAM de dados
wire [31:0] dado_memoria_final;
assign dado_memoria_final = (endereco_leitura[9:0] == 10'd1008) ? {20'd0, epc} :
                            (endereco_leitura[9:0] == 10'd1009) ? {30'd0, reg_irq_causa} :
                            (endereco_leitura[9:0] == 10'd1011) ? hd_data_wire :
                            (endereco_leitura[9:0] >= 10'd1000) ? dma_rdata : dado_leitura;

wire sinal_cli, sinal_sti, sinal_reti, sinal_halt;
wire irq_timer;
wire [31:0] timer_rdata;

// Registradores especiais de sistema: habilitacao de IRQ, EPC (12 bits), flags salvas e causa
reg interrupt_enable;
reg [11:0] epc;
reg epc_flag_z;
reg epc_flag_n;
reg [1:0] reg_irq_causa; // 0=nenhuma, 1=quantum(timer), 2=halt

// Disparo de interrupcao sincronizado no fim da instrucao (pulso_fim) e fora de bolha_fetch
wire toma_irq_timer;
wire toma_halt;
wire toma_interrupcao;
assign toma_irq_timer   = irq_timer & interrupt_enable & pulso_fim & ~bolha_fetch;
assign toma_halt        = sinal_halt & pulso_fim & ~bolha_fetch;
assign toma_interrupcao = toma_irq_timer | toma_halt;

// Maquina de controle de interrupcoes: CLI, STI, RETI, entrada de IRQ e escrita MMIO em EPC (1008)
always @(posedge clk or posedge reset) begin
	if (reset) begin
		interrupt_enable <= 1'b0;
		epc <= 12'd0;
		epc_flag_z <= 1'b0;
		epc_flag_n <= 1'b0;
		reg_irq_causa <= 2'd0;
	end else begin
		if (sinal_cli) begin
			interrupt_enable <= 1'b0;
		end else if (sinal_sti || sinal_reti) begin
			interrupt_enable <= 1'b1;
		end else if (toma_interrupcao) begin
			interrupt_enable <= 1'b0;                        // Bloqueia IRQs aninhadas na ISR
			epc <= travado ? endereco_pc : prox_pc[11:0];    // Salva ponto exato de retorno
			epc_flag_z <= zero_travado;
			epc_flag_n <= negativo_travado;
			reg_irq_causa <= toma_halt ? 2'd2 : 2'd1;        // 2=HALT, 1=Quantum do Timer
		end else if (escrita_mem && (endereco_escrita[9:0] == 10'd1008)) begin
			epc <= saida_reg2[11:0];                         // Kernel carrega EPC do proximo processo
		end
	end
end		

// Porta MMIO 1007: PID atual exibido no LCD (P:00..10)
reg [3:0] reg_pid_atual;
always @(posedge clk or posedge reset) begin
    if (reset) begin
        reg_pid_atual <= 4'd0;
    end else if (escrita_mem && (endereco_escrita[9:0] == 10'd1007)) begin
        reg_pid_atual <= saida_reg2[3:0];
    end
end
// Porta MMIO 1012: comando atual do Shell exibido no LCD (CMD:00..06)
reg [3:0] reg_cmd_shell;
always @(posedge clk or posedge reset) begin
    if (reset) begin
        reg_cmd_shell <= 4'd0;
    end else if (escrita_mem && (endereco_escrita[9:0] == 10'd1012)) begin
        reg_cmd_shell <= saida_reg2[3:0];
    end
end
// Controle da BIOS: inicia em modo_boot=1 (le bios_rom.v); ao chegar em PC=11
// (apos o DMA copiar o Setor 1 -> RAM de instrucoes [0..63]), passa para modo_boot=0
reg modo_boot;
wire espera_dma = modo_boot && dma_busy;
always @(posedge clk or posedge reset) begin
    if (reset) begin
        modo_boot <= 1'b1;
    end else if (modo_boot && (endereco_pc == 12'd11)) begin
        modo_boot <= 1'b0;
    end
end
// Para BL (eh_bl), grava PC+1 diretamente no registrador lr (r14)
wire [4:0] rd_reg_real = eh_bl ? 5'd14 : rd;
wire [31:0] dado_reg_real = eh_bl ? {20'd0, endereco_pc + 12'd1} : dado_reg;

contato1 (.clk0(clk0),.key(key),.clk(clk));
banco_de_registradores A1(.clk(clk),.sinal_escrita(escrita_reg_real),.r1(saida_reg1),.r2(saida_reg2),.dado(dado_reg_real),.rn(rn),.rd(rd_reg_real),.rm(saida_mult3),.r3(r3));
Ula T2(.r(saida_ula),.sel(operacao),.N(negativo),.Z(zero),.a(saida_reg1),.b(operando2));
//memoria_de_instrucoes B1(.clk(clk),.q(instrucao),.addr(endereco_pc));

wire [31:0] instrucao_bios;
wire [31:0] instrucao_ram;

// MUX de instrucao: seleciona BIOS no boot ou RAM de instrucoes durante o SO
bios_rom BIOS1(.clk(clk),.addr(endereco_pc[4:0]),.q(instrucao_bios));
memoria_ram_intrucoes B2(.clk(clk),.addr(endereco_pc),.q(instrucao_ram),.dma_we(dma_ram_we),.dma_addr(dma_ram_addr),.dma_data(dma_ram_data));
assign instrucao = modo_boot ? instrucao_bios : instrucao_ram;

// Acesso direto da CPU ao HD (Setor 0) via MMIO 1010 (endereco) e 1011 (dado)
// Enquanto dma_busy=1, o DMA tem prioridade exclusiva sobre o barramento do HD
reg [11:0] reg_hd_mmio_addr;
always @(posedge clk or posedge reset) begin
	if (reset) begin
		reg_hd_mmio_addr <= 12'd0;
	end else if (escrita_mem && (endereco_escrita[9:0] == 10'd1010)) begin
		reg_hd_mmio_addr <= saida_reg2[11:0];
	end
end

wire hd_mmio_we = escrita_mem && (endereco_escrita[9:0] == 10'd1011) && !dma_busy;
wire [11:0] hd_addr_mux = dma_busy ? hd_addr_wire : reg_hd_mmio_addr;

// HD simulado (64 setores): endereco vem do DMA (dma_busy=1) ou da CPU via MMIO 1010/1011
hd_emulado HD1(.clk(clk),.addr(hd_addr_mux),.data(saida_reg2),.we(hd_mmio_we),.q(hd_data_wire));

// Endereco MMIO compartilhado por DMA (1000..1003) e Timer (1004..1006)
wire [9:0] mmio_addr = escrita_mem ? endereco_escrita[9:0] : endereco_leitura[9:0];

// DMA: copia blocos de 64 palavras do HD (HD1) para a RAM de instrucoes (B2)
dma_controller DMA1(.clk(clk),.reset(reset),.cpu_addr(mmio_addr),.cpu_wdata(saida_reg2),.cpu_we(escrita_mem),.cpu_rdata(dma_rdata),.hd_addr(hd_addr_wire),.hd_data(hd_data_wire),.ram_inst_addr(dma_ram_addr),.ram_inst_data(dma_ram_data),.ram_inst_we(dma_ram_we),.dma_busy(dma_busy));

// Timer preemptivo: gera irq_timer a cada ~20s (limit=1000 a 50 Hz via prescaler)
timer TIMER1(.clk(clk),.reset(reset),.cpu_addr(mmio_addr),.cpu_wdata(saida_reg2),.cpu_we(escrita_mem),.cpu_rdata(timer_rdata),.irq(irq_timer));

//dma_controller DMA1(.clk(clk),.reset(reset),.cpu_addr(endereco_escrita[9:0]),.cpu_wdata(saida_reg2),.cpu_we(escrita_mem),.cpu_rdata(dma_rdata),.hd_addr(hd_addr_wire),.hd_data(hd_data_wire),.ram_inst_addr(dma_ram_addr),.ram_inst_data(dma_ram_data),.ram_inst_we(dma_ram_we),.dma_busy(dma_busy));

//timer TIMER1(.clk(clk),.reset(reset),.cpu_addr(endereco_escrita[9:0]),.cpu_wdata(saida_reg2),.cpu_we(escrita_mem),.cpu_rdata(timer_rdata),.irq(irq_timer));

// RAM de dados (1024 palavras): guarda PCBs (200..309), mapa de blocos (320..331) e pilhas
memoria_de_dados C1(.clk(clk),.q(dado_leitura),.data(saida_reg2),.read_addr(endereco_leitura),.write_addr(endereco_escrita),.we(escrita_mem));
multiplexador1 D1(.entrada1(saida_reg2),.saida(operando2),.entrada2(saida_extensor),.sel(operando_ula));
extensor_bit E1(.saida(saida_extensor),.entrada1(imm10),.entrada2(imm24),.entrada3(imm8),.entrada4(imm8_2),.sel(imediato));
multiplexador2 F1(.entrada1(saida_ula),.entrada2(/*dado_memoria_final*/dado_memoria_final),.saida(saida_mult2),.sel(sinal_mult2));

flags_reg FLAGS1(.clk(clk),.opcode(op),.Z_in(zero),.N_in(negativo),.Z_out(zero_travado),.N_out(negativo_travado));

/*unidade_de_controle G1(.funct(funct),.opcode(op),.cond(cond),.N(negativo_travado),.Z(zero_travado),.OperacaoULA(operacao),.PCFonte(pc_fonte),.entrada_io(entrada_io),
.Imediato(imediato),.EscritaReg(escrita_reg),.MemToReg(sinal_mult2),.EscritaMem(escrita_mem),.OperandoULA(operando_ula),.RegFonte(fonte_reg),
.controle_out(controle_out),.aguarda_botao(aguarda_botao));*/

unidade_de_controle G1 (
    .funct(funct),
    .opcode(op),
    .cond(cond),
    .N(negativo_travado),
    .Z(zero_travado),
    .OperacaoULA(operacao),
    .PCFonte(pc_fonte),
    .entrada_io(entrada_io),
    .Imediato(imediato),
    .EscritaReg(escrita_reg),
    .MemToReg(sinal_mult2),
    .EscritaMem(escrita_mem),
    .OperandoULA(operando_ula),
    .RegFonte(fonte_reg),
    .controle_out(controle_out),
    .aguarda_botao(aguarda_botao),
    .sinal_cli(sinal_cli),
    .sinal_sti(sinal_sti),
    .sinal_reti(sinal_reti),
    .sinal_halt(sinal_halt)
);

wire [3:0] prox_p1 = (reg_pid_atual == 4'd10) ? 4'd1 : reg_pid_atual + 4'd1;
wire [3:0] prox_p2 = (prox_p1 == 4'd10)        ? 4'd1 : prox_p1 + 4'd1;
wire [3:0] prox_p3 = (prox_p2 == 4'd10)        ? 4'd1 : prox_p2 + 4'd1;

lcd_controller LCD1 (
    .clk50M(clk0),
    .reset(reset),
    .pc_instrucao(endereco_pc),
    .pid_processo(reg_pid_atual),
	 .cmd_shell(reg_cmd_shell),
	 .esperando_btn(aguarda_botao & botao_bruto),
    .prox_proc1(prox_p1),
    .prox_proc2(prox_p2),
    .prox_proc3(prox_p3),
    .lcd_data(lcd_data),
    .lcd_rs(lcd_rs),
    .lcd_rw(lcd_rw),
    .lcd_en(lcd_en),
    .lcd_on(lcd_on),
    .lcd_blon(lcd_blon)
);

logica_memoria_de_dados H1(.escrita_mem(escrita_mem),.entrada(saida_ula),.saida1(endereco_leitura),.saida2(endereco_escrita));
multiplexador3 I1(.sinal_controle_reg(fonte_reg),.entrada1(rm),.entrada2(rd),.saida(saida_mult3));
PC J1(.pc(endereco_pc),.clk(clk),.prox_endereco(prox_pc_final),.reset(reset));

ula_pc K1(.entrada1(endereco_pc),.saida_pc(prox_pc),.clk(clk),.pulso_fim(pulso_fim),.reset(reset));

multiplexador_pc L1(.entrada1(prox_pc),.entrada2(alvo_final),.saida(prox_pc_final),.pc_fonte(pc_fonte_real));
out M1(.entrada(saida_mult2),.clock(clk),.d0(reg_display0),.d1(reg_display1),.d2(reg_display2),.d3(reg_display3),.controle(controle_out),.reset(reset));
mult_in N1(.controle(entrada_io),.entrada_in(saida_extensor),.saida_io(dado_reg),.saida_mult2(saida_mult2));

debounce BTN1(.clk(clk0),.botao_bruto(botao_bruto),.pulso_pressionado(botao_pressionado));

bcd chamada0 (.bcd(reg_display0),.seg(seg0));
bcd chamada1 (.bcd(reg_display1),.seg(seg1));
bcd chamada2 (.bcd(reg_display2),.seg(seg2));
bcd chamada3 (.bcd(reg_display3),.seg(seg3));
bcd chamada4 (.bcd(reg_display4),.seg(seg4));
bcd chamada5 (.bcd(reg_display5),.seg(seg5));
bcd chamada6 (.bcd(reg_display6),.seg(seg6));
bcd chamada7 (.bcd(reg_display7),.seg(seg7));
endmodule