`timescale 1ns / 1ps
(* top *)
module main (
    (* iopad_external_pin, clkbuf_inhibit *) input      clock,
    (* iopad_external_pin *)                 input      rx,
    (* iopad_external_pin *)                 input      reset,
    (* iopad_external_pin *)                 output     tx,
    (* iopad_external_pin *)                 output     clock_en,
    (* iopad_external_pin *)                 output     tx_en,
    (* iopad_external_pin *)                 output     DATA1,     // GPIO 0
    (* iopad_external_pin *)                 output reg CLKA,      // GPIO 1
    (* iopad_external_pin *)                 output reg CLKB,      // GPIO 2
    (* iopad_external_pin *)                 output     DATA2,     // GPIO 7
    (* iopad_external_pin *)                 output     DATA1_EN,
    (* iopad_external_pin *)                 output     DATA2_EN,
    (* iopad_external_pin *)                 output reg CLKA_EN,
    (* iopad_external_pin *)                 output reg CLKB_EN
);
    assign clock_en = 1'b1;
    assign DATA1_EN = 1'b1;
    assign DATA2_EN = 1'b1;
    assign tx_en    = 1'b1;

    wire reset_n;
    not n1 (reset_n, reset);

    reg  [7:0] TX_DATA = 0;
    wire [7:0] o_rx_data;
    reg        i_tx_start = 0;
    wire o_tx_done, o_rx_done, o_error;

    uart_transceiver transceiver (
        clock,
        reset_n,
        TX_DATA,
        i_tx_start,
        tx,
        o_tx_done,
        rx,
        o_rx_data,
        o_rx_done,
        o_error
    );

    localparam IDLE = 2'b00;
    localparam READ = 2'b01;
    localparam WRTE = 2'b10;
    localparam EXEC = 2'b11;

    localparam b_first = 3'd0;
    localparam b_second = 3'd1;

    localparam step_sequence = 4'b1100;

    reg [1:0] state = IDLE;

    // state loop changer

    // state change logic


    // MEMORY is of 16 bits signed, normal integer
    // cause UART can only give or take 8 bits. so 4 bits for state 4 bits for address in MEMORY, and next 2 bytes are the actual DATA
    //
    // for now the MEMORY is like this
    // 0 :  4 bits for mode ; rest 12 bits for clock divider in for the step speed
    // 1 :  16 bits for current position of the stepper 1
    // 2 :  16 bits for current position of the stepper 2
    // 3 :  16 bits for stepper 1 target position
    // 4 :  16 bits for stepper 2 target position
    // !! \o/bcause i dont want to increase the main state size, WRITE will wipe the data, no extras : )


    reg signed [15:0] mem0 = 0, mem1 = 0, mem2 = 0, mem3 = 0, mem4 = 0;
    reg [2:0] read_state = 0, write_state = 0;
    reg [3:0] temp_address = 0;



    wire [13:0] speed_A, speed_B;

    assign speed_A = {mem0[11:6], 8'b0};
    assign speed_B = {mem0[5:0], 8'b0};

    wire indefinite_mode = mem0[15];

    wire dir_A = mem0[14];
    wire dir_B = mem0[13];

    reg [3:0] seq_M_A = step_sequence, seq_M_B = step_sequence;

    wire A_can_move = |mem0[11:6];
    wire B_can_move = |mem0[5:0];

    assign DATA1 = A_can_move ? seq_M_A[3] : 0;
    assign DATA2 = B_can_move ? seq_M_B[3] : 0;

    reg [13:0] counter_A = 0, counter_B = 0;
    reg ripple_A = 0, ripple_B = 0;

    // motor data sequence writer



    reg started_transaction = 0;

    always @(posedge clock) begin
        if (reset) begin
            state        <= IDLE;
            read_state   <= 3'd0;
            write_state  <= 3'd0;
            temp_address <= 4'd0;
            CLKA_EN      <= 0;
            CLKB_EN      <= 0;
        end else begin
            case (state)
                IDLE: begin
                    ripple_A <= 0;
                    ripple_B <= 0;
                    CLKA_EN <= 0;
                    CLKB_EN <= 0;
                    if (o_rx_done) begin
                        temp_address <= o_rx_data[3:0];
                        case (o_rx_data[7:4])
                            4'hA: begin
                                read_state <= b_first;
                                state      <= READ;
                            end
                            4'h5: begin
                                write_state <= b_first;
                                state       <= WRTE;
                            end
                            4'hC: begin
                                CLKA_EN <= 1;
                                CLKB_EN <= 1;
                                state   <= EXEC;
                            end
                            default: state <= IDLE;
                        endcase
                    end

                end
                READ: begin
                    i_tx_start <= 0;
                    case (read_state)
                        b_first: begin
                            if (!started_transaction) begin
                                started_transaction <= 1;
                                i_tx_start          <= 1;
                                case (temp_address)
                                    4'd0: TX_DATA <= mem0[15:8];
                                    4'd1: TX_DATA <= mem1[15:8];
                                    4'd2: TX_DATA <= mem2[15:8];
                                    4'd3: TX_DATA <= mem3[15:8];
                                    4'd4: TX_DATA <= mem4[15:8];
                                endcase
                            end else begin
                                if (o_tx_done) begin
                                    started_transaction <= 0;
                                    read_state <= b_second;
                                end
                            end
                        end
                        b_second: begin
                            if (!started_transaction) begin
                                started_transaction <= 1;
                                i_tx_start <= 1;
                                case (temp_address)
                                    4'd0: TX_DATA <= mem0[7:0];
                                    4'd1: TX_DATA <= mem1[7:0];
                                    4'd2: TX_DATA <= mem2[7:0];
                                    4'd3: TX_DATA <= mem3[7:0];
                                    4'd4: TX_DATA <= mem4[7:0];
                                endcase
                            end else begin
                                if (o_tx_done) begin
                                    started_transaction <= 0;
                                    read_state          <= b_first;
                                    state               <= IDLE;
                                end
                            end
                        end
                        default: begin
                            state      <= IDLE;
                            read_state <= b_first;
                        end
                    endcase
                end
                WRTE: begin
                    case (write_state)
                        b_first: begin
                            if (o_rx_done) begin
                                case (temp_address)
                                    4'd0: mem0[15:8] <= o_rx_data;
                                    4'd1: mem1[15:8] <= o_rx_data;
                                    4'd2: mem2[15:8] <= o_rx_data;
                                    4'd3: mem3[15:8] <= o_rx_data;
                                    4'd4: mem4[15:8] <= o_rx_data;
                                endcase
                                write_state <= b_second;
                            end
                        end
                        b_second: begin
                            if (o_rx_done) begin
                                case (temp_address)
                                    4'd0: mem0[7:0] <= o_rx_data;
                                    4'd1: mem1[7:0] <= o_rx_data;
                                    4'd2: mem2[7:0] <= o_rx_data;
                                    4'd3: mem3[7:0] <= o_rx_data;
                                    4'd4: mem4[7:0] <= o_rx_data;
                                endcase
                                write_state <= b_first;
                                state       <= IDLE;
                            end
                        end
                        default: begin
                            state       <= IDLE;
                            write_state <= b_first;
                        end
                    endcase
                end
                EXEC: begin
                    if (A_can_move) begin
                        if (counter_A == speed_A) begin
                            counter_A <= 0;
                            ripple_A  <= 1;
                        end else begin
                            ripple_A  <= 0;
                            counter_A <= counter_A + 1;
                        end
                    end
                    if (B_can_move) begin
                        if (counter_B == speed_B) begin
                            counter_B <= 0;
                            ripple_B  <= 1;
                        end else begin
                            ripple_B  <= 0;
                            counter_B <= counter_B + 1;
                        end
                    end
                    if (ripple_A) begin
                        case (dir_A)
                            1'b0: begin  // reverse : left
                                seq_M_A <= {seq_M_A[2:0], seq_M_A[3]};
                                mem1 <= mem1 + 1;
                            end
                            1'b1: begin  // forward : right
                                mem1 <= mem1 - 1;
                                seq_M_A <= {seq_M_A[0], seq_M_A[3:1]};
                            end
                        endcase
                    end
                    if (ripple_B) begin
                        case (dir_B)
                            1'b0: begin  // reverse : left
                                mem2 <= mem2 + 1;
                                seq_M_B <= {seq_M_B[2:0], seq_M_B[3]};
                            end
                            1'b1: begin  // forward : right
                                mem2 <= mem2 - 1;
                                seq_M_B <= {seq_M_B[0], seq_M_B[3:1]};
                            end
                        endcase
                    end
                    if (o_rx_done) begin
                        case (o_rx_data)
                            8'hAA: state <= IDLE;
                            default: begin
                                state <= EXEC;
                            end
                        endcase
                    end
                    if (indefinite_mode) begin
                        if (mem1 == 16'h8000 | mem1 == 16'h7fff | mem2 == 16'h8000 | mem2 == 16'h7fff) begin
                            state <= IDLE;
                        end
                    end else begin
                        if (mem1 == mem3 | mem2 == mem4) begin
                            state <= IDLE;
                        end
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end


    //the actual motor driver sequence generator =======

    localparam delay1 = 2'b00;
    localparam delay2 = 2'b01;
    localparam delay3 = 2'b10;
    localparam delay4 = 2'b11;

    reg [1:0] delay_A_clk_pulse = delay4, delay_B_clk_pulse = delay4;

    always @(posedge clock) begin
        case (delay_A_clk_pulse)
            delay1: begin
                CLKA <= 0;
                if (ripple_A) delay_A_clk_pulse <= delay2;
            end
            delay2: delay_A_clk_pulse <= delay3;
            delay3: delay_A_clk_pulse <= delay4;
            delay4: begin
                delay_A_clk_pulse <= delay1;
                CLKA <= 1;
            end
        endcase
        case (delay_B_clk_pulse)
            delay1: begin
                CLKB <= 0;
                if (ripple_B) begin
                    delay_B_clk_pulse <= delay2;
                end
            end
            delay2: delay_B_clk_pulse <= delay3;
            delay3: delay_B_clk_pulse <= delay4;
            delay4: begin
                delay_B_clk_pulse <= delay1;
                CLKB <= 1;
            end
        endcase
    end

endmodule
