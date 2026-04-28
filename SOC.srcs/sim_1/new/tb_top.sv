`timescale 1ns / 1ps


module tb_top;
    logic        clock;
    logic        reset;
    logic        io_uart_rx;
    wire         io_uart_tx;
    wire [1:0]   io_led_out;

    tri [3:0]    io_qspi_dq;
    wire         io_qspi_cs;
    wire         io_qspi_clk;  // QSPI clock from FPGATop

    wire [14:0]  io_ddr3_addr;
    wire [2:0]   io_ddr3_ba;
    wire         io_ddr3_cas_n;
    wire         io_ddr3_ck_n;
    wire         io_ddr3_ck_p;
    wire         io_ddr3_cke;
    wire         io_ddr3_ras_n;
    wire         io_ddr3_reset_n;
    wire         io_ddr3_we_n;
    tri [15:0]   io_ddr3_dq;
    tri [1:0]    io_ddr3_dqs_n;
    tri [1:0]    io_ddr3_dqs_p;
    wire [1:0]   io_ddr3_dm;
    wire         io_ddr3_odt;

    FPGATop dut (
        .clock         (clock),
        .reset         (reset),
        .io_led_out    (io_led_out),
        .io_ddr3_addr  (io_ddr3_addr),
        .io_ddr3_ba    (io_ddr3_ba),
        .io_ddr3_cas_n (io_ddr3_cas_n),
        .io_ddr3_ck_n  (io_ddr3_ck_n),
        .io_ddr3_ck_p  (io_ddr3_ck_p),
        .io_ddr3_cke   (io_ddr3_cke),
        .io_ddr3_ras_n (io_ddr3_ras_n),
        .io_ddr3_reset_n(io_ddr3_reset_n),
        .io_ddr3_we_n  (io_ddr3_we_n),
        .io_ddr3_dq    (io_ddr3_dq),
        .io_ddr3_dqs_n (io_ddr3_dqs_n),
        .io_ddr3_dqs_p (io_ddr3_dqs_p),
        .io_ddr3_dm    (io_ddr3_dm),
        .io_ddr3_odt   (io_ddr3_odt),
        .io_uart_tx    (io_uart_tx),
        .io_uart_rx    (io_uart_rx),
        .io_qspi_dq    (io_qspi_dq),
        .io_qspi_cs    (io_qspi_cs),
        .io_qspi_clk   (io_qspi_clk)  // Connect QSPI clock
    );

    initial begin
        clock = 1'b0;
        forever #5 clock = ~clock;
    end

    initial begin
        reset = 1'b1;
        io_uart_rx = 1'b1;

        repeat (40) @(posedge clock);
        reset = 1'b0;

        repeat (4000) @(posedge clock);
        $display("[TB] done t=%0t, led=%b, uart_tx=%b, qspi_cs=%b", $time, io_led_out, io_uart_tx, io_qspi_cs);
        $finish;
    end

    always @(posedge clock) begin
        if (!reset) begin
            if ((^io_led_out) !== 1'bx) begin
                // keep simulation active; this just gives periodic visibility
                if (($time % 500) == 0) begin
                    $display("[TB] t=%0t led=%b ddr3_reset_n=%b", $time, io_led_out, io_ddr3_reset_n);
                end
            end
        end
    end

    // -------------------- SPI Flash Simulation Model --------------------
    // Instantiate VHDL memory model from Xilinx IP example design
    // with proper tri-state logic handling for bidirectional QSPI bus

    // Internal signals for memory model tri-state interface
    logic mem_io0_i, mem_io0_o, mem_io0_t;
    logic mem_io1_i, mem_io1_o, mem_io1_t;
    logic mem_io2_i, mem_io2_o, mem_io2_t;
    logic mem_io3_i, mem_io3_o, mem_io3_t;

    // Tri-state logic: drive bus when output enable (t=0), else high-Z
    assign io_qspi_dq[0] = (mem_io0_t == 1'b0) ? mem_io0_o : 1'bz;
    assign io_qspi_dq[1] = (mem_io1_t == 1'b0) ? mem_io1_o : 1'bz;
    assign io_qspi_dq[2] = (mem_io2_t == 1'b0) ? mem_io2_o : 1'bz;
    assign io_qspi_dq[3] = (mem_io3_t == 1'b0) ? mem_io3_o : 1'bz;

    // Read back from bidirectional bus to memory model inputs
    assign mem_io0_i = io_qspi_dq[0];
    assign mem_io1_i = io_qspi_dq[1];
    assign mem_io2_i = io_qspi_dq[2];
    assign mem_io3_i = io_qspi_dq[3];

    // Instantiate VHDL memory model (Quad SPI Flash simulation)
    memory #(
        .C_FIFO_DEPTH(16),      // Match official example design
        .C_SPI_MODE(2),         // Mode 2 = Quad SPI
        .C_ADDR_WIDTH(24),      // 24-bit address (16MB addressable)
        .C_DATA_WIDTH(8),       // 8-bit data width
        .INIT_FILE("f:/aza/IC-COMPETITION/test_flash.mem")  // Initialize from file
    ) u_spi_flash (
        .MODEL_CLK   (clock),       // System clock for model timing
        .MODEL_RESET (~reset),      // Active-high reset (invert tb reset)
        .Core_Clk    (io_qspi_clk), // SPI clock from QSPI controller
        .Chip_Selectn(io_qspi_cs),  // SPI chip select (active-low)

        // Tri-state IO interface (split into _i, _o, _t signals)
        .io0_i(mem_io0_i), .io0_o(mem_io0_o), .io0_t(mem_io0_t),
        .io1_i(mem_io1_i), .io1_o(mem_io1_o), .io1_t(mem_io1_t),
        .io2_i(mem_io2_i), .io2_o(mem_io2_o), .io2_t(mem_io2_t),
        .io3_i(mem_io3_i), .io3_o(mem_io3_o), .io3_t(mem_io3_t)
    );

    // ===== Flash Memory Initialization =====
    // Memory is initialized via INIT_FILE parameter above
    // The test program is loaded from test_flash.mem at elaboration time

endmodule

// -------------------- Mock IPs for pure RTL simulation --------------------

module mock_clock(
    output wire clk_out1,
    input  wire resetn,
    output wire locked,
    input  wire clk_in1
);
    assign clk_out1 = clk_in1;
    assign locked = resetn;
endmodule

module mock_mig_7series_0(
    inout  wire [15:0] ddr3_dq,
    inout  wire [1:0]  ddr3_dqs_n,
    inout  wire [1:0]  ddr3_dqs_p,
    output wire [14:0] ddr3_addr,
    output wire [2:0]  ddr3_ba,
    output wire        ddr3_ras_n,
    output wire        ddr3_cas_n,
    output wire        ddr3_we_n,
    output wire        ddr3_reset_n,
    output wire [0:0]  ddr3_ck_p,
    output wire [0:0]  ddr3_ck_n,
    output wire [0:0]  ddr3_cke,
    output wire [1:0]  ddr3_dm,
    output wire [0:0]  ddr3_odt,
    input  wire        sys_clk_i,
    output wire        ui_clk,
    output wire        ui_clk_sync_rst,
    output wire        mmcm_locked,
    input  wire        aresetn,
    input  wire        app_sr_req,
    input  wire        app_ref_req,
    input  wire        app_zq_req,
    output wire        app_sr_active,
    output wire        app_ref_ack,
    output wire        app_zq_ack,
    input  wire [3:0]  s_axi_awid,
    input  wire [28:0] s_axi_awaddr,
    input  wire [7:0]  s_axi_awlen,
    input  wire [2:0]  s_axi_awsize,
    input  wire [1:0]  s_axi_awburst,
    input  wire [0:0]  s_axi_awlock,
    input  wire [3:0]  s_axi_awcache,
    input  wire [2:0]  s_axi_awprot,
    input  wire [3:0]  s_axi_awqos,
    input  wire        s_axi_awvalid,
    output wire        s_axi_awready,
    input  wire [127:0] s_axi_wdata,
    input  wire [15:0]  s_axi_wstrb,
    input  wire         s_axi_wlast,
    input  wire         s_axi_wvalid,
    output wire         s_axi_wready,
    input  wire         s_axi_bready,
    output wire [3:0]   s_axi_bid,
    output wire [1:0]   s_axi_bresp,
    output wire         s_axi_bvalid,
    input  wire [3:0]   s_axi_arid,
    input  wire [28:0]  s_axi_araddr,
    input  wire [7:0]   s_axi_arlen,
    input  wire [2:0]   s_axi_arsize,
    input  wire [1:0]   s_axi_arburst,
    input  wire [0:0]   s_axi_arlock,
    input  wire [3:0]   s_axi_arcache,
    input  wire [2:0]   s_axi_arprot,
    input  wire [3:0]   s_axi_arqos,
    input  wire         s_axi_arvalid,
    output wire         s_axi_arready,
    input  wire         s_axi_rready,
    output wire [3:0]   s_axi_rid,
    output wire [127:0] s_axi_rdata,
    output wire [1:0]   s_axi_rresp,
    output wire         s_axi_rlast,
    output wire         s_axi_rvalid,
    output wire         init_calib_complete,
    output wire [11:0]  device_temp,
    input  wire         sys_rst
);
    assign ddr3_addr = 15'd0;
    assign ddr3_ba = 3'd0;
    assign ddr3_ras_n = 1'b1;
    assign ddr3_cas_n = 1'b1;
    assign ddr3_we_n = 1'b1;
    assign ddr3_reset_n = 1'b1;
    assign ddr3_ck_p = 1'b0;
    assign ddr3_ck_n = 1'b1;
    assign ddr3_cke = 1'b1;
    assign ddr3_dm = 2'b00;
    assign ddr3_odt = 1'b0;
    assign ui_clk = sys_clk_i;
    assign ui_clk_sync_rst = ~aresetn;
    assign mmcm_locked = aresetn;
    assign app_sr_active = 1'b0;
    assign app_ref_ack = 1'b0;
    assign app_zq_ack = 1'b0;
    assign s_axi_awready = 1'b1;
    assign s_axi_wready = 1'b1;
    assign s_axi_bid = s_axi_awid;
    assign s_axi_bresp = 2'b00;
    assign s_axi_bvalid = s_axi_wvalid;
    assign s_axi_arready = 1'b1;
    assign s_axi_rid = s_axi_arid;
    assign s_axi_rdata = {99'd0, s_axi_araddr};
    assign s_axi_rresp = 2'b00;
    assign s_axi_rlast = 1'b1;
    assign s_axi_rvalid = s_axi_arvalid;
    assign init_calib_complete = 1'b1;
    assign device_temp = 12'h123;
endmodule

module mock_axi_uartlite_0(
    input  wire       s_axi_aclk,
    input  wire       s_axi_aresetn,
    input  wire [3:0] s_axi_awaddr,
    input  wire       s_axi_awvalid,
    output wire       s_axi_awready,
    input  wire [31:0] s_axi_wdata,
    input  wire [3:0]  s_axi_wstrb,
    input  wire        s_axi_wvalid,
    output wire        s_axi_wready,
    output wire [1:0]  s_axi_bresp,
    output wire        s_axi_bvalid,
    input  wire        s_axi_bready,
    input  wire [3:0]  s_axi_araddr,
    input  wire        s_axi_arvalid,
    output wire        s_axi_arready,
    output wire [31:0] s_axi_rdata,
    output wire [1:0]  s_axi_rresp,
    output wire        s_axi_rvalid,
    input  wire        s_axi_rready,
    input  wire        rx,
    output wire        tx,
    output wire        interrupt
);
    assign s_axi_awready = 1'b1;
    assign s_axi_wready = 1'b1;
    assign s_axi_bresp = 2'b00;
    assign s_axi_bvalid = s_axi_wvalid;
    assign s_axi_arready = 1'b1;
    assign s_axi_rdata = 32'h0000_0000;
    assign s_axi_rresp = 2'b00;
    assign s_axi_rvalid = s_axi_arvalid;
    assign tx = rx;
    assign interrupt = 1'b0;
endmodule

module mock_axi_gpio_0(
    input  wire        s_axi_aclk,
    input  wire        s_axi_aresetn,
    input  wire [8:0]  s_axi_awaddr,
    input  wire        s_axi_awvalid,
    output wire        s_axi_awready,
    input  wire [31:0] s_axi_wdata,
    input  wire [3:0]  s_axi_wstrb,
    input  wire        s_axi_wvalid,
    output wire        s_axi_wready,
    output wire [1:0]  s_axi_bresp,
    output wire        s_axi_bvalid,
    input  wire        s_axi_bready,
    input  wire [8:0]  s_axi_araddr,
    input  wire        s_axi_arvalid,
    output wire        s_axi_arready,
    output wire [31:0] s_axi_rdata,
    output wire [1:0]  s_axi_rresp,
    output wire        s_axi_rvalid,
    input  wire        s_axi_rready,
    output wire [31:0] gpio_io_o
);
    assign s_axi_awready = 1'b1;
    assign s_axi_wready = 1'b1;
    assign s_axi_bresp = 2'b00;
    assign s_axi_bvalid = s_axi_wvalid;
    assign s_axi_arready = 1'b1;
    assign s_axi_rdata = 32'hA5A5_0000;
    assign s_axi_rresp = 2'b00;
    assign s_axi_rvalid = s_axi_arvalid;
    assign gpio_io_o = 32'h0000_0003;
endmodule

module mock_axi_quad_spi_0(
    input  wire        ext_spi_clk,
    input  wire        s_axi_aclk,
    input  wire        s_axi_aresetn,
    input  wire        s_axi4_aclk,
    input  wire        s_axi4_aresetn,
    input  wire [6:0]  s_axi_awaddr,
    input  wire        s_axi_awvalid,
    output wire        s_axi_awready,
    input  wire [31:0] s_axi_wdata,
    input  wire [3:0]  s_axi_wstrb,
    input  wire        s_axi_wvalid,
    output wire        s_axi_wready,
    output wire [1:0]  s_axi_bresp,
    output wire        s_axi_bvalid,
    input  wire        s_axi_bready,
    input  wire [6:0]  s_axi_araddr,
    input  wire        s_axi_arvalid,
    output wire        s_axi_arready,
    output wire [31:0] s_axi_rdata,
    output wire [1:0]  s_axi_rresp,
    output wire        s_axi_rvalid,
    input  wire        s_axi_rready,
    input  wire [3:0]  s_axi4_awid,
    input  wire [23:0] s_axi4_awaddr,
    input  wire [7:0]  s_axi4_awlen,
    input  wire [2:0]  s_axi4_awsize,
    input  wire [1:0]  s_axi4_awburst,
    input  wire        s_axi4_awlock,
    input  wire [3:0]  s_axi4_awcache,
    input  wire [2:0]  s_axi4_awprot,
    input  wire        s_axi4_awvalid,
    output wire        s_axi4_awready,
    input  wire [31:0] s_axi4_wdata,
    input  wire [3:0]  s_axi4_wstrb,
    input  wire        s_axi4_wlast,
    input  wire        s_axi4_wvalid,
    output wire        s_axi4_wready,
    output wire [3:0]  s_axi4_bid,
    output wire [1:0]  s_axi4_bresp,
    output wire        s_axi4_bvalid,
    input  wire        s_axi4_bready,
    input  wire [3:0]  s_axi4_arid,
    input  wire [23:0] s_axi4_araddr,
    input  wire [7:0]  s_axi4_arlen,
    input  wire [2:0]  s_axi4_arsize,
    input  wire [1:0]  s_axi4_arburst,
    input  wire        s_axi4_arlock,
    input  wire [3:0]  s_axi4_arcache,
    input  wire [2:0]  s_axi4_arprot,
    input  wire        s_axi4_arvalid,
    output wire        s_axi4_arready,
    output wire [3:0]  s_axi4_rid,
    output wire [31:0] s_axi4_rdata,
    output wire [1:0]  s_axi4_rresp,
    output wire        s_axi4_rlast,
    output wire        s_axi4_rvalid,
    input  wire        s_axi4_rready,
    input  wire        io0_i,
    output wire        io0_o,
    output wire        io0_t,
    input  wire        io1_i,
    output wire        io1_o,
    output wire        io1_t,
    input  wire        io2_i,
    output wire        io2_o,
    output wire        io2_t,
    input  wire        io3_i,
    output wire        io3_o,
    output wire        io3_t,
    input  wire [0:0]  ss_i,
    output wire [0:0]  ss_o,
    output wire        ss_t,
    output wire        cfgclk,
    output wire        cfgmclk,
    output wire        eos,
    output wire        preq,
    output wire        ip2intc_irpt
);
    assign s_axi_awready = 1'b1;
    assign s_axi_wready = 1'b1;
    assign s_axi_bresp = 2'b00;
    assign s_axi_bvalid = s_axi_wvalid;
    assign s_axi_arready = 1'b1;
    assign s_axi_rdata = 32'h0000_0000;
    assign s_axi_rresp = 2'b00;
    assign s_axi_rvalid = s_axi_arvalid;
    assign s_axi4_awready = 1'b1;
    assign s_axi4_wready = 1'b1;
    assign s_axi4_bid = s_axi4_awid;
    assign s_axi4_bresp = 2'b00;
    assign s_axi4_bvalid = s_axi4_wvalid;
    assign s_axi4_arready = 1'b1;
    assign s_axi4_rid = s_axi4_arid;
    assign s_axi4_rdata = {8'd0, s_axi4_araddr};
    assign s_axi4_rresp = 2'b00;
    assign s_axi4_rlast = 1'b1;
    assign s_axi4_rvalid = s_axi4_arvalid;
    assign io0_o = 1'b1;
    assign io0_t = 1'b1;
    assign io1_o = 1'b1;
    assign io1_t = 1'b1;
    assign io2_o = 1'b1;
    assign io2_t = 1'b1;
    assign io3_o = 1'b1;
    assign io3_t = 1'b1;
    assign ss_o = 1'b1;
    assign ss_t = 1'b1;
    assign cfgclk = 1'b0;
    assign cfgmclk = 1'b0;
    assign eos = 1'b1;
    assign preq = 1'b0;
    assign ip2intc_irpt = 1'b0;
endmodule

