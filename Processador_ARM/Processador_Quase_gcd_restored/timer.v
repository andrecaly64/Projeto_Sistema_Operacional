// TIMER PREEMPTIVO DO SO (MMIO 1004..1006)
//   1004 = limit  (1000 ticks a 50 Hz = quantum de ~20s)
//   1005 = enable (1 = ligado no cmd 5 / normal, 0 = pausado na ISR e cmd 6)
//   1006 = ack    (escrever 1 limpa o pedido de interrupcao irq)
module timer(clk, reset, cpu_addr, cpu_wdata, cpu_we, cpu_rdata, irq);

input wire clk;              // Clock da CPU (5 kHz vindo de contato1.v)
input wire reset;
input wire [9:0] cpu_addr;   // Endereco MMIO (1004..1006)
input wire [31:0] cpu_wdata; // Valor escrito pela CPU (poke / STR)
input wire cpu_we;
output reg [31:0] cpu_rdata;
output reg irq;              // Pedido de interrupcao enviado ao Processador.v

reg [31:0] counter;          // Conta ticks de 50 Hz ate atingir limit
reg [31:0] limit;            // Quantum configurado pelo SO (1000 ~ 20s; 1 no cmd 6)
reg [9:0] prescaler;         // Divide clk (5 kHz) por 100 (0..99) -> base fixa de 50 Hz
reg enable;

always @(posedge clk or posedge reset) begin
	if (reset) begin
		counter <= 32'd0;
		prescaler <= 10'd0;
		limit <= 32'd50000;
		enable <= 1'b0;      // Inicia desligado ate init_so() configurar as PCBs
		irq <= 1'b0;
	end else begin
		// Configuracao via MMIO
		if(cpu_we) begin
			case (cpu_addr)
				10'd1004: limit <= cpu_wdata;
				10'd1005: enable <= cpu_wdata;
				10'd1006: irq <= 1'b0;
			endcase
		end
		
		// Contagem com prescaler de 100 (5 kHz / 100 = 50 Hz -> 20 ms por tick)
		if (enable) begin
			if (prescaler >= 10'd99) begin
				prescaler <= 10'd0;
				if(counter >= limit) begin
					counter <= 32'd0;
					irq <= 1'b1;     // Dispara pedido de preempcao (Round-Robin)
				end else begin
					counter <= counter + 1'b1;
				end
			end else begin
				prescaler <= prescaler + 10'd1;
			end
		end else begin
			// Quando pausado, zera contadores para o proximo processo receber quantum cheio
			counter <= 32'd0;
			prescaler <= 10'd0;
		end
	end
end

always @(*) begin
	case (cpu_addr)
		10'd1004: cpu_rdata = limit;
		10'd1005: cpu_rdata = {31'd0, enable};
		10'd1006: cpu_rdata = {31'd0, irq};
		default: cpu_rdata = 32'd0;
	endcase
end

endmodule
