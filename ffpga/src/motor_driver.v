// Custom Module

module motor_driver (
    input reset,
    input i_clock,
    input i_enabled,
    input i_dir,
    input i_indMode,
    input [5:0] i_speed,
    input [15:0] io_track,
    output o_finished,
    output [15:0] o_m_step,
    output o_motor_data,
    output reg o_motor_clk = 0
);

    reg [3:0] m_seq = 4'b1100;
    reg control = 1;
    reg signed [15:0] m_step = 0;
    assign o_m_step = m_step;

    reg  FINISHED = 0;

    wire i_slow_clock;

    slow_clock slck (
        i_clock,
        i_speed,
        i_slow_clock
    );

    always @(posedge i_clock) begin
        if (reset) begin
            control  <= 0;
            m_step   <= 0;
            FINISHED <= 0;
        end else begin
            if (i_enabled) begin
                if (i_slow_clock) begin
                    case (i_dir)
                        1'b0: begin  // reverse ----  left shift
                            m_seq  <= {m_seq[2:0], m_seq[3]};
                            m_step <= m_step - 1;
                        end
                        1'b1: begin  // forward ----- right shift
                            m_seq  <= {m_seq[0], m_seq[3:1]};
                            m_step <= m_step + 1;
                        end
                    endcase
                    if (i_indMode) begin
                        if (m_step == 16'h8000 | m_step == 16'h7fff) begin
                            control  <= 0;
                            FINISHED <= 1;
                        end else begin
                            control <= 1;
                        end
                    end else begin
                        if (m_step == io_track) begin
                            control  <= 0;
                            FINISHED <= 1;
                        end else begin
                            control <= 1;
                        end
                    end
                end
            end else begin
                control <= 0;
            end
        end
    end


    localparam delay_stage1 = 2'd0;
    localparam delay_stage2 = 2'd1;
    localparam delay_stage3 = 2'd2;
    localparam delay_stage4 = 2'd3;
    reg [1:0] current_delay_stage = delay_stage1;
    always @(posedge i_clock) begin
        case (current_delay_stage)
            delay_stage1: begin
                if (i_slow_clock) begin
                    current_delay_stage <= delay_stage2;
                    o_motor_clk <= 0;
                end
            end
            delay_stage2: current_delay_stage <= delay_stage3;
            delay_stage3: current_delay_stage <= delay_stage4;
            delay_stage4: begin
                current_delay_stage <= delay_stage1;
                o_motor_clk <= 1;
            end
        endcase
    end
    assign o_finished   = FINISHED;
    assign o_motor_data = control ? m_seq[3] : 0;
endmodule
