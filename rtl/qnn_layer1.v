`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
// Company      : Amrita Vishwa Vidyapeetham
// Project      : INT8 QNN Accelerator
// Module       : qnn_layer1
//
// Layer 1:
//      Input  : 784 INT8 values
//      Weight : 784 x 16 INT8 values
//      Bias   : 16 INT32 values
//      Output : 16 INT8 ReLU activations
//
// Processing:
//      784 MAC cycles
//      16 neurons processed in parallel
//
// Memory files:
//      input.mem
//      w1.mem
//      b1.mem
//
// Output:
//      output_data[7:0]       = neuron 0
//      output_data[15:8]      = neuron 1
//      ...
//      output_data[127:120]   = neuron 15
//////////////////////////////////////////////////////////////////////////////////

module qnn_layer1 #(
    parameter INPUTS  = 784,
    parameter NEURONS = 16
)(
    input  wire clk,
    input  wire rst,
    input  wire start,

    // External input write interface
    input  wire [9:0] ext_addr,
    input  wire signed [7:0] ext_data,
    input  wire ext_we,

    output reg busy,
    output reg done,

    output reg signed [127:0] output_data
);

    // ============================================================
    // MEMORY
    // ============================================================

    reg signed [7:0] input_mem [0:INPUTS-1];

    // Synchronous external write to input_mem when accelerator is idle
    always @(posedge clk) begin
        if (ext_we && !busy) begin
            input_mem[ext_addr] <= ext_data;
        end
    end

    reg signed [7:0] weight_mem [0:(INPUTS*NEURONS)-1];

    reg signed [31:0] bias_mem [0:NEURONS-1];


    // ============================================================
    // ACCUMULATORS
    // ============================================================

    reg signed [31:0] accum [0:NEURONS-1];


    // ============================================================
    // CONTROL
    // ============================================================

    integer input_idx;
    integer n;


    // ============================================================
    // TEMPORARY VARIABLES
    // ============================================================

    reg signed [15:0] product;

    reg signed [31:0] final_acc;

    reg signed [31:0] relu_value;

    reg signed [63:0] requant_temp;

    reg signed [31:0] requant_value;


    // ============================================================
    // REQUANTIZATION
    //
    // Python:
    //
    // layer1_real =
    //      relu_acc * ACC1_SCALE
    //
    // layer1_int8 =
    //      round(layer1_real / L1_ACT_SCALE)
    //
    // Ratio:
    //
    // ACC1_SCALE / L1_ACT_SCALE
    //      approximately 0.000262...
    //
    // Fixed point:
    //
    // ratio * 2^24 approximately 4404
    //
    // Therefore:
    //
    // output = round(relu_acc * 4404 / 2^24)
    // ============================================================

    localparam integer REQUANT_MULT  = 4404;

    localparam integer REQUANT_SHIFT = 24;

    localparam integer ROUND_OFFSET = 8388608;


    // ============================================================
    // LOAD TRAINED PARAMETERS
    // ============================================================

    initial begin

        $display("");
        $display("==============================================");
        $display("      QNN LAYER-1 MEMORY INITIALIZATION");
        $display("==============================================");

        $display("Loading input.mem...");

        $readmemh(
            "input.mem",
            input_mem
        );

        $display("Loading w1.mem...");

        $readmemh(
            "w1.mem",
            weight_mem
        );

        $display("Loading b1.mem...");

        $readmemh(
            "b1.mem",
            bias_mem
        );


        // --------------------------------------------------------
        // DEBUG CHECK
        // --------------------------------------------------------

        $display("");
        $display("Memory check:");

        $display(
            "input_mem[0]  = %0d",
            input_mem[0]
        );

        $display(
            "input_mem[1]  = %0d",
            input_mem[1]
        );

        $display(
            "input_mem[2]  = %0d",
            input_mem[2]
        );

        $display(
            "weight_mem[0] = %0d",
            weight_mem[0]
        );

        $display(
            "weight_mem[1] = %0d",
            weight_mem[1]
        );

        $display(
            "weight_mem[2] = %0d",
            weight_mem[2]
        );

        $display(
            "bias_mem[0]   = %0d",
            bias_mem[0]
        );

        $display(
            "bias_mem[1]   = %0d",
            bias_mem[1]
        );

        $display(
            "bias_mem[2]   = %0d",
            bias_mem[2]
        );

        $display("");

        $display("==============================================");
        $display("      MEMORY LOADING COMPLETE");
        $display("==============================================");
        $display("");

    end


    // ============================================================
    // MAIN LAYER-1 PROCESS
    // ============================================================

    always @(posedge clk) begin

        // ========================================================
        // RESET
        // ========================================================

        if (rst) begin

            busy <= 1'b0;

            done <= 1'b0;

            input_idx <= 0;

            output_data <= 128'd0;


            for (
                n = 0;
                n < NEURONS;
                n = n + 1
            ) begin

                accum[n] <= 32'sd0;

            end

        end


        // ========================================================
        // NORMAL OPERATION
        // ========================================================

        else begin

            // done is a one-clock pulse

            done <= 1'b0;


            // ====================================================
            // START
            // ====================================================

            if (start && !busy) begin

                busy <= 1'b1;

                input_idx <= 0;

                output_data <= 128'd0;


                for (
                    n = 0;
                    n < NEURONS;
                    n = n + 1
                ) begin

                    accum[n] <= 32'sd0;

                end

            end


            // ====================================================
            // MAC PROCESSING
            // ====================================================

            else if (busy) begin


                // ------------------------------------------------
                // Process all 16 neurons
                // ------------------------------------------------

                for (
                    n = 0;
                    n < NEURONS;
                    n = n + 1
                ) begin


                    // --------------------------------------------
                    // INT8 x INT8
                    // --------------------------------------------

                    product =
                        input_mem[input_idx] *
                        weight_mem[
                            input_idx * NEURONS + n
                        ];


                    // --------------------------------------------
                    // LAST INPUT
                    // --------------------------------------------

                    if (input_idx == INPUTS-1) begin


                        // ----------------------------------------
                        // IMPORTANT:
                        //
                        // Include:
                        //
                        // previous accumulator
                        // + current product
                        // + bias
                        // ----------------------------------------

                        final_acc =
                            accum[n]
                            + product
                            + bias_mem[n];


                        // Store final accumulator

                        accum[n] <= final_acc;


                        // ----------------------------------------
                        // ReLU
                        // ----------------------------------------

                        if (final_acc < 0)

                            relu_value = 32'sd0;

                        else

                            relu_value = final_acc;


                        // ----------------------------------------
                        // REQUANTIZATION
                        // ----------------------------------------

                        if (relu_value == 0) begin

                            output_data[
                                n*8 +: 8
                            ] <= 8'd0;

                        end

                        else begin


                            // 64-bit temporary avoids
                            // intermediate overflow

                            requant_temp =
                                (
                                    relu_value
                                    * REQUANT_MULT
                                )
                                + ROUND_OFFSET;


                            requant_value =
                                requant_temp
                                >>> REQUANT_SHIFT;


                            // ------------------------------------
                            // SATURATION
                            // ------------------------------------

                            if (requant_value < 0) begin

                                output_data[
                                    n*8 +: 8
                                ] <= 8'd0;

                            end

                            else if (requant_value > 127) begin

                                output_data[
                                    n*8 +: 8
                                ] <= 8'd127;

                            end

                            else begin

                                output_data[
                                    n*8 +: 8
                                ] <= requant_value[7:0];

                            end

                        end

                    end


                    // =================================================
                    // NORMAL MAC CYCLE
                    // =================================================

                    else begin

                        accum[n] <=
                            accum[n] + product;

                    end

                end


                // ====================================================
                // INPUT COUNTER
                // ====================================================

                if (input_idx == INPUTS-1) begin

                    busy <= 1'b0;

                    done <= 1'b1;

                    input_idx <= 0;

                end

                else begin

                    input_idx <= input_idx + 1;

                end

            end

        end

    end

endmodule