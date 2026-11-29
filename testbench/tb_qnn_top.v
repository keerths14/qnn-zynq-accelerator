`timescale 1ns / 1ps

module tb_qnn_top;

    // ============================================================
    // DUT signals
    // ============================================================
    reg clk;
    reg rst;
    reg start;

    reg [9:0] ext_input_addr;
    reg signed [7:0] ext_input_data;
    reg ext_input_we;

    wire busy;
    wire done;

    wire signed [127:0] layer1_output;
    wire signed [319:0] logits;
    wire [3:0] prediction;

    // ============================================================
    // Test vector storage
    // ============================================================
    reg [7:0] test_input [0:783];

    // ============================================================
    // Expected INT8 predictions
    // From QNN_RTL_GOLDEN_VECTORS.npz
    // ============================================================
    integer expected_prediction [0:8];

    integer test_num;
    integer errors;
    integer i;

    // ============================================================
    // DUT
    // ============================================================
    qnn_top dut (
        .clk            (clk),
        .rst            (rst),
        .start          (start),
        .ext_input_addr (ext_input_addr),
        .ext_input_data (ext_input_data),
        .ext_input_we   (ext_input_we),
        .busy           (busy),
        .done           (done),
        .layer1_output  (layer1_output),
        .logits         (logits),
        .prediction     (prediction)
    );

    // ============================================================
    // Clock: 100MHz (10ns period)
    // ============================================================
    always #5 clk = ~clk;

    // ============================================================
    // Expected predictions
    //
    // Test 1 -> 7
    // Test 2 -> 2
    // Test 3 -> 1
    // Test 4 -> 0
    // Test 5 -> 4
    // Test 6 -> 1
    // Test 7 -> 4
    // Test 8 -> 9
    // Test 9 -> 6
    // ============================================================
    initial begin
        expected_prediction[0] = 7;
        expected_prediction[1] = 2;
        expected_prediction[2] = 1;
        expected_prediction[3] = 0;
        expected_prediction[4] = 4;
        expected_prediction[5] = 1;
        expected_prediction[6] = 4;
        expected_prediction[7] = 9;
        expected_prediction[8] = 6;
    end

    // ============================================================
    // Run one test
    // ============================================================
    task run_test;
        input integer test_id;
        begin

            $display("");
            $display("==============================================");
            $display("                 TEST %0d", test_id + 1);
            $display("==============================================");

            // ----------------------------------------------------
            // Reset DUT before loading vector
            // ----------------------------------------------------
            rst = 1'b1;
            start = 1'b0;
            ext_input_we = 1'b0;
            ext_input_addr = 10'd0;
            ext_input_data = 8'sd0;

            #20;
            rst = 1'b0;
            #10;

            // ----------------------------------------------------
            // Load selected test vector into TB memory
            // ----------------------------------------------------
            case (test_id)
                0: $readmemh("QNN_TEST_VECTORS/input_test_1.mem", test_input);
                1: $readmemh("QNN_TEST_VECTORS/input_test_2.mem", test_input);
                2: $readmemh("QNN_TEST_VECTORS/input_test_3.mem", test_input);
                3: $readmemh("QNN_TEST_VECTORS/input_test_4.mem", test_input);
                4: $readmemh("QNN_TEST_VECTORS/input_test_5.mem", test_input);
                5: $readmemh("QNN_TEST_VECTORS/input_test_6.mem", test_input);
                6: $readmemh("QNN_TEST_VECTORS/input_test_7.mem", test_input);
                7: $readmemh("QNN_TEST_VECTORS/input_test_8.mem", test_input);
                8: $readmemh("QNN_TEST_VECTORS/input_test_9.mem", test_input);
            endcase

            // ----------------------------------------------------
            // Dynamically write 784 bytes via external input port
            // ----------------------------------------------------
            for (i = 0; i < 784; i = i + 1) begin
                @(posedge clk);
                ext_input_addr <= i;
                ext_input_data <= test_input[i];
                ext_input_we   <= 1'b1;
            end
            @(posedge clk);
            ext_input_we   <= 1'b0;
            #10;

            // ----------------------------------------------------
            // Start accelerator
            // ----------------------------------------------------
            @(posedge clk);
            start <= 1'b1;

            @(posedge clk);
            start <= 1'b0;

            $display(
                "Accelerator started for TEST %0d via external write port",
                test_id + 1
            );

            // ----------------------------------------------------
            // Wait for accelerator
            // ----------------------------------------------------
            wait(done == 1'b1);

            @(posedge clk);

            // ----------------------------------------------------
            // Display result
            // ----------------------------------------------------
            $display(
                "RTL prediction     = %0d",
                prediction
            );

            $display(
                "Expected prediction = %0d",
                expected_prediction[test_id]
            );

            // ----------------------------------------------------
            // Compare
            // ----------------------------------------------------
            if (prediction === expected_prediction[test_id]) begin
                $display("RESULT              = PASS");
            end else begin
                $display("RESULT              = FAIL");
                errors = errors + 1;
            end

            // ----------------------------------------------------
            // Small gap before next test
            // ----------------------------------------------------
            #20;

        end
    endtask

    // ============================================================
    // Main test
    // ============================================================
    initial begin
        clk = 1'b0;
        rst = 1'b1;
        start = 1'b0;
        ext_input_we = 1'b0;
        ext_input_addr = 10'd0;
        ext_input_data = 8'sd0;

        errors = 0;

        $display("");
        $display("==============================================");
        $display("       QNN 9-VECTOR RTL VERIFICATION");
        $display("==============================================");

        // Run all 9 tests
        for (test_num = 0; test_num < 9; test_num = test_num + 1) begin
            run_test(test_num);
        end

        // Final result
        $display("");
        $display("==============================================");
        $display("             FINAL RESULT");
        $display("==============================================");

        if (errors == 0) begin
            $display("");
            $display("        ALL 9 RTL TESTS PASSED");
            $display("");
            $display("        9 / 9 predictions matched");
            $display("");
        end else begin
            $display("");
            $display("        RTL TESTS FAILED");
            $display("        Total failures = %0d", errors);
            $display("");
        end

        $display("==============================================");

        #20;
        $finish;
    end

endmodule