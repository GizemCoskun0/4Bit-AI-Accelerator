module tb_relu_argmax;

    reg clk;
    reg rst_n;

    reg                relu_en;
    reg  signed [23:0] relu_in;
    wire signed [23:0] relu_out;

    reg                score_valid;
    reg  signed [23:0] score;
    reg                done_in;
    wire        [1:0]  predicted_class;

    integer errors;

    initial begin
        clk = 1'b0;
        forever #10 clk = ~clk;
    end

    relu_unit #(.WIDTH(24)) uut_relu (
        .clk     (clk),
        .rst_n   (rst_n),
        .relu_en (relu_en),
        .data_in (relu_in),
        .data_out(relu_out)
    );

    argmax_unit #(.SCORE_WIDTH(24), .NEURON_BITS(2)) uut_argmax (
        .clk            (clk),
        .rst_n          (rst_n),
        .score_valid    (score_valid),
        .score          (score),
        .done_in        (done_in),
        .predicted_class(predicted_class)
    );

    task run_argmax_test;
        input signed [23:0]   s0;
        input signed [23:0]   s1;
        input signed [23:0]   s2;
        input        [1:0]    expected;
        input        [8*24:1] test_name;
        begin
            @(negedge clk); score_valid = 1'b1; score = s0;
            @(posedge clk); #1;
            @(negedge clk); score_valid = 1'b1; score = s1;
            @(posedge clk); #1;
            @(negedge clk); score_valid = 1'b1; score = s2;
            @(posedge clk); #1;

            if (predicted_class !== expected) begin
                $display("[FAIL-ARGMAX] %0s | Expected=%0d, Got=%0d", test_name, expected, predicted_class);
                errors = errors + 1;
            end else begin
                $display("[PASS-ARGMAX] %0s -> class=%0d", test_name, predicted_class);
            end

            @(negedge clk); score_valid = 1'b0; done_in = 1'b1;
            @(posedge clk); #1;
            if (predicted_class !== expected) begin
                $display("[FAIL-DONE]   %0s | predicted_class changed during done_in: %0d", test_name, predicted_class);
                errors = errors + 1;
            end

            @(negedge clk); done_in = 1'b0;
            @(posedge clk); #1;
        end
    endtask

    initial begin
        $dumpfile("relu_argmax.vcd");
        $dumpvars(0, tb_relu_argmax);

        errors      = 0;
        rst_n       = 1'b0;
        relu_en     = 1'b0;
        relu_in     = 24'sd0;
        score_valid = 1'b0;
        score       = 24'sd0;
        done_in     = 1'b0;

        #25;
        rst_n = 1'b1;

        $display("\n=== RELU UNIT TESTS ===");
        @(negedge clk); relu_in = -24'sd5; relu_en = 1'b1;
        @(posedge clk); #1;
        if (relu_out !== 24'sd0) begin $display("[FAIL-RELU] -5 -> %0d", relu_out); errors = errors + 1; end
        else $display("[PASS-RELU] -5 -> 0");

        @(negedge clk); relu_in = 24'sd0; relu_en = 1'b1;
        @(posedge clk); #1;
        if (relu_out !== 24'sd0) begin $display("[FAIL-RELU] 0 -> %0d", relu_out); errors = errors + 1; end
        else $display("[PASS-RELU]  0 -> 0");

        @(negedge clk); relu_in = 24'sd5; relu_en = 1'b1;
        @(posedge clk); #1;
        if (relu_out !== 24'sd5) begin $display("[FAIL-RELU] 5 -> %0d", relu_out); errors = errors + 1; end
        else $display("[PASS-RELU]  5 -> 5");

        @(negedge clk); relu_in = 24'sd999; relu_en = 1'b0;
        @(posedge clk); #1;
        if (relu_out !== 24'sd5) begin $display("[FAIL-RELU] Hold -> %0d", relu_out); errors = errors + 1; end
        else $display("[PASS-RELU] Hold (relu_en=0) -> 5 preserved");

        $display("\n=== ARGMAX UNIT TESTS ===");
        run_argmax_test(24'sd47, 24'sd0,  24'sd573, 2'd2, "(47, 0, 573)");
        run_argmax_test(24'sd0,  24'sd0,  24'sd0,   2'd0, "(0, 0, 0) Tie");
        run_argmax_test(24'sd5,  24'sd5,  24'sd3,   2'd0, "(5, 5, 3) Tie");
        run_argmax_test(24'sd10, 24'sd20, 24'sd20,  2'd1, "(10, 20, 20) Tie");

        $display("\n----------------------------------------");
        if (errors == 0)
            $display("ALL UNIT TESTS PASSED (0 errors)!");
        else
            $display("TOTAL ERRORS FOUND: %0d", errors);
        $display("----------------------------------------\n");
        $finish;
    end

endmodule