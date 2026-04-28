# Vivado IP核仿真完整流程指南

本文档记录了在Vivado中集成和仿真第三方IP核（特别是SPI Flash模型）的完整流程，避免重复踩坑。

---

## 1. IP核文件准备

### 1.1 获取IP核源文件
- 从Xilinx官方示例工程或第三方获取IP核VHDL/Verilog源文件
- **关键注意**：生成Xilinx IP示例工程时，确保路径中**不包含空格**
  - ❌ 错误：`C:/Xilinx/IP Example Design/` 
  - ✅ 正确：`C:/Xilinx/IP_Example_Design/`
  - 原因：TCL脚本会将空格作为分隔符，导致路径解析失败

### 1.2 添加到Vivado工程
1. 右键点击 `Simulation Sources` → `Add Sources`
2. 选择 `Add or create simulation sources`
3. 添加IP核的 `.vhd` 或 `.v` 文件到 `sim_1` 文件集

---

## 2. 跨语言集成注意事项

### 2.1 VHDL与SystemVerilog混合仿真限制
**关键限制**：Vivado不支持从SystemVerilog跨语言写入VHDL模块内部信号

❌ **错误做法**（会导致XSIM 43-4618错误）：
```systemverilog
// 在tb_top.sv中
initial begin
    $readmemh("test_flash.mem", dut.flash_model.ram);  // 跨语言写入VHDL信号
end
```

✅ **正确做法**：在VHDL模块中添加初始化参数
```vhdl
-- 在memory.vhd中添加generic参数
entity memory is
    generic (
        INIT_FILE : string := "none"  -- 初始化文件路径
    );
    port ( ... );
end memory;

-- 在architecture中实现文件读取函数
function init_ram_from_file(filename : string) return mem_array is
    -- 使用TEXTIO读取文件并初始化内存
end function;

signal ram : mem_array := init_ram_from_file(INIT_FILE);
```

### 2.2 必需的VHDL库
确保VHDL文件包含以下库声明：
```vhdl
library ieee;
    use ieee.std_logic_1164.all;
    use ieee.std_logic_arith.all;
    use ieee.std_logic_unsigned.all;
    use ieee.numeric_std.all;
    use ieee.std_logic_textio.all;  -- 必需！用于hread函数
library std;
    use std.textio.all;              -- 必需！用于文件读取
```

---

## 3. SPI Flash模型集成步骤

### 3.1 在testbench中实例化Flash模型
```systemverilog
// tb_top.sv
wire io_qspi_clk;
wire io_qspi_cs;
wire [3:0] io_qspi_dq;

// 实例化DUT（添加QSPI信号）
Top dut (
    .io_qspi_clk(io_qspi_clk),
    .io_qspi_cs(io_qspi_cs),
    .io_qspi_dq(io_qspi_dq),
    // ... 其他端口
);

// 实例化Flash模型
memory #(
    .C_FIFO_DEPTH(16),
    .C_SPI_MODE(2),        // Quad SPI模式
    .C_ADDR_WIDTH(24),     // 24位地址（16MB）
    .C_DATA_WIDTH(8),
    .INIT_FILE("test_flash.mem")  // 初始化文件
) flash_model (
    .MODEL_CLK(clock),
    .MODEL_RESET(~reset),
    .Core_Clk(io_qspi_clk),
    .Chip_Selectn(io_qspi_cs),
    .io0_i(mem_io0_i),
    .io0_o(mem_io0_o),
    .io0_t(mem_io0_t),
    // ... io1/io2/io3同理
);
```

### 3.2 处理三态信号（inout端口）
VHDL的 `inout` 端口需要在SystemVerilog中拆分为 `_i/_o/_t` 三个信号：
```systemverilog
// 为每个io信号声明三个wire
wire mem_io0_i, mem_io0_o, mem_io0_t;
wire mem_io1_i, mem_io1_o, mem_io1_t;
wire mem_io2_i, mem_io2_o, mem_io2_t;
wire mem_io3_i, mem_io3_o, mem_io3_t;

// 实现三态逻辑
assign io_qspi_dq[0] = (mem_io0_t == 1'b0) ? mem_io0_o : 1'bz;
assign mem_io0_i = io_qspi_dq[0];
// ... io1/io2/io3同理
```

### 3.3 导出内部时钟信号
如果Flash需要QSPI时钟，需要从内部IP核导出：

**修改FlashAxiTop模块**（在Top.sv中）：
```systemverilog
module FlashAxiTop (
    output wire qspi_clk,  // 新增输出端口
    // ... 其他端口
);
    // 连接内部cfgclk到输出
    assign qspi_clk = cfgclk;
endmodule
```

**修改FPGATop模块**：
```systemverilog
module FPGATop (
    output wire io_qspi_clk,  // 新增输出端口
    // ... 其他端口
);
    FlashAxiTop flashCtrl (
        .qspi_clk(io_qspi_clk),  // 连接到顶层输出
        // ... 其他端口
    );
endmodule
```

---

## 4. 测试程序准备

### 4.1 编写RISC-V测试程序
```assembly
# test_flash.S
.section .text
.globl _start
_start:
    li x1, 0xAAAA5555
    li x2, 0x12345678
    add x3, x1, x2
    sub x4, x3, x1
    addi x5, x2, 1
loop:
    j loop
```

### 4.2 生成机器码（手动或使用工具链）
**方法1：使用RISC-V工具链**
```makefile
# Makefile
CROSS_COMPILE = riscv32-unknown-elf-
CC = $(CROSS_COMPILE)gcc
OBJCOPY = $(CROSS_COMPILE)objcopy

test_flash.bin: test_flash.S
	$(CC) -march=rv32i -mabi=ilp32 -nostdlib -T flash.ld -o test_flash.elf $<
	$(OBJCOPY) -O binary test_flash.elf test_flash.bin
	hexdump -v -e '1/1 "%02x\n"' test_flash.bin > test_flash.mem
```

**方法2：手动编写机器码**
```
# test_flash.mem（每行一个字节的十六进制）
37
01
00
80
13
81
51
55
37
06
00
80
13
86
86
67
b3
81
20
00
33
02
11
40
93
02
10
00
6f
00
00
00
```

### 4.3 内存文件格式要求
- 每行一个字节的十六进制值（2位）
- 可选的地址标记：`@00000000`（指定起始地址）
- 自动跳过空行和注释

---

## 5. 仿真运行与调试

### 5.1 运行仿真
1. 在Vivado中点击 `Run Simulation` → `Run Behavioral Simulation`
2. 等待编译和elaboration完成
3. 如果出错，检查以下日志：
   - `SOC.sim/sim_1/behav/xsim/compile.log`
   - `SOC.sim/sim_1/behav/xsim/elaborate.log`

### 5.2 查看寄存器波形
在Objects窗口中展开层次结构：
```
tb_top
  └─ dut (Top模块)
      └─ cpu (FPGATop模块)
          └─ core (Core模块)
              └─ gpr (GPR通用寄存器模块)
                  └─ regs[31:0]  ← 32个通用寄存器
```

添加关键寄存器到波形窗口：
- `regs[1]` (x1) - 第一个测试值
- `regs[2]` (x2) - 第二个测试值
- `regs[3]` (x3) - 加法结果
- `regs[4]` (x4) - 减法结果
- `regs[5]` (x5) - 立即数加法结果

### 5.3 常见问题排查

**问题1：路径包含空格导致TCL错误**
- 症状：`couldn't read file "C:/Path": no such file or directory`
- 解决：删除包含空格的目录，重新生成到无空格路径

**问题2：跨语言写入错误（XSIM 43-4618）**
- 症状：`hierarchical name is not allowed in left-hand side of procedural continuous assignment`
- 解决：使用VHDL generic参数传递初始化文件路径

**问题3：hread未声明错误**
- 症状：`'hread' is not declared`
- 解决：添加 `use ieee.std_logic_textio.all;`

**问题4：Flash内存未正确初始化**
- 检查INIT_FILE参数是否正确传递
- 检查.mem文件路径是否相对于仿真工作目录
- 在VHDL中添加调试输出：`report "Loading file: " & filename;`

---

## 6. 文件清单

完成SPI Flash仿真需要以下文件：

```
SOC/
├── SOC.srcs/
│   ├── sources_1/
│   │   └── Top.sv                    # 修改：添加io_qspi_clk输出
│   └── sim_1/
│       ├── new/
│       │   └── tb_top.sv             # 修改：实例化Flash模型
│       └── imports/sim_1/
│           └── memory.vhd            # 修改：添加INIT_FILE参数
├── test_flash.S                      # 测试程序源码
├── test_flash.mem                    # 机器码（十六进制）
├── flash.ld                          # 链接脚本（可选）
└── Makefile                          # 编译脚本（可选）
```

---

## 7. 最佳实践总结

1. **路径管理**：所有工程路径避免使用空格和中文字符
2. **跨语言集成**：优先使用模块参数传递配置，避免跨语言层次引用
3. **库声明**：VHDL文件必须包含完整的库声明（特别是textio相关）
4. **信号命名**：三态信号使用 `_i/_o/_t` 后缀清晰标识方向
5. **调试输出**：在VHDL初始化函数中添加 `report` 语句辅助调试
6. **版本控制**：关键修改后立即提交git，便于回滚
7. **文档记录**：每次重大修改记录原因和解决方案

---

## 8. 参考资源

- Xilinx UG900: Vivado Design Suite User Guide - Logic Simulation
- Xilinx PG153: AXI Quad SPI Product Guide
- RISC-V Instruction Set Manual Volume I: User-Level ISA
- IEEE Std 1076-2008: VHDL Language Reference Manual

---

**文档版本**: v1.0  
**最后更新**: 2026-04-25  
**适用工程**: IC-COMPETITION SOC项目
