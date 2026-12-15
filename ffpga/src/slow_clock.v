// Custom Module

module slow_clock (
    input  i_clock,
    output o_clockA
);

    reg sop = 0;
    reg [8:0] counter = 0;
    always @(posedge i_clock) begin
        if (counter == 9'd499) begin
            sop <= ~sop;
            counter <= 0;
        end else begin
            counter <= counter + 1;
        end
    end
    assign o_clockA = sop;
endmodule
