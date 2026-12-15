// ---------------------------------------------------------------------------
// © 2026 Renesas Electronics
//
// Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"),
// to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense,
// and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
// The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
// DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE
// OR OTHER DEALINGS IN THE SOFTWARE.
// ---------------------------------------------------------------------------
// Base Module Name: uart_transceiver
// Target Devices: SLG47910
// Tools version:
//   Software: ForgeFPGA Workshop v6.54
//   Hardware: FPGAPAK Development Board Rev.2.0
// Revision:
//   05.11.2021 r001 - New design
//   09.19.2022 r002 - Code style review
//   04.02.2024 r003 - Limits added in the parameters comments
//   11.06.2025 r004 - Modules redesign
//   05.14.2026 r005 - Improved design functionality
// ---------------------------------------------------------------------------
// Description :
// The UART module (Universal Asynchronous Receiver/Transmitter) provides asynchronous serial communication with a configurable baud rate.
// It consists of a transmitter and a receiver. The transmitter converts parallel data into a serial data stream by appending a START bit, an optional PARITY bit,and one or more STOP bits.
// The receiver performs the reverse operation by detecting the START bit, sampling incoming data at the configured baud rate, optionally checking the PARITY bit, and validating the STOP bit(s)
// _______      ____________________________________________________________
//        \____/_____X_____X_____X_____X_____X_____X_____X_____X_____X_____X
//       [START][LSB........... DATA FRAME ................MSB][PAR_B][STOP]
// ---------------------------------------------------------------------------

`timescale 1ns/1ps

module uart_transceiver #(
  parameter IN_CLK_HZ         = 50_000_000, // Input operating frequency in Hz (Type - Decimal, Default value = 50_000_000, Min value = 1_000_000, Max value = 60_000_000)
  parameter DATA_FRAME        = 8,          // Number of data bits per UART frame (Type - Decimal, Default value = 8, Min value = 5, Max value = 9)
  parameter BAUD_RATE         = 115_200,    // UART transmission baud rate (Type - Decimal, Default value = 115_200, Value = [4_800, 9_600, 19_200, 38_400, 57_600, 115_200])
  parameter OVERSAMPLING_MODE = 16,         // Oversampling factor used for bit timing and sampling accuracy (Type - Decimal, Default value = 16, Value = [8, 16])
  parameter PARITY_TYPE       = 0,          // Parity configuration for error detection: 0 - PARITY_NONE, 1 - PARITY_EVEN and 2 - PARITY_ODD (Type - Decimal, Default value = 0, Value = [0, 1, 2])
  parameter STOP_BIT          = 0,          // Stop bit length configuration: 0 - 1 bit, 1 - 1.5 bit and 2 - 2 bit (Type - Decimal, Default value = 0, Value = [0, 1, 2])
  parameter LSB               = 1'b1        // Determines the transfer format of output data. When one, data starts from LSB, otherwise data starts from MSB (Type - Boolean, Default value = 1'b1, Min value = 1'b0, Max value = 1'b1)
) (
// common port
  input                       i_clk,      // System clock input
  input                       i_rst_n,    // Active-low reset input
// tx part
  input      [DATA_FRAME-1:0] i_tx_data,  // Transmit data input bus
  input                       i_tx_start, // Transmit start enable signal
  output                      o_tx,       // UART transmit serial data output
  output                      o_tx_done,  // Transmission complete indication signal
// rx part
  input                       i_rx,       // UART receive serial data input
  output     [DATA_FRAME-1:0] o_rx_data,  // Received data output bus
  output                      o_rx_done,  // Receive done signal
  output                      o_error     // Indicates a parity mismatch or stop bit error in the received UART frame
);

// Signal declaration
  wire w_tick;

// Control transmitting data via UART
  uart_transceiveruart_transmitter_trx #(
    .DATA_FRAME        (DATA_FRAME        ),
    .BAUD_RATE         (BAUD_RATE         ),
    .OVERSAMPLING_MODE (OVERSAMPLING_MODE ),
    .PARITY_TYPE       (PARITY_TYPE       ),
    .STOP_BIT          (STOP_BIT          ),
    .LSB               (LSB               )
  ) uart_transmitter_trx_wrapper (
    .i_clk             (i_clk             ),
    .i_rst_n           (i_rst_n           ),
    .i_tx_data         (i_tx_data         ),
    .i_tx_start        (i_tx_start        ),
    .i_tick            (w_tick            ),
    .o_tx              (o_tx              ),
    .o_transmit        (                  ),
    .o_tx_done         (o_tx_done         )
  );

// Control receiving data via UART
  uart_transceiveruart_receiver_trx #(
    .DATA_FRAME         (DATA_FRAME        ),
    .BAUD_RATE          (BAUD_RATE         ),
    .OVERSAMPLING_MODE  (OVERSAMPLING_MODE ),
    .PARITY_TYPE        (PARITY_TYPE       ),
    .STOP_BIT           (STOP_BIT          ),
    .LSB                (LSB               )
  ) uart_receiver_trx_wrapper (
    .i_clk              (i_clk             ),
    .i_rst_n            (i_rst_n           ),
    .i_rx               (i_rx              ),
    .i_tick             (w_tick            ),
    .o_rx_data          (o_rx_data         ),
    .o_rx_done          (o_rx_done         ),
    .o_error            (o_error           )
  );

// Module generate one bit period
  uart_transceiverbaud_rate_generator_trx #(
    .BAUD_RATE         (BAUD_RATE         ),
    .OVERSAMPLING_MODE (OVERSAMPLING_MODE ),
    .IN_CLK_HZ         (IN_CLK_HZ         )
  ) baud_rate_gen_trx_wrapper (
    .i_clk             (i_clk             ),
    .i_rst_n           (i_rst_n           ),
    .o_tick            (w_tick            )
  );

endmodule

// Control transmitting data via UART
module  uart_transceiveruart_transmitter_trx #(
 parameter DATA_FRAME        = 8,         // Number of data bits per UART frame (Type - Decimal, Default value = 8, Min value = 5, Max value = 9)
  parameter BAUD_RATE         = 115_200,  // UART transmission baud rate (Type - Decimal, Default value = 115_200, Value = [4_800, 9_600, 19_200, 38_400, 57_600, 115_200])
  parameter OVERSAMPLING_MODE = 16,       // Oversampling factor used for bit timing and sampling accuracy (Type - Decimal, Default value = 16, Value = [8, 16])
  parameter PARITY_TYPE       = 0,        // Parity configuration for error detection: 0 - PARITY_NONE, 1 - PARITY_EVEN and 2 - PARITY_ODD (Type - Decimal, Default value = 0, Value = [0, 1, 2])
  parameter STOP_BIT          = 0,        // Stop bit length configuration: 0 - 1 bit, 1 - 1.5 bit and 2 - 2 bit (Type - Decimal, Default value = 0, Value = [0, 1, 2])
  parameter LSB               = 1'b1      // Determines the transfer format of output data. When one, data starts from LSB, otherwise data starts from MSB (Type - Boolean, Default value = 1'b1, Min value = 1'b0, Max value = 1'b1)
) (
  input                       i_clk,      // System clock input
  input                       i_rst_n,    // Active-low reset input
  input      [DATA_FRAME-1:0] i_tx_data,  // UART transmit serial data output
  input                       i_tx_start, // Transmit start enable signal
  input                       i_tick,     // Input 'tick' pulse with a defined period
  output reg                  o_tx,       // UART transmit serial data output
  output reg                  o_transmit, // 'Busy' signal during data transfer
  output reg                  o_tx_done   // Transmission complete indication signal
);

// Localparam declaration
  localparam STOP_BIT_P1 = (STOP_BIT == 1)        ? (OVERSAMPLING_MODE / 2) : OVERSAMPLING_MODE;
  localparam STOP_BIT_P2 = (STOP_BIT == 0)        ? DATA_FRAME + 1 : DATA_FRAME + 2;
  localparam STOP_BIT_P3 = (PARITY_TYPE == 2'b00) ? STOP_BIT_P2 : STOP_BIT_P2 + 1;
  localparam I_CNT_VAL   = (PARITY_TYPE == 2'b00) ? DATA_FRAME + 2 : DATA_FRAME + 3;
  localparam B_CNT_WIDTH = $clog2(OVERSAMPLING_MODE);

// Signal declaration
  reg                       r_parity_bit;
  reg [DATA_FRAME - 1 :0]   r_tx_shift;
  reg [B_CNT_WIDTH:0]       r_baud_counter;
  reg [$clog2(I_CNT_VAL):0] r_bit_index;

// Create internal signals and counters
  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      r_baud_counter <= 'h0;
    end else if (!o_transmit || r_baud_counter[B_CNT_WIDTH]) begin
      r_baud_counter <= 'h0;
    end else begin
      if (i_tick) begin
        r_baud_counter <= r_baud_counter + 1;
      end
    end
  end

  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      r_bit_index <= 'h0;
    end else if (!o_transmit) begin
      r_bit_index <= 'h0;
    end else begin
      if (r_baud_counter[B_CNT_WIDTH]) begin
        r_bit_index <= r_bit_index + 1;
      end
    end
  end

  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      r_parity_bit <= 1'b0;
    end else if (i_tx_start && !o_transmit) begin
      case (PARITY_TYPE)
        2'b01:   r_parity_bit <=  ^i_tx_data;
        2'b10:   r_parity_bit <= ~^i_tx_data;
        default: r_parity_bit <= 1'b0;
      endcase
    end
  end

  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      r_tx_shift <= 'h0;
    end else if (i_tx_start && !o_transmit) begin
        r_tx_shift <= i_tx_data;
    end else if (r_baud_counter[B_CNT_WIDTH]) begin
     if (LSB) begin
        r_tx_shift <= {1'b1 ,r_tx_shift[DATA_FRAME-1:1]};
      end else begin
        r_tx_shift <= {r_tx_shift[DATA_FRAME-2:0], 1'b1};
      end
    end
  end

// Create output signals
  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      o_transmit <= 1'b0;
    end else if (r_baud_counter == STOP_BIT_P1 && r_bit_index == STOP_BIT_P3) begin
      o_transmit <= 1'b0;
    end else if (i_tx_start) begin
      o_transmit <= 1'b1;
    end
  end

  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      o_tx <= 1'b1;
    end else if (i_tx_start && !o_transmit) begin
      o_tx <= 1'b0;
    end else if (r_baud_counter[B_CNT_WIDTH]) begin
      if (PARITY_TYPE != 2'b00 && r_bit_index == DATA_FRAME) begin
        o_tx <= r_parity_bit;
      end else begin
        if (LSB) begin
          o_tx <= r_tx_shift[0];
        end else begin
          o_tx <= r_tx_shift[DATA_FRAME-1];
        end
      end
    end
  end

  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      o_tx_done <= 1'b0;
    end else if (r_baud_counter == STOP_BIT_P1 && r_bit_index == STOP_BIT_P3) begin
      o_tx_done <= 1'b1;
    end else begin
      o_tx_done <= 1'b0;
    end
  end

endmodule

// Control receiving data via UART
module uart_transceiveruart_receiver_trx #(
  parameter DATA_FRAME        = 8,          // Number of data bits per UART frame (Type - Decimal, Default value = 8, Min value = 5, Max value = 9)
  parameter BAUD_RATE         = 115_200,    // UART transmission baud rate (Type - Decimal, Default value = 115_200, Value = [4_800, 9_600, 19_200, 38_400, 57_600, 115_200])
  parameter OVERSAMPLING_MODE = 16,         // Oversampling factor used for bit timing and sampling accuracy (Type - Decimal, Default value = 16, Value = [8, 16])
  parameter PARITY_TYPE       = 0,          // Parity configuration for error detection: 0 - PARITY_NONE, 1 - PARITY_EVEN and 2 - PARITY_ODD (Type - Decimal, Default value = 0, Value = [0, 1, 2])
  parameter STOP_BIT          = 0,          // Stop bit length configuration: 0 - 1 bit, 1 - 1.5 bit and 2 - 2 bit (Type - Decimal, Default value = 0, Value = [0, 1, 2])
  parameter LSB               = 1'b1        // Determines the transfer format of output data. When one, data starts from LSB, otherwise data starts from MSB (Type - Boolean, Default value = 1'b1, Min value = 1'b0, Max value = 1'b1)
) (
  input                       i_clk,        // System clock input
  input                       i_rst_n,      // Active-low reset input
  input                       i_rx,         // UART receive serial data input
  input                       i_tick,       // Input 'tick' pulse with a defined period
  output reg [DATA_FRAME-1:0] o_rx_data,    // Received data output bus
  output reg                  o_rx_done,    // Receive done signal
  output reg                  o_error       // Indicates a parity mismatch or stop bit error in the received UART frame
);

// Localparam declaration
  localparam STOP_BIT_P1 = (STOP_BIT == 1)        ? (OVERSAMPLING_MODE / 2) : OVERSAMPLING_MODE;
  localparam STOP_BIT_P2 = (STOP_BIT == 0)        ? DATA_FRAME : DATA_FRAME + 1;
  localparam STOP_BIT_P3 = (PARITY_TYPE == 2'b00) ? STOP_BIT_P2 : STOP_BIT_P2 + 1;
  localparam I_CNT_VAL   = (PARITY_TYPE == 2'b00) ? DATA_FRAME + 1 : DATA_FRAME + 2;
  localparam B_CNT_WIDTH = $clog2(OVERSAMPLING_MODE);

// Signal declaration
  reg                               r_receive, r_parity_check, r_start_chk;
  reg [2:0]                         r_rx_sync;
  reg [$clog2(OVERSAMPLING_MODE):0] r_baud_counter;
  reg [$clog2(I_CNT_VAL-1):0]       r_bit_index;
  wire                              w_start_det;

// Create internal signals and counters
  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      r_rx_sync <= 3'b111;
    end else begin
      r_rx_sync <= {r_rx_sync[1:0], i_rx};
    end
  end

  assign w_start_det = ~r_receive & r_rx_sync[2] & ~r_rx_sync[1];

  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      r_start_chk <= 1'b0;
    end else if (w_start_det) begin
      r_start_chk <= 1'b1;
    end else if (r_baud_counter[B_CNT_WIDTH - 1]) begin
      r_start_chk <= 1'b0;
    end
  end

  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      r_receive <= 1'b0;
    end else if (r_baud_counter == STOP_BIT_P1 && r_bit_index == STOP_BIT_P3) begin
      r_receive <= 1'b0;
    end else if (!r_rx_sync[1] && r_baud_counter[B_CNT_WIDTH - 1] && r_start_chk) begin
      r_receive <= 1'b1;
    end
  end

  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      r_baud_counter <= 'h0;
    end else if (w_start_det || r_baud_counter[B_CNT_WIDTH] || (!r_receive && r_baud_counter[B_CNT_WIDTH - 1])) begin
      r_baud_counter <= 'h0;
    end else begin
      if (i_tick) begin
        r_baud_counter <= r_baud_counter + 1;
      end
    end
  end

  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      r_bit_index <= 'h0;
    end else if (!r_receive) begin
      r_bit_index <= 'h0;
    end else begin
      if (r_baud_counter[B_CNT_WIDTH]) begin
        r_bit_index <= r_bit_index + 1;
      end
    end
  end

// Create output signals
  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      o_rx_data <= 'h0;
    end else if (r_bit_index < DATA_FRAME && r_baud_counter[B_CNT_WIDTH]) begin
      if (LSB) begin
        o_rx_data <= {r_rx_sync[1], o_rx_data[DATA_FRAME-1:1]};
      end else begin
        o_rx_data <= {o_rx_data[DATA_FRAME-2:0], r_rx_sync[1]};
      end
    end
  end

  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      r_parity_check <= 1'b0;
    end else if (r_bit_index == I_CNT_VAL - 2 && r_baud_counter[B_CNT_WIDTH]) begin
      if (PARITY_TYPE == 2'b01) begin
        r_parity_check <= (r_rx_sync[1] != ^o_rx_data);
      end else if (PARITY_TYPE == 2'b10) begin
        r_parity_check <= (r_rx_sync[1] == ^o_rx_data);
      end
    end
  end

  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      o_rx_done <= 1'b0;
    end else if (r_baud_counter == STOP_BIT_P1 && r_bit_index == STOP_BIT_P3) begin
      o_rx_done <= ~r_parity_check && r_rx_sync[1];
    end else begin
      o_rx_done <= 1'b0;
    end
  end

  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      o_error <= 1'b0;
    end else if (r_baud_counter == STOP_BIT_P1 && r_bit_index == STOP_BIT_P3) begin
      o_error <= r_parity_check || ~r_rx_sync[1];
    end else begin
      o_error <= 1'b0;
    end
  end

endmodule

// Module generate one bit period
module uart_transceiverbaud_rate_generator_trx #(
  parameter IN_CLK_HZ         = 50_000_000, // Input operating frequency in Hz (Type - Decimal, Default value = 50_000_000, Min value = 1_000_000, Max value = 60_000_000)
  parameter BAUD_RATE         = 115_200,    // UART transmission baud rate (Type - Decimal, Default value = 115_200, Value = [4_800, 9_600, 19_200, 38_400, 57_600, 115_200])
  parameter OVERSAMPLING_MODE = 16          // Oversampling factor used for bit timing and sampling accuracy (Type - Decimal, Default value = 16, Value = [8, 16])
) (
  input      i_clk,                         // System clock input
  input      i_rst_n,                       // Active-low reset input
  output reg o_tick                         // Output 'tick' pulse with a defined period
);

// Counter parameters depends from UART speed and oscillator period
  localparam DIV_CNT_VAL   = (IN_CLK_HZ / (BAUD_RATE * OVERSAMPLING_MODE)) - 1;
  localparam DIV_CNT_VAL_T =  DIV_CNT_VAL [$clog2(DIV_CNT_VAL)-1:0];
  localparam DIV_CNT_WIDTH = $clog2(DIV_CNT_VAL);

  reg [DIV_CNT_WIDTH-1:0] r_count;

// Counter UART speed (bit period)
  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      r_count <= 'h0;
      o_tick  <= 1'b0;
    end else begin
      r_count <= r_count + 1;
      o_tick  <= 'b0;
      if (r_count == DIV_CNT_VAL_T) begin
        r_count <= 'h0;
        o_tick  <= 'b1;
      end
    end
  end

endmodule
