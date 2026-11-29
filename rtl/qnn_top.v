`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
// Project      : INT8 QNN Accelerator
// Module       : qnn_top
//
// Complete QNN:
//
//      784 INT8 input
//             |
//             v
//       +-------------+
//       |  QNN LAYER 1|
//       |   784 -> 16 |
//       +-------------+
//             |
//          16 INT8
//             |
//             v
//       +-------------+
//       | QNN LAYER 2 |
//       |    16 -> 10 |
//       +-------------+
//             |
//          10 INT32
//             |
//             v
//          ARGMAX
//             |
//       prediction 0-9
//
//////////////////////////////////////////////////////////////////////////////////

module qnn_top (

    input  wire clk,
    input  wire rst,
    input  wire start,

    // External input write interface
    input  wire [9:0] ext_input_addr,
    input  wire signed [7:0] ext_input_data,
    input  wire ext_input_we,

    // Overall accelerator status
    output wire busy,
    output wire done,

    // Layer-1 output: 16 x INT8 = 128 bits
    output wire signed [127:0] layer1_output,

    // Layer-2 output: 10 x INT32 = 320 bits
    output wire signed [319:0] logits,

    // Final MNIST prediction: 0-9
    output wire [3:0] prediction

);

    // ----------------------------------------------------------------
    // Internal Layer-1 control
    // ----------------------------------------------------------------

    wire layer1_busy;
    wire layer1_done;

    // ----------------------------------------------------------------
    // Internal Layer-2 control
    // ----------------------------------------------------------------

    wire layer2_busy;
    wire layer2_done;

    // ----------------------------------------------------------------
    // Layer 2 start
    //
    // Layer 2 begins automatically when Layer 1 finishes.
    // ----------------------------------------------------------------

    wire layer2_start;

    assign layer2_start = layer1_done;

    // ----------------------------------------------------------------
    // Overall accelerator status
    // ----------------------------------------------------------------

    assign busy = layer1_busy | layer2_busy;

    assign done = layer2_done;


    // =================================================================
    // LAYER 1
    // =================================================================
    //
    // 784 inputs
    // 784 x 16 INT8 weights
    // 16 INT32 biases
    //
    // Output:
    // 16 INT8 ReLU activations
    //
    // =================================================================

    qnn_layer1 #(
        .INPUTS  (784),
        .NEURONS (16)
    ) u_layer1 (

        .clk         (clk),
        .rst         (rst),

        .start       (start),

        .ext_addr    (ext_input_addr),
        .ext_data    (ext_input_data),
        .ext_we      (ext_input_we),

        .busy        (layer1_busy),
        .done        (layer1_done),

        .output_data (layer1_output)

    );


    // =================================================================
    // LAYER 2
    // =================================================================
    //
    // Input:
    // 16 INT8 activations
    //
    // Weights:
    // 16 x 10 INT8
    //
    // Bias:
    // 10 INT32
    //
    // Output:
    // 10 INT32 logits
    //
    // Prediction:
    // argmax(logits)
    //
    // =================================================================

    qnn_layer2 #(
        .INPUTS  (16),
        .NEURONS (10)
    ) u_layer2 (

        .clk         (clk),
        .rst         (rst),

        .start       (layer2_start),

        .input_data  (layer1_output),

        .busy        (layer2_busy),
        .done        (layer2_done),

        .output_accumulators (logits),
        .prediction  (prediction)

    );

endmodule