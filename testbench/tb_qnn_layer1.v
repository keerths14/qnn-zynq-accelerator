`timescale 1ns / 1ps

module tb_qnn_layer1;

    // ---------------------------------------------------------
    // Parameters
    // ---------------------------------------------------------
    parameter INPUTS  = 784;
    parameter NEURONS = 16;

    // ---------------------------------------------------------
    // Clock / reset / start
    // ---------------------------------------------------------
    reg clk;
    reg rst;
    reg start;

    // ---------------------------------------------------------
    // DUT outputs
    // ---------------------------------------------------------
    wire busy;
    wire done;

    wire signed [127:0] output_data;

    // ---------------------------------------------------------
    // Golden values
    // ---------------------------------------------------------
    reg signed [7:0] golden_l1 [0:NEURONS-1];
    reg signed [31:0] golden_acc [0:NEURONS-1];

    integer i;
    integer errors;

    // ---------------------------------------------------------
    // DUT
    // ---------------------------------------------------------
    qnn_layer1 #(
        .INPUTS(INPUTS),
        .NEURONS(NEURONS)
    ) dut (
        .clk(clk),
        .rst(rst),
        .start(start),
        .busy(busy),
        .done(done),
        .output_data(output_data)
    );

    // ---------------------------------------------------------
    // Clock
    // 100 MHz = 10 ns period
    // ---------------------------------------------------------
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // ---------------------------------------------------------
    // Test
    // ---------------------------------------------------------
    initial begin

        rst    = 1'b1;
        start  = 1'b0;
        errors = 0;

        // -----------------------------------------------------
        // Load golden files
        // -----------------------------------------------------
        $readmemh("golden_l1.mem",     golden_l1);
        $readmemh("golden_l1_acc.mem", golden_acc);

        // -----------------------------------------------------
        // Reset
        // -----------------------------------------------------
        #20;
        rst = 1'b0;

        // -----------------------------------------------------
        // Start computation
        // -----------------------------------------------------
        #10;
        start = 1'b1;

        #10;
        start = 1'b0;

        // -----------------------------------------------------
        // Wait until Layer-1 completes
        // -----------------------------------------------------
        wait(done == 1'b1);

        // Allow NBA updates
        #1;

        // -----------------------------------------------------
        // Display results
        // -----------------------------------------------------
        $display("");
        $display("==============================================");
        $display("          QNN LAYER-1 TEST");
        $display("==============================================");
        $display("");

        // -----------------------------------------------------
        // Compare 16 INT8 outputs
        // -----------------------------------------------------
        for (i = 0; i < NEURONS; i = i + 1) begin

            $display(
                "Neuron %0d : RTL = %0d | GOLDEN = %0d",
                i,
                $signed(output_data[i*8 +: 8]),
                golden_l1[i]
            );

            if ($signed(output_data[i*8 +: 8]) !== golden_l1[i]) begin

                $display("           >>> FAIL <<<");
                errors = errors + 1;

            end
            else begin

                $display("           >>> PASS <<<");

            end

        end

        // -----------------------------------------------------
        // Final result
        // -----------------------------------------------------
        $display("");
        $display("==============================================");

        if (errors == 0) begin

            $display("        LAYER-1 OUTPUT: PASS");
            $display("        All 16 outputs match golden values!");

        end
        else begin

            $display("        LAYER-1 OUTPUT: FAIL");
            $display("        Errors = %0d", errors);

        end

        $display("==============================================");
        $display("");

        #20;

        $finish;

    end

endmodule