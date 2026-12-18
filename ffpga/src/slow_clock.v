// Custom Module

module slow_clock (
    input i_enabled,
    input i_clock,
    input [5:0] i_speed,
    output o_clockA
);

    reg sop = 0;
    reg [21:0] counter = 0;
    always @(posedge i_clock) begin
        if (i_enabled) begin
            if (i_speed == 6'b0) begin
                sop <= 0;
                counter <= 0;
            end else begin
                if (counter >= {i_speed, 16'b0}) begin
                    sop <= 1;
                    counter <= 0;
                end else begin
                    sop <= 0;
                    counter <= counter + 1;
                end
            end
        end else begin
            counter <= 0;
            sop <= 0;
        end
    end
    assign o_clockA = sop;
endmodule
