module argmax_unit #(
    parameter SCORE_WIDTH = 24,
    parameter NEURON_BITS = 2
)(
    input  wire                          clk,
    input  wire                          rst_n,
    input  wire                          score_valid,
    input  wire signed [SCORE_WIDTH-1:0] score,
    input  wire                          done_in,
    output reg         [NEURON_BITS-1:0] predicted_class
);

    localparam signed [SCORE_WIDTH-1:0] MIN_SCORE = {1'b1, {(SCORE_WIDTH-1){1'b0}}};

    reg signed [SCORE_WIDTH-1:0] max_score;
    reg        [NEURON_BITS-1:0] current_index;
    reg        [NEURON_BITS-1:0] max_index;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            max_score       <= MIN_SCORE;
            current_index   <= {NEURON_BITS{1'b0}};
            max_index       <= {NEURON_BITS{1'b0}};
            predicted_class <= {NEURON_BITS{1'b0}};
        end else if (done_in) begin
            max_score       <= MIN_SCORE;
            current_index   <= {NEURON_BITS{1'b0}};
            max_index       <= {NEURON_BITS{1'b0}};
        end else if (score_valid) begin
            if ((current_index == {NEURON_BITS{1'b0}}) || (score > max_score)) begin
                max_score       <= score;
                max_index       <= current_index;
                predicted_class <= current_index;
            end else begin
                predicted_class <= max_index;
            end
            current_index <= current_index + 1'b1;
        end
    end

endmodule