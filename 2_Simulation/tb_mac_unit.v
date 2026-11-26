`timescale 1ns / 1ps

// =============================================================================
// Module: tb_mac_unit
// Purpose:
//   Self-checking unit testbench for mac_unit. Verifies signed 4-bit product
//   edge cases, multi-cycle signed accumulation, acc_clr vs. mac_en priority,
//   hold behavior when mac_en=0, asynchronous active-low reset, and 24-bit
//   positive/negative saturation clamping.
//
// Ports:
//   None (top-level simulation testbench)
//
// Timing:
//   Drives a 50 MHz clock (20 ns period). Inputs are updated on negedge clk
//   so they are stable before posedge clk; outputs are checked after posedge
//   clk settles.
// =============================================================================
module tb_mac_unit;

    localparam IN_WIDTH  = 4;
    localparam ACC_WIDTH = 24;
    localparam CLK_HALF  = 10; // 50 MHz clock (20 ns period)

    localparam signed [ACC_WIDTH-1:0] MAX_POS = {1'b0, {(ACC_WIDTH-1){1'b1}}};
    localparam signed [ACC_WIDTH-1:0] MAX_NEG = {1'b1, {(ACC_WIDTH-1){1'b0}}};

    reg                        clk;
    reg                        rst_n;
    reg                        mac_en;
    reg                        acc_clr;
    reg  [IN_WIDTH-1:0]        weight;
    reg  [IN_WIDTH-1:0]        activation;
    wire signed [ACC_WIDTH-1:0] mac_out;

    integer pass_count;
    integer total_tests;
    integer idx;

    mac_unit #(
        .IN_WIDTH(IN_WIDTH),
        .ACC_WIDTH(ACC_WIDTH)
    ) uut (
        .clk        (clk),
        .rst_n      (rst_n),
        .mac_en     (mac_en),
        .acc_clr    (acc_clr),
        .weight     (weight),
        .activation (activation),
        .mac_out    (mac_out)
    );

    initial clk = 1'b0;
    always #CLK_HALF clk = ~clk;

    task check_result;
        input signed [ACC_WIDTH-1:0] expected;
        input [8*64-1:0]             test_name;
        begin
            total_tests = total_tests + 1;
            if (mac_out === expected) begin
                pass_count = pass_count + 1;
                $display("[PASS] %0s | mac_out=%0d (0x%06h)", test_name, mac_out, mac_out);
            end else begin
                $display("[FAIL] %0s | expected=%0d (0x%06h), got=%0d (0x%06h)",
                         test_name, expected, expected, mac_out, mac_out);
            end
        end
    endtask

    task clear_acc;
        begin
            @(negedge clk);
            acc_clr    = 1'b1;
            mac_en     = 1'b0;
            weight     = 4'h0;
            activation = 4'h0;
            @(posedge clk);
            #1;
            @(negedge clk);
            acc_clr = 1'b0;
        end
    endtask

    task step_mac;
        input [IN_WIDTH-1:0] w_in;
        input [IN_WIDTH-1:0] a_in;
        begin
            @(negedge clk);
            acc_clr    = 1'b0;
            mac_en     = 1'b1;
            weight     = w_in;
            activation = a_in;
            @(posedge clk);
            #1;
        end
    endtask

    initial begin
        pass_count  = 0;
        total_tests = 0;
        rst_n       = 1'b0;
        mac_en      = 1'b0;
        acc_clr     = 1'b0;
        weight      = 4'h0;
        activation  = 4'h0;

        // Release reset cleanly after two clock edges
        repeat (2) @(posedge clk);
        #1;
        check_result(24'sd0, "Initial async reset clears mac_out");
        @(negedge clk);
        rst_n = 1'b1;

        // 1. Signed multiplication edge cases
        clear_acc;
        step_mac(4'h8, 4'h8); // (-8) * (-8) = +64
        check_result(24'sd64, "Signed product (-8) * (-8) = 64");

        clear_acc;
        step_mac(4'h8, 4'h7); // (-8) * 7 = -56
        check_result(-24'sd56, "Signed product (-8) * 7 = -56");

        clear_acc;
        step_mac(4'h7, 4'h7); // 7 * 7 = 49
        check_result(24'sd49, "Signed product 7 * 7 = 49");

        clear_acc;
        step_mac(4'h0, 4'h8); // 0 * (-8) = 0
        check_result(24'sd0, "Zero product 0 * (-8) = 0");

        clear_acc;
        step_mac(4'h7, 4'h0); // 7 * 0 = 0
        check_result(24'sd0, "Zero product 7 * 0 = 0");

        // 2. Short sequence accumulation vs hand-calculated sum:
        //    (-8)*(-8) + (-8)*7 + 7*7 + (-3)*5 + 6*(-2)
        //    = 64 - 56 + 49 - 15 - 12 = 30
        clear_acc;
        step_mac(4'h8, 4'h8); // 64
        step_mac(4'h8, 4'h7); // 64 - 56 = 8
        step_mac(4'h7, 4'h7); // 8 + 49 = 57
        step_mac(4'hD, 4'h5); // 57 + (-3)*5 = 42
        step_mac(4'h6, 4'hE); // 42 + 6*(-2) = 30
        check_result(24'sd30, "Sequence accumulation sum = 30");

        // 3. acc_clr wins when acc_clr=1 and mac_en=1 simultaneously
        @(negedge clk);
        acc_clr    = 1'b1;
        mac_en     = 1'b1;
        weight     = 4'h7;
        activation = 4'h7;
        @(posedge clk);
        #1;
        check_result(24'sd0, "Priority: acc_clr=1 beats mac_en=1");

        // 4. Value preserved when mac_en=0 and acc_clr=0
        clear_acc;
        step_mac(4'h5, 4'h5); // mac_out = 25
        @(negedge clk);
        acc_clr    = 1'b0;
        mac_en     = 1'b0;
        weight     = 4'h8;
        activation = 4'h8;
        repeat (3) @(posedge clk);
        #1;
        check_result(24'sd25, "Hold value when mac_en=0 and acc_clr=0");

        // 5. Asynchronous reset clears mac_out immediately without posedge clk
        @(negedge clk);
        #2;
        rst_n = 1'b0;
        #1;
        check_result(24'sd0, "Async reset clears mac_out between clocks");
        @(negedge clk);
        rst_n = 1'b1;

        // 6. Positive and negative 24-bit saturation checks
        //    Max step is (-8)*(-8) = +64; 131,072 steps reach and exceed +8,388,607
        clear_acc;
        @(negedge clk);
        mac_en     = 1'b1;
        acc_clr    = 1'b0;
        weight     = 4'h8;
        activation = 4'h8;
        for (idx = 0; idx < 131072; idx = idx + 1) begin
            @(posedge clk);
        end
        #1;
        check_result(MAX_POS, "Positive saturation clamps at 24'h7FFFFF");

        //    Min step is (-8)*7 = -56; 149,797 steps reach and exceed -8,388,608
        clear_acc;
        @(negedge clk);
        mac_en     = 1'b1;
        acc_clr    = 1'b0;
        weight     = 4'h8;
        activation = 4'h7;
        for (idx = 0; idx < 149797; idx = idx + 1) begin
            @(posedge clk);
        end
        #1;
        check_result(MAX_NEG, "Negative saturation clamps at 24'h800000");

        $display("------------------------------------------------------------");
        $display("%0d / %0d tests passed", pass_count, total_tests);
        $finish;
    end

endmodule
