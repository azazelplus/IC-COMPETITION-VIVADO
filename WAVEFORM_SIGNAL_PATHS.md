# 波形信号路径参考

本文档提供Vivado仿真波形中关键信号的正确层次路径。

## 模块层次结构

```
tb_top (testbench)
└── dut (FPGATop实例)
    └── core (Core模块实例)
        ├── pcReg (PCR模块 - PC寄存器)
        ├── gpr (GPR模块 - 通用寄存器)
        ├── ifu (IFU模块 - 取指单元)
        ├── idu (IDU模块 - 译码单元)
        ├── exu (EXU模块 - 执行单元)
        ├── lsu (LSU模块 - 访存单元)
        └── wbu (WBU模块 - 写回单元)
```

## 关键信号路径

### 1. PC寄存器
- **路径**: `tb_top/dut/core/pcReg/pcReg`
- **类型**: `reg [31:0]`
- **说明**: 当前程序计数器值
- **初始值**: 应为 `0x30000000` (Flash起始地址)

### 2. 通用寄存器 (x0-x31)
GPR模块使用独立的寄存器变量，而不是数组：

- **x0**: `tb_top/dut/core/gpr/regs_0` (硬连线为0)
- **x1**: `tb_top/dut/core/gpr/regs_1`
- **x2**: `tb_top/dut/core/gpr/regs_2`
- **x3**: `tb_top/dut/core/gpr/regs_3`
- **x4**: `tb_top/dut/core/gpr/regs_4`
- **x5**: `tb_top/dut/core/gpr/regs_5`
- ...
- **x31**: `tb_top/dut/core/gpr/regs_31`

**类型**: 每个都是 `reg [31:0]`

### 3. 取指单元 (IFU)
- **PC输入**: `tb_top/dut/core/ifu/io_pcIn_bits_pc`
- **指令输出**: `tb_top/dut/core/ifu/io_instOut_bits_inst`
- **ICache请求**: `tb_top/dut/core/ifu/io_ifReq_*`
- **ICache响应**: `tb_top/dut/core/ifu/io_ifResp_*`

### 4. AXI总线信号 (ICache到Flash控制器)
需要找到ICache模块的AXI主接口信号：

- **读地址通道**:
  - `tb_top/dut/core/icache/io_axi_ar_valid`
  - `tb_top/dut/core/icache/io_axi_ar_ready`
  - `tb_top/dut/core/icache/io_axi_ar_bits_addr`
  
- **读数据通道**:
  - `tb_top/dut/core/icache/io_axi_r_valid`
  - `tb_top/dut/core/icache/io_axi_r_ready`
  - `tb_top/dut/core/icache/io_axi_r_bits_data`
  - `tb_top/dut/core/icache/io_axi_r_bits_resp`

### 5. QSPI物理层信号
- **时钟**: `tb_top/io_qspi_clk`
- **片选**: `tb_top/io_qspi_cs`
- **数据线**: `tb_top/io_qspi_dq[3:0]`

### 6. Flash模型内部信号
- **内存数组**: `tb_top/u_spi_flash/ram` (VHDL数组)
- **SPI状态机**: `tb_top/u_spi_flash/state`
- **地址寄存器**: `tb_top/u_spi_flash/addr_reg`

## 调试检查清单

### 阶段1: PC初始化
- [ ] 检查 `pcReg` 是否正确初始化为 `0x30000000`
- [ ] 检查复位信号是否正确释放

### 阶段2: 取指请求
- [ ] 检查IFU是否向ICache发出请求 (`io_ifReq_valid`)
- [ ] 检查ICache是否向AXI总线发出读请求 (`io_axi_ar_valid`)
- [ ] 检查AXI地址是否正确 (`io_axi_ar_bits_addr = 0x30000000`)

### 阶段3: Flash读取
- [ ] 检查QSPI片选是否拉低 (`io_qspi_cs = 0`)
- [ ] 检查QSPI时钟是否翻转 (`io_qspi_clk`)
- [ ] 检查Flash模型是否接收到读命令
- [ ] 检查Flash模型是否返回数据

### 阶段4: 数据返回
- [ ] 检查AXI读数据通道握手 (`io_axi_r_valid & io_axi_r_ready`)
- [ ] 检查返回的指令数据 (`io_axi_r_bits_data`)
- [ ] 检查ICache是否将数据返回给IFU (`io_ifResp_valid`)

### 阶段5: 指令执行
- [ ] 检查译码单元是否正确解析指令
- [ ] 检查执行单元是否执行运算
- [ ] 检查写回单元是否更新寄存器
- [ ] 检查通用寄存器值是否符合预期

## 测试程序预期结果

根据 `test_flash.mem` 中的程序：

```assembly
li x1, 0xAAAA5555    # x1 = 0xAAAA5555
li x2, 0x12345678    # x2 = 0x12345678
add x3, x1, x2       # x3 = 0xBCDEACCD
sub x4, x3, x1       # x4 = 0x12345678
addi x5, x2, 1       # x5 = 0x12345679
j loop               # 跳转到loop标签
```

**预期寄存器值**:
- `regs_1` = `0xAAAA5555`
- `regs_2` = `0x12345678`
- `regs_3` = `0xBCDEACCD`
- `regs_4` = `0x12345678`
- `regs_5` = `0x12345679`

## 在Vivado中添加信号到波形

1. 打开波形窗口
2. 在Scope窗口中导航到对应的模块层次
3. 在Objects窗口中找到信号
4. 右键选择"Add to Wave Window"
5. 或直接在TCL Console中使用命令：
   ```tcl
   add_wave /tb_top/dut/core/pcReg/pcReg
   add_wave /tb_top/dut/core/gpr/regs_1
   add_wave /tb_top/dut/core/gpr/regs_2
   add_wave /tb_top/dut/core/gpr/regs_3
   add_wave /tb_top/dut/core/gpr/regs_4
   add_wave /tb_top/dut/core/gpr/regs_5
   ```

## 常见问题

### Q: 为什么寄存器值显示为 xxx？
A: 可能原因：
1. 寄存器尚未被写入（正常情况）
2. 指令未能从Flash正确读取
3. 流水线被阻塞，写回阶段未执行

### Q: PC停在某个地址不动？
A: 可能原因：
1. ICache未能返回指令数据
2. Flash控制器未响应AXI请求
3. QSPI物理层通信失败
4. Flash模型未正确初始化

### Q: 如何确认Flash是否正确初始化？
A: 在仿真开始时检查：
```tcl
examine /tb_top/u_spi_flash/ram(0)
examine /tb_top/u_spi_flash/ram(1)
examine /tb_top/u_spi_flash/ram(2)
examine /tb_top/u_spi_flash/ram(3)
```
应该看到test_flash.mem中的数据。
