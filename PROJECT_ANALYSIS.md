# Vivado FPGA项目架构分析文档

> 生成时间: 2026-04-24  
> 项目路径: `f:\aza\ICCOMP\IC-COMPETITION`

---

## 一、项目概述

这是一个基于RISC-V的高性能CPU设计项目，用于"七星微"企业命题竞赛。项目实现了一个完整的五级流水线RISC-V CPU核心，并在Xilinx Artix-7 FPGA上进行验证。

### 关键信息
- **FPGA型号**: XC7A35TFGG484-2 (Xilinx Artix-7系列)
- **开发工具**: Vivado 2025.2
- **设计语言**: SystemVerilog (由Chisel生成)
- **目标性能**: CoreMark ~250次/秒 @ 100MHz
- **资源约束**: < 5K LUTs

---

## 二、硬件平台信息

### 2.1 FPGA芯片
- **型号**: XC7A35TFGG484-2
- **系列**: Artix-7
- **封装**: FGG484 (484引脚BGA)
- **速度等级**: -2
- **主要资源**:
  - 逻辑单元 (LUTs): ~33,280
  - 触发器 (FFs): ~41,600
  - Block RAM: 1.8 Mb
  - DSP Slices: 90

### 2.2 板载存储器

#### DDR3 SDRAM
- **型号**: MT41K256M16TW-107 IT:P (Micron)
- **容量**: 256Mb × 16 = 4Gb (512MB)
- **类型**: DDR3-1866 (107 = 1866 MT/s)
- **电压**: 1.5V (支持1.35V低功耗模式)
- **数据宽度**: 16位
- **配置**: 
  - 行地址: 15位
  - 列地址: 10位
  - Bank地址: 3位 (8个Bank)
- **工作频率**: 400MHz (800 MT/s)

#### QSPI Flash
- **接口类型**: Quad SPI (4线数据)
- **地址宽度**: 24位 (最大16MB寻址空间)
- **工作模式**: XIP (eXecute In Place) - 支持直接从Flash执行代码
- **引脚配置**:
  - DQ[3:0]: P22, R22, P21, R21
  - CS: T19
  - CLK: 通过STARTUP2原语的CCLK引脚
- **具体型号**: 未在约束文件中明确标注，根据引脚配置推测为标准QSPI Flash (如W25Q128或类似型号)

---

## 三、项目架构

### 3.1 顶层模块层次

```
Top (板级顶层)
├── clock_inst (时钟管理IP)
│   └── 50MHz → 100MHz, 200MHz
├── FPGATop (SoC顶层)
│   ├── Core (RISC-V CPU核心)
│   │   ├── IFU (取指单元)
│   │   │   ├── BranchPredictor (分支预测器)
│   │   │   ├── BTB (分支目标缓冲)
│   │   │   └── RAS (返回地址栈)
│   │   ├── IDU (译码单元)
│   │   ├── EXU (执行单元)
│   │   ├── LSU (访存单元)
│   │   ├── WBU (写回单元)
│   │   ├── ForwardingUnit (旁路网络)
│   │   ├── GPR (通用寄存器堆)
│   │   └── CSR (控制状态寄存器)
│   ├── ICache (指令缓存)
│   │   ├── CacheArray
│   │   ├── MSHR (未命中状态寄存器)
│   │   └── PseudoLRU (替换策略)
│   ├── CpuBusDispatcher (总线分发器)
│   ├── mig_7series_0 (DDR3控制器)
│   ├── MMIO (外设控制器)
│   │   ├── axi_uartlite_0 (UART)
│   │   ├── axi_gpio_0 (GPIO/LED)
│   │   └── axi_quad_spi_0 (QSPI Flash)
│   └── STARTUP2 (FPGA启动原语)
```

### 3.2 CPU核心架构

#### 五级流水线设计
1. **IF (取指)**: PC生成、指令预取、分支预测
2. **ID (译码)**: 指令解析、寄存器读取、控制信号生成
3. **EX (执行)**: ALU运算、地址计算、分支判断
4. **MEM (访存)**: Load/Store操作、数据缓存访问
5. **WB (写回)**: 结果写回寄存器堆

#### 性能优化特性
- **分支预测**: 两位饱和计数器 (BHT: 64项)
- **分支目标缓冲**: BTB (32项)
- **返回地址栈**: RAS (8项深度)
- **数据旁路**: 全旁路网络 (Forwarding)
- **指令缓存**: ICache (配置可调)

### 3.3 存储器映射

| 地址范围 | 设备 | 说明 |
|---------|------|------|
| 0x8000_0000 - 0x9FFF_FFFF | DDR3 SDRAM | 512MB主内存 |
| 0x3000_0000 - 0x3FFF_FFFF | QSPI Flash (XIP) | 16MB代码存储 |
| 0x1000_0000 - 0x1000_0FFF | UART | 串口寄存器 |
| 0x1000_1000 - 0x1000_1FFF | GPIO | LED控制 |
| 0x1000_2000 - 0x1000_2FFF | QSPI控制器 | Flash配置寄存器 |

---

## 四、IP核配置详情

### 4.1 MIG 7系列 DDR3控制器 (mig_7series_0)

**版本**: 4.2  
**配置文件**: `SOC.srcs/sources_1/ip/mig_7series_0/mig_a.prj`

| 参数 | 值 |
|------|-----|
| 目标器件 | xc7a35t-fgg484/-2 |
| 内存器件 | MT41K256M16XX-107 |
| 时钟周期 | 2500 ps (400MHz) |
| 输入时钟 | 200MHz |
| PHY比率 | 4:1 |
| 数据宽度 | 16位 |
| 接口类型 | AXI4 |
| AXI地址宽度 | 29位 |
| AXI数据宽度 | 128位 |
| AXI ID宽度 | 4位 |
| ECC | 禁用 |
| 低功耗模式 | 启用 |
| 仲裁算法 | RD_PRI_REG (读优先) |

**时序参数**:
- tRCD: 13.91 ns
- tRP: 13.91 ns
- tRAS: 34 ns
- tRFC: 260 ns
- tREFI: 7.8 μs

### 4.2 AXI Quad SPI (axi_quad_spi_0)

**版本**: 3.2  
**模式**: Standard SPI / Dual / Quad

| 参数 | 值 |
|------|-----|
| 接口类型 | AXI4-Lite |
| SPI模式 | Quad (4线) |
| 地址宽度 | 24位 |
| FIFO深度 | 16 |
| 时钟模式 | Mode 0 (CPOL=0, CPHA=0) |
| XIP模式 | 启用 |
| STARTUP2使用 | 启用 (CCLK路由) |

**支持的Flash命令**:
- 快速读取 (0x0B)
- Quad输出快速读取 (0x6B)
- Quad I/O快速读取 (0xEB)

### 4.3 AXI UART Lite (axi_uartlite_0)

**版本**: 2.0

| 参数 | 值 |
|------|-----|
| 波特率 | 115200 bps |
| 数据位 | 8 |
| 停止位 | 1 |
| 奇偶校验 | 无 |
| FIFO深度 | 16 (TX/RX) |

### 4.4 AXI GPIO (axi_gpio_0)

**版本**: 2.0

| 参数 | 值 |
|------|-----|
| 通道1宽度 | 32位 |
| 通道1方向 | 输出 |
| 通道2 | 未使用 |
| 中断支持 | 禁用 |

**当前使用**: 仅使用低2位驱动LED

### 4.5 时钟管理 (clock)

**版本**: 6.0 (Clocking Wizard)

| 输入 | 输出 |
|------|------|
| 50MHz (板载晶振) | 100MHz (CPU时钟) |
|  | 200MHz (DDR3参考时钟) |

**MMCM配置**:
- VCO频率: 800MHz
- 输入抖动: 0.2ns

---

## 五、引脚约束 (a7lite.xdc)

### 5.1 时钟和复位
```verilog
clock:  J19 (LVCMOS33, 50MHz)
reset:  L18 (LVCMOS33, 低电平有效)
```

### 5.2 UART
```verilog
io_rx:  U2 (LVCMOS33)
io_tx:  V2 (LVCMOS33)
```

### 5.3 LED
```verilog
io_led[0]: M18 (LVCMOS33)
io_led[1]: N18 (LVCMOS33)
```

### 5.4 QSPI Flash
```verilog
qspi_dq[0]: P22 (LVCMOS33)
qspi_dq[1]: R22 (LVCMOS33)
qspi_dq[2]: P21 (LVCMOS33)
qspi_dq[3]: R21 (LVCMOS33)
qspi_cs:    T19 (LVCMOS33)
qspi_clk:   CCLK (通过STARTUP2)
```

### 5.5 DDR3 (部分关键引脚)
```verilog
ddr3_ck_p[0]:  P5 (DIFF_SSTL15)
ddr3_ck_n[0]:  P4 (DIFF_SSTL15)
ddr3_reset_n:  F4 (LVCMOS15)
ddr3_dq[0:15]: 多个引脚 (SSTL15, UNTUNED_SPLIT_50)
ddr3_dqs_p[0]: E1 (DIFF_SSTL15)
ddr3_dqs_n[0]: D1 (DIFF_SSTL15)
```

---

## 六、文件结构

### 6.1 源文件
```
SOC.srcs/sources_1/
├── Top.sv                    # 板级顶层 (532KB, 7457行)
├── ip/
│   ├── mig_7series_0/       # DDR3控制器IP
│   ├── axi_quad_spi_0/      # QSPI控制器IP
│   ├── axi_uartlite_0/      # UART IP
│   ├── axi_gpio_0/          # GPIO IP
│   └── clock/               # 时钟管理IP
└── mig_a.prj                # MIG配置文件
```

### 6.2 约束文件
```
SOC.srcs/constrs_1/
├── a7lite.xdc               # 板级引脚约束
└── mig_ddr3.xdc             # DDR3时序约束
```

### 6.3 生成文件
```
SOC.gen/sources_1/ip/        # IP核生成的Verilog/VHDL
SOC.runs/                    # 综合和实现运行目录
SOC.sim/                     # 仿真文件
```

---

## 七、关键设计特点

### 7.1 CPU核心
- **指令集**: RV32I (RISC-V基础整数指令集)
- **流水线**: 5级流水线，支持数据旁路
- **分支预测**: 两位饱和计数器 + BTB + RAS
- **缓存**: 指令缓存 (ICache)，支持AXI4接口
- **寄存器**: 32个通用寄存器 (x0-x31)

### 7.2 存储系统
- **主内存**: 512MB DDR3，通过MIG控制器访问
- **启动存储**: QSPI Flash，支持XIP模式
- **缓存策略**: 伪LRU替换算法

### 7.3 总线架构
- **CPU侧**: AXI4 (128位数据宽度)
- **外设侧**: AXI4-Lite (32位数据宽度)
- **仲裁**: 读优先仲裁算法

### 7.4 外设接口
- **调试**: UART (115200 bps)
- **指示**: 2个LED
- **存储**: QSPI Flash (XIP模式)

---

## 八、性能指标

### 8.1 目标性能
- **主频**: 100MHz (最低要求50MHz)
- **CoreMark**: ~250次/秒 @ 100MHz
- **资源占用**: < 5K LUTs

### 8.2 流水线性能
- **分支预测准确率**: 取决于BHT和BTB配置
- **流水线停顿**: 通过旁路网络最小化
- **IPC (每周期指令数)**: 接近1.0 (理想情况)

---

## 九、开发和调试

### 9.1 仿真环境
- **工具**: Vivado XSim
- **测试集**: RISC-V官方测试集 (riscv-tests)
- **自定义测试**: 矩阵乘法、排序算法等

### 9.2 FPGA调试
- **逻辑分析**: ILA (Integrated Logic Analyzer)
- **串口调试**: UART输出
- **LED指示**: 状态显示

### 9.3 编译工具链
- **交叉编译器**: riscv-gcc
- **目标架构**: riscv32-unknown-elf
- **链接脚本**: 适配DDR3和Flash地址映射

---

## 十、项目来源和背景

### 10.1 竞赛信息
- **命题企业**: 七星微
- **赛题名称**: 基于RISC-V的高性能CPU设计及FPGA验证
- **参赛组别**: A组、B组
- **项目周期**: 8个月

### 10.2 设计要求
1. 实现RV32I/RV64I指令集
2. 五级流水线架构
3. 至少2种性能优化技术
4. FPGA原型验证
5. CoreMark基准测试

### 10.3 评分标准
- 文档和代码完整性: 50分
- 程序开发和演示: 30分
- 答辩表现: 15分
- 团队协作: 5分

---

## 十一、注意事项

### 11.1 设计约束
- **禁止**: 直接复用开源RISC-V CPU核心代码
- **允许**: 参考开源项目设计思路并差异化改进
- **要求**: 代码注释率 ≥ 30%

### 11.2 时序收敛
- DDR3接口时序要求严格
- 旁路网络可能成为关键路径
- 需要优化寄存器重定时

### 11.3 资源优化
- 目标资源 < 5K LUTs
- 需要平衡性能和面积
- Cache大小可调

---

## 十二、参考资料

### 12.1 FPGA和IP核
- Xilinx 7 Series FPGAs Data Sheet (DS180)
- MIG 7 Series User Guide (UG586)
- AXI Reference Guide (UG1037)

### 12.2 存储器
- Micron MT41K256M16 Datasheet
- DDR3 SDRAM Specification (JESD79-3)

### 12.3 RISC-V
- RISC-V Unprivileged ISA Specification
- RISC-V Privileged ISA Specification

---

## 附录：快速查询表

### A.1 关键型号
| 组件 | 型号 |
|------|------|
| FPGA | XC7A35TFGG484-2 |
| DDR3 | MT41K256M16TW-107 IT:P |
| Flash | QSPI (型号未明确标注) |

### A.2 关键频率
| 时钟域 | 频率 |
|--------|------|
| 板载晶振 | 50 MHz |
| CPU时钟 | 100 MHz |
| DDR3时钟 | 400 MHz (800 MT/s) |
| DDR3参考时钟 | 200 MHz |

### A.3 关键地址
| 外设 | 基地址 |
|------|--------|
| DDR3 | 0x8000_0000 |
| QSPI Flash | 0x3000_0000 |
| UART | 0x1000_0000 |
| GPIO | 0x1000_1000 |

---

**文档结束**
