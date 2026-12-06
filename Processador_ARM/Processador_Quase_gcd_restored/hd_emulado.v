module hd_emulado (clk, addr, data, we, q);

input wire clk;
input wire [11:0] addr;
input wire [31:0] data;
input wire we;
output reg [31:0] q;

reg [31:0] storage [0:4095];

initial begin
	$readmemh("hd_conteudo.hex", storage);
end

always @(posedge clk) begin
	if (we) begin
		storage[addr] <= data;
	end
	q <= storage[addr];
end

endmodule
