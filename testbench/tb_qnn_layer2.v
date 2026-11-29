`timescale 1ns / 1ps

module tb_qnn_layer2;

    parameter INPUTS  = 16;
    parameter NEURONS = 10;

    reg clk;
    reg rst;
    reg start;

    reg signed [127:0] input_data;

    wire busy;
    wire done;

    wire signed [319:0] output_accumulators;

    wire [3:0] prediction;

    reg signed [31:0] expected_acc [0:9];
    reg signed [7:0]  layer1_input [0:15];

    integer i;
    integer errors;

    // ------------------------------------------------------------
    // DUT
    // ------------------------------------------------------------

    qnn_layer2 #(
        .INPUTS(INPUTS),
        .NEURONS(NEURONS)
    ) dut (
        .clk(clk),
        .rst(rst),
        .start(start),
        .input_data(input_data),
        .busy(busy),
        .done(done),
        .output_accumulators(output_accumulators),
        .prediction(prediction)
    );

    // ------------------------------------------------------------
    // Clock
    // ------------------------------------------------------------

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // ------------------------------------------------------------
    // Test
    // ------------------------------------------------------------

    initial begin

        rst = 1'b1;
        start = 1'b0;
        input_data = 128'd0;
        errors = 0;

        // --------------------------------------------------------
        // Load golden data
        // --------------------------------------------------------

        $readmemh("golden_l2_acc.mem", expected_acc);
        $readmemh("golden_l1.mem", layer1_input);

        // --------------------------------------------------------
        // Pack 16 INT8 Layer-1 outputs
        // --------------------------------------------------------

        for (i = 0; i < 16; i = i + 1) begin

            input_data[i*8 +: 8] = layer1_input[i];

        end

        // --------------------------------------------------------
        // Reset
        // --------------------------------------------------------

        #20;

        rst = 1'b0;

        // --------------------------------------------------------
        // Start
        // --------------------------------------------------------

        #10;

        start = 1'b1;

        #10;

        start = 1'b0;

        // --------------------------------------------------------
        // Wait for completion
        // --------------------------------------------------------

        wait(done == 1'b1);

        #1;

        // --------------------------------------------------------
        // Display
        // --------------------------------------------------------

        $display("");
        $display("==============================================");
        $display("           QNN LAYER-2 TEST");
        $display("==============================================");
        $display("");

        // --------------------------------------------------------
        // Compare logits
        // --------------------------------------------------------

        for (i = 0; i < 10; i = i + 1) begin

            $display(
                "Neuron %0d : RTL = %0d | GOLDEN = %0d",
                i,
                $signed(output_accumulators[i*32 +: 32]),
                expected_acc[i]
            );

            if (
                $signed(output_accumulators[i*32 +: 32])
                != expected_acc[i]
            ) begin

                $display("           >>> FAIL <<<");

                errors = errors + 1;

            end
            else begin

                $display("           >>> PASS <<<");

            end

        end

        // --------------------------------------------------------
        // Prediction
        // --------------------------------------------------------

        $display("");

        $display(
            "Prediction : RTL = %0d | GOLDEN = 7",
            prediction
        );

        if (prediction != 4'd7) begin

            $display("           >>> FAIL <<<");

            errors = errors + 1;

        end
        else begin

            $display("           >>> PASS <<<");

        end

        // --------------------------------------------------------
        // Final result
        // --------------------------------------------------------

        $display("");
        $display("==============================================");

        if (errors == 0) begin

            $display("          LAYER-2 TEST : PASS");
            $display("          All 10 logits match!");
            $display("          Prediction = 7");

        end
        else begin

            $display("          LAYER-2 TEST : FAIL");
            $display("          Errors = %0d", errors);

        end

        $display("==============================================");
        $display("");

        #20;

        $finish;

    end

endmodule