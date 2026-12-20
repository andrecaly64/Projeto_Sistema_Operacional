// ====================================================================
// HD EMULADO (Memoria Secundaria / Disco): 4096 palavras de 32 bits
// Organizacao: 64 setores x 64 palavras (Setor 0=FS, 1=boot.s, 2..26=so.c, 27..41=10 programas)
// - Lido em blocos de 64 palavras pelo DMA (dma_controller.v) -> RAM de instrucoes
// - Lido/escrito palavra a palavra pela CPU via MMIO 1010/1011 (hd_read/hd_write no Setor 0)
// ====================================================================
module hd_emulado (clk, addr, data, we, q);

input wire clk;
input wire [11:0] addr;    // Endereco de 12 bits (0..4095): 6 bits de setor + 6 bits de palavra
input wire [31:0] data;    // Dado a gravar (usado em hd_write no Setor 0 via MMIO 1011)
input wire we;             // Habilita escrita (hd_mmio_we, bloqueado enquanto dma_busy == 1)
output reg [31:0] q;       // Palavra lida de 32 bits (enviada ao DMA ou MMIO 1011)

reg [31:0] storage [0:4095];

// Carrega na sintese a imagem binaria completa do disco gerada por gerar_hd_pc4.py
initial begin
	$readmemb("hd_conteudo.txt", storage);
end

// Leitura e escrita sincronas (escrita no Setor 0 persiste mesmo apos reset em SW17)
always @(posedge clk) begin
	if (we) begin
		storage[addr] <= data;
	end
	q <= storage[addr];
end

endmodule
