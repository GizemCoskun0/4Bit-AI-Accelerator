module relu_unit #(
    parameter WIDTH = 24
)(
    input  wire                    clk,
    input  wire                    rst_n,
    input  wire                    relu_en,
    input  wire signed [WIDTH-1:0] data_in,
    output reg  signed [WIDTH-1:0] data_out
);

    wire signed [WIDTH-1:0] relu_val;

    assign relu_val = data_in[WIDTH-1] ? {WIDTH{1'b0}} : data_in;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            data_out <= {WIDTH{1'b0}};
        end else if (relu_en) begin
            data_out <= relu_val;
        end
    end

endmodule