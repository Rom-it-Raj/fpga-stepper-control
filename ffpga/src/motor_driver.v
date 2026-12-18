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
    output o_motor_clk
);

    localparam m_seq = 4'b1100;
    reg               m_finished = 0;
    reg signed [15:0] m_step = 0;
    reg               O_CLK = 0;
    reg               O_DAT = 0;

    assign o_motor_data = O_DAT;
    assign o_motor_clk  = O_CLK;
    assign o_finished   = m_finished;
    assign o_m_step     = m_step;

    wire i_slow_clock;

    slow_clock slck (
        i_enabled,
        i_clock,
        i_speed,
        i_slow_clock
    );

    always @(posedge i_clock) begin
        if (reset) begin
            m_step <= 0;
            m_finished <= 0;
        end else begin
            if (i_enabled & i_slow_clock & (~m_finished)) begin
                case (i_dir)
                    1'b0: begin  // reverse ----  left shift
                        m_step <= m_step - 1;
                        O_DAT  <= m_seq[m_step[1:0]];
                    end
                    1'b1: begin  // forward ----- right shift
                        m_step <= m_step + 1;
                        O_DAT  <= m_seq[m_step[1:0]];
                    end
                endcase
                if (i_indMode) begin
                    if (m_step == 16'h8001 | m_step == 16'h7ffe) begin
                        m_finished <= 1;
                    end else begin
                        m_finished <= 0;
                    end
                end else begin
                    if (m_step == io_track) begin
                        m_finished <= 1;
                    end else begin
                        m_finished <= 0;
                    end
                end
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
                    O_CLK <= 0;
                end
            end
            delay_stage2: current_delay_stage <= delay_stage3;
            delay_stage3: current_delay_stage <= delay_stage4;
            delay_stage4: begin
                current_delay_stage <= delay_stage1;
                O_CLK <= 1;
            end
        endcase
    end
endmodule
