// ---------------------------------------------------------------------------
// Testbench for `main` (UART command/read/write wrapper)
// Console logging only ($monitor and $display; VCD dumping removed)
// ---------------------------------------------------------------------------

`timescale 1ps/1ps

module main_tb;
// Parameters (match uart_transceiver defaults)
  parameter DATA_FRAME = 8;
  parameter STOP_BIT   = 0;
  parameter LSB        = 1'b1;

localparam CLK_PERIOD = 20_000;        // 50 MHz = 20,000 ps (20 ns)
  localparam BIT_PERIOD = 8_680_555;

  // 6 seconds expressed in 1ps time units (6 * 10^12 ps)
  localparam [63:0] TIMEOUT_6S_PS = 64'd6_000_000_000_000;

// Testbench signals connected to `main`
  reg  r_clock;
  reg  r_rx;
  reg  r_reset;

  wire w_tx;
  wire w_clock_en;
  wire w_tx_en;
  wire w_DATA1;
  wire w_CLK;
  wire w_DATA2;
  wire w_DATA1_EN;
  wire w_DATA2_EN;
  wire w_CLK_EN;

  reg [DATA_FRAME-1:0] r_captured_byte;

// Instantiate DUT (`main`)
  main dut (
    .clock     (r_clock    ),
    .rx        (r_rx       ),
    .reset     (r_reset    ),
    .tx        (w_tx       ),
    .clock_en  (w_clock_en ),
    .tx_en     (w_tx_en    ),
    .DATA1     (w_DATA1    ),
    .CLK       (w_CLK      ),
    .DATA2     (w_DATA2    ),
    .DATA1_EN  (w_DATA1_EN ),
    .DATA2_EN  (w_DATA2_EN ),
    .CLK_EN    (w_CLK_EN   )
  );

// Clock generation
  always #(CLK_PERIOD / 2) r_clock = ~r_clock;

// 6-second watchdog timeout so simulation never hangs indefinitely
  initial begin
    #TIMEOUT_6S_PS;
    $display("[%0t] TIMEOUT: Simulation reached 6 seconds without completing.", $time);
    $finish;
  end

// Continuous signal monitor (prints whenever any monitored signal changes)
  //initial begin
  //  $monitor("[%0t] rst=%b rx=%b tx=%b state=%0d wr_cnt=%0d rd_cnt=%0d rx_done=%b rx_data=0x%02h temp_hold=%0d temp_hold2=%0d tx_start=%b tx_done=%b",
  //           $time, r_reset, r_rx, w_tx,
  //           dut.state, dut.WRITE_COUNTER, dut.READ_COUNTER,
  //           dut.o_rx_done, dut.o_rx_data, dut.temp_hold, dut.temp_hold2,
  //           dut.i_tx_start, dut.o_tx_done);
  //end
always @(*) begin
  $display("RX BYTE DONE: 0x%02h (state=%0d wr_cnt=%0d rd_cnt=%0d wd=%0b rd = %0b)",
           dut.o_rx_data, dut.state, dut.WRITE_COUNTER, dut.READ_COUNTER, dut.WRITE5_DONE, dut.READ5_DONE);
end
// Task to send 1 serial byte into `main.rx`
  task UART_SEND_BYTE;
    input [DATA_FRAME-1:0] i_data;
    integer i;
    begin
      r_rx <= 1'b0; // Start bit
      #(BIT_PERIOD);
      for (i = 0; i < DATA_FRAME; i = i + 1) begin
        if (LSB) begin
          r_rx <= i_data[i];
        end else begin
          r_rx <= i_data[DATA_FRAME - 1 - i];
        end
        #(BIT_PERIOD);
      end
      r_rx <= 1'b1; // Stop bit
      if (STOP_BIT == 0) begin
        #(BIT_PERIOD);
      end else if (STOP_BIT == 1) begin
        #(BIT_PERIOD * 1.5);
      end else begin
        #(BIT_PERIOD * 2);
      end
    end
  endtask

// Helper task to sample 1 serial byte coming out of `main.tx`
  task UART_READ_BYTE;
    output [DATA_FRAME-1:0] o_data;
    integer i;
    reg [DATA_FRAME-1:0] temp_byte;
    begin
      temp_byte = 8'h00;
      @(negedge w_tx);              // Wait for start bit falling edge
      #(BIT_PERIOD / 2);            // Center of start bit
      #(BIT_PERIOD);                // Center of bit 0
      for (i = 0; i < DATA_FRAME; i = i + 1) begin
        if (LSB) begin
          temp_byte[i] = w_tx;
        end else begin
          temp_byte[DATA_FRAME - 1 - i] = w_tx;
        end
        #(BIT_PERIOD);
      end
      o_data = temp_byte;
    end
  endtask

// Test sequence
  initial begin
    $display("[%0t] yo i am alive", $time);

    // Initialize inputs & assert reset
    r_clock         = 1'b0;
    r_rx            = 1'b1; // UART idle high
    r_reset         = 1'b1;
    r_captured_byte = 8'h00;

    #(CLK_PERIOD * 5);
    @(posedge r_clock) r_reset <= 1'b0;
    #(CLK_PERIOD * 5);
    $display("[%0t] Reset released", $time);


    UART_SEND_BYTE(8'h10); // UART TX -> DUT: Send WRTE command opcode (0x10)
    $display("Sent WRTE opcode (0x10)");
    #10;                   // Short inter-byte settle delay (10 ps)

    UART_SEND_BYTE(8'h00); // UART TX -> DUT: Send target memory address 0 (0x00)
    $display(" Sent ADDR (0x00)");
    #10;                   // Short inter-byte settle delay (10 ps)

    UART_SEND_BYTE(8'h12); // UART TX -> DUT: Send data byte 3 [bits 31:24] = 0x12
    $display(" Sent Byte 3 (0x12)" );
    #10;                   // Short inter-byte settle delay (10 ps)

    UART_SEND_BYTE(8'h34); // UART TX -> DUT: Send data byte 2 [bits 23:16] = 0x34
    $display("Sent Byte 2 (0x34)");
    #10;                   // Short inter-byte settle delay (10 ps)

    UART_SEND_BYTE(8'h56); // UART TX -> DUT: Send data byte 1 [bits 15:8]  = 0x56
    $display("Sent Byte 1 (0x56)");
    #10;                   // Short inter-byte settle delay (10 ps)

    UART_SEND_BYTE(8'h78); // UART TX -> DUT: Send data byte 0 [bits 7:0]   = 0x78
    $display(" Sent Byte 0 (0x78)");
    #10;                   // Gap between WRTE transaction and READ transaction

    // READ
    UART_SEND_BYTE(8'h01); // UART TX -> DUT: Send READ command opcode (0x01)
    $display("Sent READ opcode (0x01)");
    #10;                   // Short inter-byte settle delay (10 ps)

    UART_SEND_BYTE(8'h00); // UART TX -> DUT: Send target memory address 0 (0x00)
    $display("Sent READ ADDR (0x00)");
    #10;                   // Short delay before sampling DUT's serial TX response

    UART_READ_BYTE(r_captured_byte); // UART RX <- DUT: Receive byte 3 [bits 31:24]
    $display("Read Byte 3: 0x%02h", r_captured_byte);

    UART_READ_BYTE(r_captured_byte); // UART RX <- DUT: Receive byte 2 [bits 23:16]
    $display(" Read Byte 2: 0x%02h", r_captured_byte);

    UART_READ_BYTE(r_captured_byte); // UART RX <- DUT: Receive byte 1 [bits 15:8]
    $display("Read Byte 1: 0x%02h", r_captured_byte);

    UART_READ_BYTE(r_captured_byte); // UART RX <- DUT: Receive byte 0 [bits 7:0]
    $display("[%0t] Read Byte 0: 0x%02h", r_captured_byte);

    #10;
    $display("[%0t] Test sequence finished", $time);
    $finish;
  end

endmodule
