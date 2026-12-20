// ====================================================================
// CONTROLADOR DO DISPLAY LCD 16x2 DA DE2-115 (opera em clk50M = 50 MHz)
//   Linha 1: "P:XX CMD:XX WAIT" (ou "RUN ") -> PID (MMIO 1007) e CMD (MMIO 1012)
//   Linha 2: "Prog Count: XXXX"             -> PC atual na RAM de instrucoes (0..4095)
// ====================================================================
module lcd_controller (
    input  wire        clk50M,           // Clock nativo de 50 MHz da placa DE2-115
    input  wire        reset,
    input  wire [11:0] pc_instrucao,     // PC atual de 12 bits (0 a 4095 na RAM de instrucoes)
    input  wire [3:0]  pid_processo,     // PID atual gravado pelo SO via MMIO 1007 (0 a 10)
    input  wire [3:0]  cmd_shell,        // Comando atual do Shell via MMIO 1012 (0 a 6)
    input  wire        esperando_btn,    // 1 = CPU aguardando botao (exibe WAIT), 0 = RUN
    input  wire [3:0]  prox_proc1,
    input  wire [3:0]  prox_proc2,
    input  wire [3:0]  prox_proc3,

    // Interface fisica com o modulo LCD 16x2 da DE2-115
    output wire [7:0]  lcd_data,
    output wire        lcd_rs,
    output wire        lcd_rw,
    output wire        lcd_en,
    output wire        lcd_on,
    output wire        lcd_blon
);

    assign lcd_on   = 1'b1;              // Mantem LCD ligado
    assign lcd_blon = 1'b1;              // Mantem backlight ligado
    assign lcd_rw   = 1'b0;              // Modo apenas escrita

    // Divisor de 50 MHz -> pulso a cada 2 ms (500 Hz), garantindo margem para 0x01 (>1,52 ms)
    reg [19:0] clk_div;
    reg        lcd_tick;

    always @(posedge clk50M or posedge reset) begin
        if (reset) begin
            clk_div  <= 20'd0;
            lcd_tick <= 1'b0;
        end else if (clk_div >= 20'd100_000) begin
            clk_div  <= 20'd0;
            lcd_tick <= 1'b1;
        end else begin
            clk_div  <= clk_div + 1'b1;
            lcd_tick <= 1'b0;
        end
    end

    // Converte digito decimal (0..9) para codigo ASCII ('0'..'9')
    function [7:0] to_ascii;
        input [3:0] digit;
        begin
            to_ascii = 8'h30 + {4'd0, digit};
        end
    endfunction

    // Decomposicao decimal dos 4 digitos do PC (0..4095)
    wire [3:0] pc_m = (pc_instrucao / 12'd1000) % 12'd10;
    wire [3:0] pc_c = (pc_instrucao / 12'd100)  % 12'd10;
    wire [3:0] pc_d = (pc_instrucao / 12'd10)   % 12'd10;
    wire [3:0] pc_u =  pc_instrucao % 12'd10;

    // Buffer da Linha 1: "P:XX CMD:XX WAIT" ou "P:XX CMD:XX RUN "
    wire [7:0] linha1 [0:15];
    assign linha1[0]  = "P";
    assign linha1[1]  = ":";
    assign linha1[2]  = to_ascii((pid_processo / 4'd10) % 4'd10);
    assign linha1[3]  = to_ascii(pid_processo % 4'd10);
    assign linha1[4]  = " ";
    assign linha1[5]  = "C";
    assign linha1[6]  = "M";
    assign linha1[7]  = "D";
    assign linha1[8]  = ":";
    assign linha1[9]  = to_ascii((cmd_shell / 4'd10) % 4'd10);
    assign linha1[10] = to_ascii(cmd_shell % 4'd10);
    assign linha1[11] = " ";
    assign linha1[12] = esperando_btn ? "W" : "R";
    assign linha1[13] = esperando_btn ? "A" : "U";
    assign linha1[14] = esperando_btn ? "I" : "N";
    assign linha1[15] = esperando_btn ? "T" : " ";

    // Buffer da Linha 2: "Prog Count: XXXX"
    wire [7:0] linha2 [0:15];
    assign linha2[0]  = "P";
    assign linha2[1]  = "r";
    assign linha2[2]  = "o";
    assign linha2[3]  = "g";
    assign linha2[4]  = " ";
    assign linha2[5]  = "C";
    assign linha2[6]  = "o";
    assign linha2[7]  = "u";
    assign linha2[8]  = "n";
    assign linha2[9]  = "t";
    assign linha2[10] = ":";
    assign linha2[11] = " ";
    assign linha2[12] = to_ascii(pc_m);
    assign linha2[13] = to_ascii(pc_c);
    assign linha2[14] = to_ascii(pc_d);
    assign linha2[15] = to_ascii(pc_u);

    // Sequenciador de comandos e caracteres:
    //   0..7   : espera inicial ~16 ms apos reset
    //   8..12  : inicializacao HD44780 (0x38, 0x38, 0x0C, 0x01, 0x06)
    //   13..29 : comando 0x80 + 16 caracteres da Linha 1
    //   30..46 : comando 0xC0 + 16 caracteres da Linha 2 (depois volta para 13)
    reg [5:0] step;
    reg [1:0] phase;         // 0=Setup (EN=0), 1=Pulso (EN=1), 2=Hold (EN=0)
    reg [7:0] out_data;
    reg       out_rs;
    reg       out_en;

    assign lcd_data = out_data;
    assign lcd_rs   = out_rs;
    assign lcd_en   = out_en;

    wire [5:0] off1 = step - 6'd14;
    wire [5:0] off2 = step - 6'd31;

    reg       cur_rs;
    reg [7:0] cur_data;

    always @(*) begin
        cur_rs   = 1'b0;
        cur_data = 8'h38;
        if (step == 6'd8 || step == 6'd9) begin
            cur_rs   = 1'b0;
            cur_data = 8'h38; // 8 bits, 2 linhas, matriz 5x8
        end else if (step == 6'd10) begin
            cur_rs   = 1'b0;
            cur_data = 8'h0C; // Display ligado, cursor desligado
        end else if (step == 6'd11) begin
            cur_rs   = 1'b0;
            cur_data = 8'h01; // Limpa tela
        end else if (step == 6'd12) begin
            cur_rs   = 1'b0;
            cur_data = 8'h06; // Incremento automatico do cursor
        end else if (step == 6'd13) begin
            cur_rs   = 1'b0;
            cur_data = 8'h80; // Posiciona cursor no inicio da Linha 1
        end else if (step >= 6'd14 && step <= 6'd29) begin
            cur_rs   = 1'b1;
            cur_data = linha1[off1[3:0]];
        end else if (step == 6'd30) begin
            cur_rs   = 1'b0;
            cur_data = 8'hC0; // Posiciona cursor no inicio da Linha 2
        end else if (step >= 6'd31 && step <= 6'd46) begin
            cur_rs   = 1'b1;
            cur_data = linha2[off2[3:0]];
        end
    end

    always @(posedge clk50M or posedge reset) begin
        if (reset) begin
            step     <= 6'd0;
            phase    <= 2'd0;
            out_data <= 8'h00;
            out_rs   <= 1'b0;
            out_en   <= 1'b0;
        end else if (lcd_tick) begin
            if (step < 6'd8) begin
                // Aguarda ~16 ms para estabilizacao do LCD
                out_en <= 1'b0;
                step   <= step + 6'd1;
            end else begin
                case (phase)
                    2'd0: begin
                        // Fase 0 (Setup): posiciona RS e DATA com EN=0
                        out_en   <= 1'b0;
                        out_rs   <= cur_rs;
                        out_data <= cur_data;
                        phase    <= 2'd1;
                    end
                    2'd1: begin
                        // Fase 1 (Pulse): sobe EN=1 mantendo RS e DATA estaveis
                        out_en <= 1'b1;
                        phase  <= 2'd2;
                    end
                    2'd2: begin
                        // Fase 2 (Hold): desce EN=0 (LCD captura o byte) mantendo RS e DATA estaveis
                        out_en <= 1'b0;
                        phase  <= 2'd0;
                        if (step == 6'd46)
                            step <= 6'd13; // Re-escreve continuamente Linha 1 e Linha 2
                        else
                            step <= step + 6'd1;
                    end
                    default: begin
                        out_en <= 1'b0;
                        phase  <= 2'd0;
                    end
                endcase
            end
        end
    end

endmodule