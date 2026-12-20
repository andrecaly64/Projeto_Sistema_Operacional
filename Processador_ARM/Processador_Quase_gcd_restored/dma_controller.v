// CONTROLADOR DE DMA (MMIO 1000..1003)
// Transfere blocos de 1 setor (64 palavras) do HD (hd_emulado.v)
// diretamente para a RAM de instrucoes (memoria_ram_intrucoes.v)
module dma_controller (clk, reset, cpu_addr, cpu_wdata, cpu_we, cpu_rdata, hd_addr, hd_data, ram_inst_addr, ram_inst_data, ram_inst_we, dma_busy);

input wire clk;
input wire reset;
input wire [9:0] cpu_addr;           // Endereco MMIO vindo da CPU (1000..1003)
input wire [31:0] cpu_wdata;         // Dado escrito pela CPU (STR / poke)
input wire cpu_we;                   // Sinal de escrita da CPU
output reg [31:0] cpu_rdata;         // Dado lido pela CPU (LDR / peek em 1003 = dma_busy)
output wire [11:0] hd_addr;          // Endereco enviado ao HD (hd_emulado.v)
input wire [31:0] hd_data;           // Palavra de 32 bits lida do HD
output reg [11:0] ram_inst_addr;     // Endereco destino na RAM de instrucoes (0..4095)
output reg [31:0] ram_inst_data;     // Palavra de 32 bits gravada na RAM de instrucoes
output reg ram_inst_we;              // Habilita escrita na RAM de instrucoes
output wire dma_busy;                // 1 = transferencia em andamento, 0 = ocioso

reg [5:0] reg_sector;                // Porta 1000: setor origem no HD (0..63)
reg [11:0] reg_dest_addr;            // Porta 1001: endereco inicial na RAM de instrucoes
reg reg_start;                       // Porta 1002: pulso de disparo da copia

// Maquina de estados de 4 estados (2 ciclos por palavra: 1 leitura HD + 1 escrita RAM)
localparam S_IDLE = 2'b00;
localparam S_READ_HD = 2'b01;
localparam S_WRITE_RAM = 2'b10;
localparam S_DONE = 2'b11;

reg [1:0] state;
reg [5:0] word_count;                // Contador de 0 a 63 (64 palavras = 1 setor)

assign dma_busy = (state != S_IDLE);
// Concatenacao de bits: {reg_sector, word_count} == reg_sector * 64 + word_count
assign hd_addr = {reg_sector, word_count};

// Escrita dos registradores de configuracao via MMIO (1000, 1001, 1002)
always @(posedge clk or posedge reset) begin
	if (reset) begin
		reg_sector <= 6'd0;
		reg_dest_addr <= 12'd0;
		reg_start <= 1'b0;
	end else begin
		reg_start <= 1'b0;           // Auto-limpa o pulso de disparo apos 1 ciclo
		
		if (cpu_we) begin
			case (cpu_addr)
				10'd1000: reg_sector <= cpu_wdata[5:0];
				10'd1001: reg_dest_addr <= cpu_wdata[11:0];
				10'd1002: reg_start <= cpu_wdata[0];
			endcase
		end
	end
end

// Leitura de status via MMIO (principalmente porta 1003 = dma_busy)
always @(*) begin
	case (cpu_addr)
		10'd1000: cpu_rdata = {26'd0, reg_sector};
		10'd1001: cpu_rdata = {20'd0, reg_dest_addr};
		10'd1002: cpu_rdata = {31'd0, reg_start};
		10'd1003: cpu_rdata = {31'd0, dma_busy};
		default: cpu_rdata = 32'd0;
	endcase
end

// FSM de transferencia: copia 64 palavras do HD para a RAM de instrucoes
always @(posedge clk or posedge reset) begin
	if (reset) begin
		state <= S_IDLE;
		word_count <= 6'd0;
		ram_inst_we <= 1'b0;
		ram_inst_addr <= 12'd0;
		ram_inst_data <= 32'd0;
	end else begin
		case (state)
			S_IDLE: begin
				ram_inst_we <= 1'b0;
				if (reg_start) begin
					word_count <= 6'd0;
					state <= S_READ_HD;
				end
			end
			
			// Aguarda 1 ciclo para leitura sincrona do HD (hd_emulado.v)
			S_READ_HD: begin
				ram_inst_we <= 1'b0;
				state <= S_WRITE_RAM;
			end
			
			// Grava a palavra lida do HD na RAM de instrucoes
			S_WRITE_RAM: begin
				ram_inst_addr <= reg_dest_addr + word_count;
				ram_inst_data <= hd_data;
				ram_inst_we <= 1'b1;
				
				if (word_count == 6'd63) begin
					state <= S_DONE;
				end else begin
					word_count <= word_count + 1'b1;
					state <= S_READ_HD;
				end
			end
			
			// Desliga escrita e libera dma_busy retornando a S_IDLE
			S_DONE: begin
				ram_inst_we <= 1'b0;
				state <= S_IDLE;
			end
			
			default: state <= S_IDLE;
		endcase
	end
end
endmodule
