# SPI Flash 仿真模型集成指南

## 已完成的工作

✅ 已修改 `tb_top.sv`，集成了 SPI Flash 仿真模型
✅ 实现了正确的三态逻辑处理（io0~io3 的 _i/_o/_t 信号）
✅ 使用官方示例的参数配置（C_FIFO_DEPTH=16, C_SPI_MODE=2, C_ADDR_WIDTH=24, C_DATA_WIDTH=8）

## 需要完成的步骤

### 1. 添加 VHDL 源文件到仿真

在 Vivado 中：

1. 右键点击 **Simulation Sources** → **Add Sources**
2. 选择 **Add or create simulation sources**
3. 添加以下两个文件：
   ```
   f:/aza/IC-COMPETITION/IP_Example_Design/axi_quad_spi_0_ex/imports/memory.vhd
   f:/aza/IC-COMPETITION/IP_Example_Design/axi_quad_spi_0_ex/imports/axi_quad_spi_0_exdes_tb.vhd (可选，仅供参考)
   ```
4. 确保 `memory.vhd` 被添加到 **sim_1** fileset

### 2. 修改 FPGATop 模块，导出 QSPI 时钟信号

当前 `tb_top.sv` 中有一行：
```systemverilog
wire io_qspi_clk;  // TODO: Connect this to your QSPI clock output
```

你需要：

**方案 A：从 FPGATop 导出 QSPI 时钟**
修改你的 `FPGATop` 模块，添加输出端口：
```systemverilog
module FPGATop(
    // ... 现有端口 ...
    output wire io_qspi_clk,  // 新增：QSPI 时钟输出
    // ...
);
```

然后在 FPGATop 内部连接到 axi_quad_spi IP 的时钟输出（通常是 `cfgclk` 或 `ext_spi_clk`）。

**方案 B：使用系统时钟（临时方案）**
如果暂时无法导出 QSPI 时钟，可以在 `tb_top.sv` 中临时使用系统时钟：
```systemverilog
// 临时方案：使用系统时钟代替 QSPI 时钟
assign io_qspi_clk = clock;
```

然后修改 FPGATop 实例化，删除 `io_qspi_clk` 连接。

### 3. 更新 FPGATop 实例化

在 `tb_top.sv` 第 29 行，更新 FPGATop 实例化：

```systemverilog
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
    .io_qspi_clk   (io_qspi_clk)  // 如果使用方案A，添加这一行
);
```

### 4. 加载程序到 Flash 模型

在 `tb_top.sv` 第 133-145 行有注释说明如何初始化 Flash 内存。

**步骤：**

1. 生成你的 RISC-V 程序的 `.mem` 文件（hex 格式）
2. 查看 `memory.vhd` 源码，找到内部存储数组的名称（通常是 `memory_array`）
3. 在 `tb_top.sv` 中取消注释并修改：

```systemverilog
initial begin
    $readmemh("path/to/your/riscv_program.mem", u_spi_flash.memory_array);
    $display("[FLASH] Loaded RISC-V program from riscv_program.mem");
end
```

**注意：** 如果 VHDL 内部数组名称不同，需要调整层次路径。可以通过查看 `memory.vhd` 的 architecture 部分确认。

### 5. 验证连接

运行仿真前检查：

- [ ] `memory.vhd` 已添加到 sim_1 fileset
- [ ] `io_qspi_clk` 信号已正确连接
- [ ] `io_qspi_cs` 和 `io_qspi_dq[3:0]` 已连接到 FPGATop
- [ ] Flash 初始化代码已配置（如果需要加载程序）

## 三态逻辑说明

Flash 模型的 IO 接口使用三信号模式：
- `ioX_i`: 输入信号（从总线读取）
- `ioX_o`: 输出信号（驱动总线）
- `ioX_t`: 三态控制（0=输出使能，1=高阻态）

`tb_top.sv` 中的逻辑正确处理了这种接口：
```systemverilog
// 当 t=0 时驱动总线，否则高阻态
assign io_qspi_dq[0] = (mem_io0_t == 1'b0) ? mem_io0_o : 1'bz;
// 总是从总线读取
assign mem_io0_i = io_qspi_dq[0];
```

## 参数说明

| 参数 | 值 | 说明 |
|------|-----|------|
| C_FIFO_DEPTH | 16 | FIFO 深度，匹配官方示例 |
| C_SPI_MODE | 2 | 模式 2 = Quad SPI（4线数据） |
| C_ADDR_WIDTH | 24 | 24位地址（16MB 寻址空间） |
| C_DATA_WIDTH | 8 | 8位数据宽度 |

## 故障排查

### 问题：仿真时 Flash 无响应
- 检查 `io_qspi_clk` 是否有时钟信号
- 检查 `io_qspi_cs` 是否正确拉低（active-low）
- 使用波形查看器检查 QSPI 总线时序

### 问题：编译错误 "Unknown module type: memory"
- 确认 `memory.vhd` 已添加到仿真源
- 检查 Vivado 是否支持混合语言仿真（VHDL + SystemVerilog）

### 问题：$readmemh 失败
- 检查 `.mem` 文件路径是否正确
- 检查 VHDL 内部数组的层次路径
- 确认 `.mem` 文件格式正确（hex，每行一个字节）

## 下一步

完成上述步骤后，你的仿真环境将包含一个功能完整的 QSPI Flash 模型，可以：
1. 响应 SPI 读写命令
2. 支持 Quad SPI 模式
3. 从 `.mem` 文件加载程序代码
4. 模拟真实 Flash 的时序行为

祝调试顺利！
