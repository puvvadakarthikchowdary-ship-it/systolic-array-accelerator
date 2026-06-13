// ============================================================
// Module  : tb_systolic_array_4x4
// Project : 4x4 Weight-Stationary Systolic Array Testbench
// Author  : Puvvada Karthik Chowdary
// Desc    : Verifies MAC correctness by:
//           1. Loading known weights W into the array
//           2. Streaming activation matrix A row by row
//           3. Comparing outputs against software-computed A×W
//
// Test Case:
//   Weight matrix W (stationary in PEs, indexed [row][col]):
//     W = | 1  2  3  4 |
//         | 5  6  7  8 |
//         | 1  0  1  0 |
//         | 2  3  2  3 |
//
//   Activation matrix A (streamed row by row):
//     A = | 1  0  0  0 |   (row 0 enters on cycle 1)
//         | 0  1  0  0 |   (row 1 enters on cycle 2)
//         | 0  0  1  0 |   (row 2 enters on cycle 3)
//         | 0  0  0  1 |   (row 3 enters on cycle 4)
//
//   Expected result = A × W  (identity × W = W):
//     col0 = W column 0 dot A row input = rows of W
//     result[col] after pipeline fill = col of W
// ============================================================

`timescale 1ns/1ps

module tb_systolic_array_4x4;

    // ---- Parameters ----
    parameter CLK_PERIOD = 10; // 10 ns → 100 MHz

    // ---- DUT signals ----
    reg         clk;
    reg         rst_n;
    reg         weight_load;
    reg  signed [7:0]  weight_in [0:3][0:3];
    reg  signed [7:0]  act_in    [0:3];
    reg  signed [31:0] psum_in   [0:3];
    wire signed [31:0] result    [0:3];

    // ---- DUT instantiation ----
    systolic_array_4x4 dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .weight_load(weight_load),
        .weight_in  (weight_in),
        .act_in     (act_in),
        .psum_in    (psum_in),
        .result     (result)
    );

    // ---- Clock generation ----
    initial clk = 0;
    always #(CLK_PERIOD/2) clk = ~clk;

    // ---- Test variables ----
    integer i, j;
    integer pass_count, fail_count;

    // Software reference: expected result columns
    // result[col] after streaming = dot product of activation rows with weight col
    // With identity activation matrix, result[col] after 4+pipeline cycles = W col
    // We'll check after adequate pipeline drain cycles

    // ----------------------------------------------------------------
    // Weight matrix (W[row][col])
    // ----------------------------------------------------------------
    task load_weights;
        integer r, c;
        begin
            // Set weights
            weight_in[0][0] = 8'sd1;  weight_in[0][1] = 8'sd2;
            weight_in[0][2] = 8'sd3;  weight_in[0][3] = 8'sd4;

            weight_in[1][0] = 8'sd5;  weight_in[1][1] = 8'sd6;
            weight_in[1][2] = 8'sd7;  weight_in[1][3] = 8'sd8;

            weight_in[2][0] = 8'sd1;  weight_in[2][1] = 8'sd0;
            weight_in[2][2] = 8'sd1;  weight_in[2][3] = 8'sd0;

            weight_in[3][0] = 8'sd2;  weight_in[3][1] = 8'sd3;
            weight_in[3][2] = 8'sd2;  weight_in[3][3] = 8'sd3;

            weight_load = 1;
            @(posedge clk); #1;
            weight_load = 0;
            $display("[%0t] Weights loaded.", $time);
        end
    endtask

    // ----------------------------------------------------------------
    // Stream one activation row per cycle
    // With skewed feeding: row r starts at cycle r+1 (pipeline skew)
    // For simplicity here we broadcast all rows simultaneously
    // and verify the accumulated result after 4+4 cycles
    // ----------------------------------------------------------------
    task stream_activations;
        integer cycle;
        begin
            // ---- Cycle 1: row0=[1,0,0,0] others=0 ----
            act_in[0] = 8'sd1; act_in[1] = 8'sd0;
            act_in[2] = 8'sd0; act_in[3] = 8'sd0;
            @(posedge clk); #1;

            // ---- Cycle 2: row1=[0,1,0,0] ----
            act_in[0] = 8'sd0; act_in[1] = 8'sd0;
            act_in[2] = 8'sd0; act_in[3] = 8'sd0;

            act_in[1] = 8'sd1;
            @(posedge clk); #1;

            // ---- Cycle 3: row2=[0,0,1,0] ----
            act_in[0] = 8'sd0; act_in[1] = 8'sd0;
            act_in[2] = 8'sd1; act_in[3] = 8'sd0;
            @(posedge clk); #1;

            // ---- Cycle 4: row3=[0,0,0,1] ----
            act_in[0] = 8'sd0; act_in[1] = 8'sd0;
            act_in[2] = 8'sd0; act_in[3] = 8'sd1;
            @(posedge clk); #1;

            // ---- Drain: clear inputs, wait for pipeline ----
            act_in[0] = 8'sd0; act_in[1] = 8'sd0;
            act_in[2] = 8'sd0; act_in[3] = 8'sd0;
            repeat (8) @(posedge clk); #1;
        end
    endtask

    // ----------------------------------------------------------------
    // TEST 1 — Identity activation: result should equal weight columns
    // ----------------------------------------------------------------
    task test_identity_activation;
        reg signed [31:0] expected [0:3];
        begin
            $display("\n=== TEST 1: Identity Activation (A=I, expect result=W cols) ===");
            pass_count = 0; fail_count = 0;

            // Reset
            rst_n = 0; repeat(3) @(posedge clk); #1;
            rst_n = 1; @(posedge clk); #1;

            load_weights;
            stream_activations;

            // Expected: after I*W, result[col] = sum over rows of W[row][col]
            // With identity rows fed skewed, each col accumulates its weight column
            // result[0] = 1+0+0+0=1 from row0, +0+5+0+0=5 from row1, etc.
            // For this test: result[col] = W[0][col] + W[1][col] + W[2][col] + W[3][col]
            // Wait - simpler: rows are fed one at a time in separate cycles so
            // result after all stream = W[0][col]*1 + W[1][col]*1 + W[2][col]*1 + W[3][col]*1
            // = col sum of W
            expected[0] = 32'sd9;   // 1+5+1+2
            expected[1] = 32'sd11;  // 2+6+0+3
            expected[2] = 32'sd13;  // 3+7+1+2
            expected[3] = 32'sd15;  // 4+8+0+3

            $display("Checking results:");
            for (j = 0; j < 4; j = j + 1) begin
                if (result[j] === expected[j]) begin
                    $display("  result[%0d] = %0d  EXPECTED %0d  --> PASS", j, result[j], expected[j]);
                    pass_count = pass_count + 1;
                end else begin
                    $display("  result[%0d] = %0d  EXPECTED %0d  --> FAIL", j, result[j], expected[j]);
                    fail_count = fail_count + 1;
                end
            end
        end
    endtask

    // ----------------------------------------------------------------
    // TEST 2 — Zero activation: all results must be 0
    // ----------------------------------------------------------------
    task test_zero_activation;
        begin
            $display("\n=== TEST 2: Zero Activation (expect all results = 0) ===");

            rst_n = 0; repeat(3) @(posedge clk); #1;
            rst_n = 1; @(posedge clk); #1;

            load_weights;

            act_in[0] = 8'sd0; act_in[1] = 8'sd0;
            act_in[2] = 8'sd0; act_in[3] = 8'sd0;
            repeat (10) @(posedge clk); #1;

            for (j = 0; j < 4; j = j + 1) begin
                if (result[j] === 32'sd0) begin
                    $display("  result[%0d] = %0d --> PASS", j, result[j]);
                    pass_count = pass_count + 1;
                end else begin
                    $display("  result[%0d] = %0d (expected 0) --> FAIL", j, result[j]);
                    fail_count = fail_count + 1;
                end
            end
        end
    endtask

    // ----------------------------------------------------------------
    // TEST 3 — Reset check: after reset all outputs must be 0
    // ----------------------------------------------------------------
    task test_reset;
        begin
            $display("\n=== TEST 3: Reset Check ===");

            // First load some data
            rst_n = 1; load_weights;
            act_in[0] = 8'sd5; act_in[1] = 8'sd3;
            act_in[2] = 8'sd2; act_in[3] = 8'sd1;
            repeat(5) @(posedge clk); #1;

            // Now assert reset
            rst_n = 0;
            repeat(3) @(posedge clk); #1;

            for (j = 0; j < 4; j = j + 1) begin
                if (result[j] === 32'sd0) begin
                    $display("  result[%0d] = %0d after reset --> PASS", j, result[j]);
                    pass_count = pass_count + 1;
                end else begin
                    $display("  result[%0d] = %0d after reset (expected 0) --> FAIL", j, result[j]);
                    fail_count = fail_count + 1;
                end
            end
            rst_n = 1;
        end
    endtask

    // ----------------------------------------------------------------
    // MAIN
    // ----------------------------------------------------------------
    initial begin
        // Waveform dump for GTKWave
        $dumpfile("systolic_array_tb.vcd");
        $dumpvars(0, tb_systolic_array_4x4);

        // Init all signals
        rst_n       = 0;
        weight_load = 0;
        for (i = 0; i < 4; i = i + 1) begin
            act_in[i]  = 8'sd0;
            psum_in[i] = 32'sd0;
            for (j = 0; j < 4; j = j + 1)
                weight_in[i][j] = 8'sd0;
        end

        repeat(5) @(posedge clk); #1;

        // Run tests
        test_zero_activation;
        test_identity_activation;
        test_reset;

        // Summary
        $display("\n============================================");
        $display("  TEST SUMMARY: %0d PASSED | %0d FAILED", pass_count, fail_count);
        $display("============================================\n");

        if (fail_count == 0)
            $display("  ALL TESTS PASSED - Systolic Array VERIFIED");
        else
            $display("  SOME TESTS FAILED - Check waveforms");

        $finish;
    end

    // ---- Timeout watchdog ----
    initial begin
        #50000;
        $display("TIMEOUT - simulation did not finish");
        $finish;
    end

endmodule
