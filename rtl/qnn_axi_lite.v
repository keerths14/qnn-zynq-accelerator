`timescale 1ns / 1ps

module qnn_axi_lite (
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 S_AXI_ACLK CLK", X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF S_AXI, ASSOCIATED_RESET S_AXI_ARESETN, FREQ_HZ 10000000" *)
    input wire s_axi_aclk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 S_AXI_ARESETN RST", X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input wire s_axi_aresetn,

    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI AWADDR" *) input wire [15:0] s_axi_awaddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI AWPROT" *) input wire [2:0] s_axi_awprot,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI AWVALID" *) input wire s_axi_awvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI AWREADY" *) output reg s_axi_awready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI WDATA" *) input wire [31:0] s_axi_wdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI WSTRB" *) input wire [3:0] s_axi_wstrb,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI WVALID" *) input wire s_axi_wvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI WREADY" *) output reg s_axi_wready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI BRESP" *) output reg [1:0] s_axi_bresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI BVALID" *) output reg s_axi_bvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI BREADY" *) input wire s_axi_bready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI ARADDR" *) input wire [15:0] s_axi_araddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI ARPROT" *) input wire [2:0] s_axi_arprot,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI ARVALID" *) input wire s_axi_arvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI ARREADY" *) output reg s_axi_arready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI RDATA" *) output reg [31:0] s_axi_rdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI RRESP" *) output reg [1:0] s_axi_rresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI RVALID" *) output reg s_axi_rvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI RREADY" *) input wire s_axi_rready
);

    reg [15:0] awaddr_hold;
    reg [31:0] wdata_hold;
    reg [3:0] wstrb_hold;
    reg aw_pending, w_pending;
    reg [15:0] araddr_hold;
    reg start_pulse, soft_reset;
    reg done_sticky;
    wire qnn_busy, qnn_done;
    wire [3:0] prediction;
    wire qnn_reset = !s_axi_aresetn | soft_reset;

    reg [9:0] ext_input_addr_reg;
    reg signed [7:0] ext_input_data_reg;
    reg ext_input_we_reg;

    wire aw_fire = s_axi_awready && s_axi_awvalid;
    wire w_fire = s_axi_wready && s_axi_wvalid;
    wire [15:0] write_addr = aw_pending ? awaddr_hold : s_axi_awaddr;
    wire [31:0] write_data = w_pending ? wdata_hold : s_axi_wdata;
    wire [3:0] write_strb = w_pending ? wstrb_hold : s_axi_wstrb;

    qnn_top u_qnn (
        .clk(s_axi_aclk),
        .rst(qnn_reset),
        .start(start_pulse),
        .ext_input_addr(ext_input_addr_reg),
        .ext_input_data(ext_input_data_reg),
        .ext_input_we(ext_input_we_reg),
        .busy(qnn_busy),
        .done(qnn_done),
        .layer1_output(),
        .logits(),
        .prediction(prediction)
    );

    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            s_axi_awready <= 1'b0;
            s_axi_wready <= 1'b0;
            s_axi_bvalid <= 1'b0;
            s_axi_bresp <= 2'b00;
            s_axi_arready <= 1'b0;
            s_axi_rvalid <= 1'b0;
            s_axi_rdata <= 32'b0;
            s_axi_rresp <= 2'b00;
            awaddr_hold <= 16'b0;
            wdata_hold <= 32'b0;
            wstrb_hold <= 4'b0;
            aw_pending <= 1'b0;
            w_pending <= 1'b0;
            araddr_hold <= 16'b0;
            start_pulse <= 1'b0;
            soft_reset <= 1'b0;
            done_sticky <= 1'b0;
            ext_input_addr_reg <= 10'd0;
            ext_input_data_reg <= 8'sd0;
            ext_input_we_reg <= 1'b0;
        end else begin
            start_pulse <= 1'b0;
            ext_input_we_reg <= 1'b0;

            if (s_axi_bvalid && s_axi_bready) s_axi_bvalid <= 1'b0;
            if (s_axi_rvalid && s_axi_rready) s_axi_rvalid <= 1'b0;

            if (!s_axi_awready && !aw_pending && !s_axi_bvalid) s_axi_awready <= 1'b1;
            if (aw_fire) begin
                awaddr_hold <= s_axi_awaddr;
                aw_pending <= 1'b1;
                s_axi_awready <= 1'b0;
            end
            if (!s_axi_wready && !w_pending && !s_axi_bvalid) s_axi_wready <= 1'b1;
            if (w_fire) begin
                wdata_hold <= s_axi_wdata;
                wstrb_hold <= s_axi_wstrb;
                w_pending <= 1'b1;
                s_axi_wready <= 1'b0;
            end

            if ((aw_pending || aw_fire) && (w_pending || w_fire) && !s_axi_bvalid) begin
                aw_pending <= 1'b0;
                w_pending <= 1'b0;
                s_axi_bvalid <= 1'b1;
                s_axi_bresp <= 2'b00;
                if (write_addr == 16'h0000 && write_strb[0]) begin
                    if (write_data[0]) begin
                        start_pulse <= 1'b1;
                        done_sticky <= 1'b0;
                    end
                    soft_reset <= write_data[1];
                end else if (write_addr >= 16'h0400 && write_addr <= 16'h103C && !qnn_busy) begin
                    ext_input_addr_reg <= (write_addr - 16'h0400) >> 2;
                    ext_input_data_reg <= write_data[7:0];
                    ext_input_we_reg   <= 1'b1;
                end
            end

            if (qnn_done) done_sticky <= 1'b1;

            if (!s_axi_arready && !s_axi_rvalid) s_axi_arready <= 1'b1;
            if (s_axi_arready && s_axi_arvalid) begin
                araddr_hold <= s_axi_araddr;
                s_axi_arready <= 1'b0;
                s_axi_rvalid <= 1'b1;
                s_axi_rresp <= 2'b00;
                case (s_axi_araddr)
                    16'h0000: s_axi_rdata <= 32'b0;
                    16'h0004: s_axi_rdata <= {30'b0, done_sticky, qnn_busy};
                    16'h0008: s_axi_rdata <= {28'b0, prediction};
                    16'h000C: s_axi_rdata <= 32'h514E4E31;
                    default:  s_axi_rdata <= 32'b0;
                endcase
            end
        end
    end
endmodule
