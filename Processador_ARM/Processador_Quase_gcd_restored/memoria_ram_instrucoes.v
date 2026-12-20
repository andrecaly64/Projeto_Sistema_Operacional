// RAM DE INSTRUCOES (Memoria Principal de Codigo): 4096 palavras (12 bits)
// Mapa em execucao:
//   [0..63]     = boot.s (copiado pela BIOS no reset)
//   [64..1663]  = so.c   (copiado pelo boot.s via DMA)
//   [2048..2815]= 12 blocos de 64 palavras para programas de usuario
// Escrita exclusivamente pelo DMA (dma_we); lida pelo PC quando modo_boot == 0
module memoria_ram_intrucoes #(parameter DATA_WIDTH=32, parameter ADDR_WIDTH=12)
(
	input wire clk,
	input wire [(ADDR_WIDTH-1):0] addr,       // Endereco de busca vindo do PC (0..4095)
	output reg [(DATA_WIDTH-1):0] q,          // Instrucao lida de 32 bits
	input wire dma_we,                        // Escrita vinda exclusivamente do DMA
	input wire [(ADDR_WIDTH-1):0] dma_addr,   // Endereco destino do DMA (0..4095)
	input wire [(DATA_WIDTH-1):0] dma_data    // Instrucao vinda do HD via DMA
);
reg [DATA_WIDTH-1:0] ram [2**ADDR_WIDTH-1:0];

// Inicializacao padrao da RAM (sobrescrita dinamicamente pelo DMA a partir de hd_conteudo.txt)
initial begin
	$readmemb("single_port_rom_init.txt", ram);
end

// Escrita via DMA e leitura sincrona para o PC
always @(posedge clk) begin
	if (dma_we) begin
		ram[dma_addr] <= dma_data;
	end
	q <= ram[addr];
end

endmodule