// BIOS ROM: memoria somente leitura executada apenas no reset (modo_boot == 1)
// Programa o DMA via MMIO (1000..1002) para copiar o Setor 1 do HD (boot.s)
// para a RAM de instrucoes [0..63]. Em PC == 11, Processador.v zera modo_boot
// e a CPU passa a executar boot.s direto da RAM de instrucoes [11].
module bios_rom(clk, addr, q);

input wire clk;
input wire [4:0] addr;    // Endereco de 5 bits (0..31) vindo do PC
output reg [31:0] q;      // Instrucao de 32 bits entregue quando modo_boot == 1

reg [31:0] rom [0:31];

initial begin
    rom[0]  = 32'b11100011111100000000011111101000; // MOV r1, #1000    (MMIO 1000: setor origem DMA)
    rom[1]  = 32'b11100011111100000000100000000001; // MOV r2, #1       (Setor 1 do HD: boot.s)
    rom[2]  = 32'b11100100000000001000100000000000; // STR r2, [r1, #0] (grava Setor 1 em MMIO 1000)
    rom[3]  = 32'b11100011111100000000011111101001; // MOV r1, #1001    (MMIO 1001: destino na RAM de instrucoes)
    rom[4]  = 32'b11100011111100000000100000000000; // MOV r2, #0       (endereco 0 da RAM de instrucoes)
    rom[5]  = 32'b11100100000000001000100000000000; // STR r2, [r1, #0] (grava 0 em MMIO 1001)
    rom[6]  = 32'b11100011111100000000011111101010; // MOV r1, #1002    (MMIO 1002: disparo DMA)
    rom[7]  = 32'b11100011111100000000100000000001; // MOV r2, #1       (iniciar copia de 64 palavras)
    rom[8]  = 32'b11100100000000001000100000000000; // STR r2, [r1, #0] (dispara DMA: HD Setor 1 -> RAM de instrucoes [0..63])
    rom[9]  = 32'b11101110000000000000000000000000; // NOP              (espera_dma trava PC ate dma_busy == 0)
    rom[10] = 32'b11101110000000000000000000000000; // NOP
    rom[11] = 32'b11101000000000000000000000000000; // B 0              (em PC=11 modo_boot vira 0 e CPU entra em RAM de instrucoes [11])
    rom[12] = 32'b11101110000000000000000000000000; // NOP
    rom[13] = 32'b11101110000000000000000000000000; // NOP
    rom[14] = 32'b11101110000000000000000000000000; // NOP
    rom[15] = 32'b11101110000000000000000000000000; // NOP
end

always @(posedge clk) begin
	q <= rom[addr];
end

endmodule
