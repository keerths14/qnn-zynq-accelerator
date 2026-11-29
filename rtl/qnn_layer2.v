`timescale 1ns / 1ps

module qnn_layer2 #(
    parameter INPUTS  = 16,
    parameter NEURONS = 10
)(
    input  wire clk,
    input  wire rst,
    input  wire start,

    input  wire signed [127:0] input_data,

    output reg busy,
    output reg done,

    output reg signed [319:0] output_accumulators,
    output reg [3:0] prediction
);

    // =========================================================
    // MEMORY
    // =========================================================

    reg signed [7:0] weight_mem [0:(INPUTS*NEURONS)-1];
    reg signed [31:0] bias_mem [0:NEURONS-1];

    initial begin
        $readmemh("w2.mem", weight_mem);
        $readmemh("b2.mem", bias_mem);
    end

    // =========================================================
    // COMBINATIONAL MAC
    // =========================================================

    reg signed [31:0] accum [0:NEURONS-1];

    integer i;
    integer j;

    reg signed [7:0] input_value;
    reg signed [7:0] weight_value;

    always @(*) begin

        for (j = 0; j < NEURONS; j = j + 1) begin

            accum[j] = bias_mem[j];

            for (i = 0; i < INPUTS; i = i + 1) begin

                input_value = input_data[i*8 +: 8];

                // w2.mem is stored as W2[input][neuron]
                weight_value = weight_mem[i*NEURONS + j];

                accum[j] = accum[j] +
                           (input_value * weight_value);

            end
        end
    end

    // =========================================================
    // CONTROL + OUTPUT
    // =========================================================

    reg processing;

    integer k;
    reg signed [31:0] max_value;
    reg [3:0] max_index;

    always @(posedge clk) begin

        if (rst) begin

            busy <= 1'b0;
            done <= 1'b0;
            processing <= 1'b0;
            output_accumulators <= 320'b0;
            prediction <= 4'b0;

        end else begin

            done <= 1'b0;

            if (start && !busy && !processing) begin

                busy <= 1'b1;
                processing <= 1'b1;

            end

            else if (processing) begin

                busy <= 1'b0;
                processing <= 1'b0;
                done <= 1'b1;

                max_value = accum[0];
                max_index = 4'd0;

                for (k = 0; k < NEURONS; k = k + 1) begin

                    output_accumulators[k*32 +: 32] <= accum[k];

                    if (accum[k] > max_value) begin

                        max_value = accum[k];
                        max_index = k[3:0];

                    end
                end

                prediction <= max_index;

            end
        end
    end

endmodule