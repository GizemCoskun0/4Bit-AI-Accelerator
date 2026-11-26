`timescale 1ns / 1ps

// =============================================================================
// Module: mac_unit
// Purpose:
//   Signed multiply-accumulate unit with 24-bit saturation for the 4-bit
//   quantized shape classification accelerator. Multiplies a 4-bit signed
//   weight by a 4-bit signed activation, sign-extends the 8-bit product to
//   ACC_WIDTH bits, and accumulates it into mac_out with overflow clamping.
//
// Ports:
//   clk        - System clock (rising-edge triggered)
//   rst_n      - Asynchronous active-low reset (clears mac_out to 0)
//   mac_en     - Synchronous accumulate enable (active-high)
//   acc_clr    - Synchronous accumulator clear (active-high, priority > mac_en)
//   weight     - Signed two's complement weight operand [IN_WIDTH-1:0]
//   activation - Signed two's complement pixel operand [IN_WIDTH-1:0]
//   mac_out    - Registered saturated signed running sum [ACC_WIDTH-1:0]
//
// Timing:
//   Combinational multiply, sign-extension, sum, and overflow detection.
//   mac_out updates on posedge clk (1-cycle latency) or immediately on
//   negedge rst_n.
// =============================================================================
module mac_unit #(
    parameter IN_WIDTH  = 4,
    parameter ACC_WIDTH = 24
)(
    input                             clk,
    input                             rst_n,
    input                             mac_en,
    input                             acc_clr,
    input      [IN_WIDTH-1:0]         weight,
    input      [IN_WIDTH-1:0]         activation,
    output reg signed [ACC_WIDTH-1:0] mac_out
);

    localparam PROD_WIDTH = 2 * IN_WIDTH;
    localparam signed [ACC_WIDTH-1:0] MAX_POS  = {1'b0, {(ACC_WIDTH-1){1'b1}}};
    localparam signed [ACC_WIDTH-1:0] MAX_NEG  = {1'b1, {(ACC_WIDTH-1){1'b0}}};
    localparam signed [ACC_WIDTH-1:0] ACC_ZERO = {ACC_WIDTH{1'b0}};

    // Explicit signed cast ensures Verilog performs signed multiplication
    wire signed [IN_WIDTH-1:0]   signed_w = $signed(weight);
    wire signed [IN_WIDTH-1:0]   signed_a = $signed(activation);
    wire signed [PROD_WIDTH-1:0] p        = signed_w * signed_a;

    // Sign-extend product from 2*IN_WIDTH bits to ACC_WIDTH bits
    wire signed [ACC_WIDTH-1:0]  p_ext = {{(ACC_WIDTH - PROD_WIDTH){p[PROD_WIDTH-1]}}, p};
    wire signed [ACC_WIDTH-1:0]  sum   = mac_out + p_ext;

    // Two's complement overflow detection:
    //   pos_ovf: non-negative + non-negative produced negative result
    //   neg_ovf: negative + negative produced non-negative result
    wire pos_ovf = ~mac_out[ACC_WIDTH-1] & ~p_ext[ACC_WIDTH-1] &  sum[ACC_WIDTH-1];
    wire neg_ovf =  mac_out[ACC_WIDTH-1] &  p_ext[ACC_WIDTH-1] & ~sum[ACC_WIDTH-1];

    // Accumulator register: priority rst_n (async) > acc_clr > mac_en
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mac_out <= ACC_ZERO;
        end else if (acc_clr) begin
            mac_out <= ACC_ZERO;
        end else if (mac_en) begin
            if (pos_ovf) begin
                mac_out <= MAX_POS;
            end else if (neg_ovf) begin
                mac_out <= MAX_NEG;
            end else begin
                mac_out <= sum;
            end
        end
    end

endmodule
