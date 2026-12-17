`timescale 1ns / 1ps
(* top *)
module main (
    (* iopad_external_pin, clkbuf_inhibit *) input      clock,
    (* iopad_external_pin *)                 input      rx,
    (* iopad_external_pin *)                 input      reset,
    (* iopad_external_pin *)                 output     led,
    (* iopad_external_pin *)                 output     led_en,
    (* iopad_external_pin *)                 output     tx,
    (* iopad_external_pin *)                 output     clock_en,
    (* iopad_external_pin *)                 output     tx_en,
    (* iopad_external_pin *)                 output     DATA1,     // GPIO 0
    (* iopad_external_pin *)                 output     CLKA,      // GPIO 1
    (* iopad_external_pin *)                 output     CLKB,      // GPIO 2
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
    assign led_en   = 1'b1;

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
	
	assign led = state == EXEC ? 1: 0;
	
    	// state loop changer

    // state change logic


    // MEMORY is of 16 bits signed, normal integer
    // cause UART can only give or take 8 bits. so 4 bits for state 4 bits for address in MEMORY, and next 2 bytes are the actual DATA
    //
    // for now the MEMORY is like this
    // 0 :  4 bits for mode ; rest 12 bits for clock divider in for the step speed
    // 1 :  16 bits for stepper 1 target position
    // 2 :  16 bits for stepper 2 target position
    // !! \o/bcause i dont want to increase the main state size, WRITE will wipe the data, no extras : )
    //
    // had to remove the tracking memory . now you can only read from it, and only reset can wipe it : (


    reg signed [15:0] mem0 = 0, mem1 = 0, mem2 = 0;
    reg [2:0] read_state = 0, write_state = 0;
    reg [3:0] temp_address = 0;

    wire i_indMode = mem0[15], dir_A = mem0[14], dir_B = mem0[13];

    wire [5:0] speed_A = mem0[11:6], speed_B = mem0[5:0];

    wire [15:0] curr_step_A, curr_step_B;

    reg enabled_A, enabled_B, m_A_reset, m_B_reset;
    wire A_finished, B_finished;

    motor_driver m_A (
        m_A_reset,
        clock,
        enabled_A,
        dir_A,
        i_indMode,
        speed_A,
        mem1,
        A_finished,
        curr_step_A,
        DATA1,
        CLKA
    );
    motor_driver m_B (
        m_B_reset,
        clock,
        enabled_B,
        dir_B,
        i_indMode,
        speed_B,
        mem2,
        B_finished,
        curr_step_B,
        DATA2,
        CLKB
    );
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
            started_transaction <= 0;
        end else begin
            case (state)
                IDLE: begin
                    enabled_A <= 0;
                    enabled_B <= 0;
                    m_A_reset <= 0;
                    m_B_reset <= 0;
                    CLKA_EN   <= 0;
                    CLKB_EN   <= 0;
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
                                    4'd3: TX_DATA <= curr_step_A[15:8];
                                    4'd4: TX_DATA <= curr_step_B[15:8];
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
                                    4'd3: begin
                                        TX_DATA   <= curr_step_A[7:0];
                                        m_A_reset <= 1;
                                    end
                                    4'd4: begin
                                        TX_DATA   <= curr_step_B[7:0];
                                        m_B_reset <= 1;
                                    end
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
                    if (o_rx_done) begin
                        case (o_rx_data)
                            8'hAA: state <= IDLE;
                            default: begin
                                state <= EXEC;
                            end
                        endcase
                    end else begin
                        enabled_A <= 1;
                        enabled_B <= 1;
                        m_A_reset <= 0;
                        m_B_reset <= 0;
                        if ( A_finished | B_finished) begin
                            state <= IDLE;
                        end else state <= EXEC;
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end



endmodule
