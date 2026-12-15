// ---------------------------------------------------------------------------
// Testbench for `main` (UART command/read/write/exec test)
// Console logging only ($monitor and $display; VCD dumping removed)
// ---------------------------------------------------------------------------

`timescale 1ns / 1ps

module main_tb;
    parameter DATA_FRAME = 8;
    parameter STOP_BIT = 0;
    parameter LSB = 1'b1;

    localparam CLK_PERIOD = 20_000;  // 50 MHz = 20,000 ps (20 ns)
    localparam BIT_PERIOD = 8_680_555;

    localparam [63:0] TIMEOUT_6S_PS = 64'd6_000_000_000_000;

    reg  r_clock;
    reg  r_rx;
    reg  r_reset;

    wire w_tx;
    wire w_clock_en;
    wire w_tx_en;
    wire w_DATA1;
    wire w_CLKA, w_CLKB;
    wire w_DATA2;
    wire w_DATA1_EN;
    wire w_DATA2_EN;
    wire w_CLKA_EN, w_CLKB_EN;

    reg [DATA_FRAME-1:0] r_captured_byte;

    main dut (
        .clock   (r_clock),
        .rx      (r_rx),
        .reset   (r_reset),
        .tx      (w_tx),
        .clock_en(w_clock_en),
        .tx_en   (w_tx_en),
        .DATA1   (w_DATA1),
        .CLKA    (w_CLKA),
        .CLKB    (w_CLKB),
        .DATA2   (w_DATA2),
        .DATA1_EN(w_DATA1_EN),
        .DATA2_EN(w_DATA2_EN),
        .CLKA_EN (w_CLKA_EN),
        .CLKB_EN (w_CLKB_EN)
    );

    always #(CLK_PERIOD / 2) r_clock = ~r_clock;

    initial begin
        #TIMEOUT_6S_PS;
        $display("[%0t] TIMEOUT: Simulation reached 6 seconds without completing.", $time);
        $finish;
    end

    task UART_SEND_BYTE;
        input [DATA_FRAME-1:0] i_data;
        integer i;
        begin
            r_rx <= 1'b0;
            #(BIT_PERIOD);
            for (i = 0; i < DATA_FRAME; i = i + 1) begin
                if (LSB) begin
                    r_rx <= i_data[i];
                end else begin
                    r_rx <= i_data[DATA_FRAME-1-i];
                end
                #(BIT_PERIOD);
            end
            r_rx <= 1'b1;  // Stop bit
            if (STOP_BIT == 0) begin
                #(BIT_PERIOD);
            end else if (STOP_BIT == 1) begin
                #(BIT_PERIOD * 1.5);
            end else begin
                #(BIT_PERIOD * 2);
            end
        end
    endtask

    task UART_READ_BYTE;
        output [DATA_FRAME-1:0] o_data;
        integer i;
        reg [DATA_FRAME-1:0] temp_byte;
        begin
            temp_byte = 8'h00;
            @(negedge w_tx);  // Wait for start bit falling edge
            #(BIT_PERIOD / 2);  // Center of start bit
            #(BIT_PERIOD);  // Center of bit 0
            for (i = 0; i < DATA_FRAME; i = i + 1) begin
                if (LSB) begin
                    temp_byte[i] = w_tx;
                end else begin
                    temp_byte[DATA_FRAME-1-i] = w_tx;
                end
                #(BIT_PERIOD);
            end
            o_data = temp_byte;
        end
    endtask

    task DUMP_CONFIG_MEMORY;
        begin
            $display("=== CONFIG_MEMORY ===");
            #5;
            $display("CONFIG memory %0d : %0h", 0, dut.mem0);
            #2;
            $display("CONFIG memory %0d : %0h", 1, dut.mem1);
            #2;
            $display("CONFIG memory %0d : %0h", 2, dut.mem2);
            #2;
            $display("CONFIG memory %0d : %0h", 3, dut.mem3);
            #2;
            $display("CONFIG memory %0d : %0h", 4, dut.mem4);
            #2;
            $display("============CONFIG memory END==========");
            #2;
        end
    endtask

    initial begin
        $monitor(
            "[%0t] rst=%b state=%0d rx=%b tx=%b | A_en=%b B_en=%b D1=%b D2=%b CLKA=%b CLKB=%b | mem0=%h mem1=%h mem2=%h",
            $time, r_reset, dut.state, r_rx, w_tx, w_CLKA_EN, w_CLKB_EN, w_DATA1, w_DATA2, w_CLKA,
            w_CLKB, dut.mem0, dut.mem1, dut.mem2);

        $display("[%0t] Testbench started", $time);

        r_clock         = 1'b0;
        r_rx            = 1'b1;
        r_reset         = 1'b1;
        r_captured_byte = 8'h00;

        #(CLK_PERIOD * 5);
        @(posedge r_clock) r_reset <= 1'b0;
        #(CLK_PERIOD * 5);

        // 1. Write 16'hFFFF to config address 0 (WRTE = 4'h5, addr = 4'h0)
        UART_SEND_BYTE({4'h5, 4'h0});
        UART_SEND_BYTE(8'hFF);
        UART_SEND_BYTE(8'hFF);
        $display("[%0t] Wrote 0xFFFF to mem0", $time);
        DUMP_CONFIG_MEMORY;

        // 2. Enter EXEC (4'hC0)
        UART_SEND_BYTE(8'hC0);
        $display("[%0t] Entered EXEC", $time);

        // 3. Wait for a bit while EXEC runs
        #(BIT_PERIOD * 20);
        $display("[%0t] Waited in EXEC", $time);
        DUMP_CONFIG_MEMORY;

        // 4. Exit EXEC (8'hAA) so UART commands return to IDLE
        UART_SEND_BYTE(8'hAA);
        #(CLK_PERIOD * 10);

        // 5. Read back mem0 (READ = 4'hA, addr = 4'h0)
        UART_SEND_BYTE({4'hA, 4'h0});
        UART_READ_BYTE(r_captured_byte);
        $display("[%0t] Read Byte 0 (MSB): 0x%02h", $time, r_captured_byte);
        UART_READ_BYTE(r_captured_byte);
        $display("[%0t] Read Byte 1 (LSB): 0x%02h", $time, r_captured_byte);

        #10;
        $display("[%0t] Test sequence finished", $time);
        $finish;
    end

endmodule
