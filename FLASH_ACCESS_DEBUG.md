# 关键调试信号 - Flash访问问题排查

## 问题现象
- `io_qspi_cs` 一直是1（高电平），Flash芯片未被选中
- PC停在0x30000008

## 根本原因分析
Flash控制器没有收到AXI读请求，可能是：
1. ICache没有发出AXI请求
2. AXI仲裁器没有正确路由请求到Flash控制器

## 地址路由逻辑
AXI4ReadArbiter的地址判断（Top.sv:5810-5815）：
```verilog
// Flash地址范围：0x30000000 - 0x3FFFFFFF
wire arReq_1 = io_masters_1_ar_valid & 
               (io_masters_1_ar_bits_addr > 32'h2FFFFFFF) & 
               (io_masters_1_ar_bits_addr < 32'h40000000);
```

## 必须检查的波形信号

### 第一优先级：ICache的AXI主接口
```
tb_top/dut/icache/io_memAXI4Bus_ar_valid      # ICache发起读地址请求
tb_top/dut/icache/io_memAXI4Bus_ar_ready      # 仲裁器准备好
tb_top/dut/icache/io_memAXI4Bus_ar_bits_addr  # 读地址（应该是0x30000000）
tb_top/dut/icache/io_memAXI4Bus_ar_bits_id    # 事务ID
tb_top/dut/icache/io_memAXI4Bus_ar_bits_len   # burst长度

tb_top/dut/icache/io_memAXI4Bus_r_valid       # 仲裁器返回数据
tb_top/dut/icache/io_memAXI4Bus_r_ready       # ICache准备接收
tb_top/dut/icache/io_memAXI4Bus_r_bits_data   # 读取的数据
tb_top/dut/icache/io_memAXI4Bus_r_bits_last   # 最后一个数据
```

### 第二优先级：AXI仲裁器内部信号
```
tb_top/dut/readArb/arReq_1                    # ICache的请求是否被识别
tb_top/dut/readArb/arGrant_1                  # ICache是否获得仲裁
tb_top/dut/readArb/io_slaves_0_ar_valid       # 发往Flash的请求
tb_top/dut/readArb/io_slaves_0_ar_bits_addr   # 发往Flash的地址
```

### 第三优先级：Flash控制器输入
```
tb_top/dut/flashCtrl/s_axi_arvalid            # Flash控制器收到的AR请求
tb_top/dut/flashCtrl/s_axi_arready            # Flash控制器的AR响应
tb_top/dut/flashCtrl/s_axi_araddr             # Flash控制器收到的地址
```

### 第四优先级：ICache内部状态
```
tb_top/dut/icache/state                       # ICache状态机
tb_top/dut/icache/io_cpuReq_valid             # CPU请求ICache
tb_top/dut/icache/io_cpuReq_ready             # ICache准备好
tb_top/dut/icache/io_cpuReq_bits_addr         # CPU请求的地址
```

## 诊断流程

### 步骤1：检查ICache是否发出AXI请求
在波形中查看 `io_memAXI4Bus_ar_valid`：
- **如果一直是0**：ICache没有发出请求
  - 原因可能是：ICache认为数据已经在缓存中，或者CPU没有请求取指
  - 下一步：检查 `io_cpuReq_valid` 和 ICache 状态机
  
- **如果拉高了**：ICache发出了请求
  - 检查 `io_memAXI4Bus_ar_bits_addr` 是否等于 `0x30000000`
  - 检查 `io_memAXI4Bus_ar_ready` 是否也拉高（握手成功）
  - 下一步：继续步骤2

### 步骤2：检查仲裁器是否正确路由
在波形中查看 `readArb/arReq_1` 和 `arGrant_1`：
- **如果 `arReq_1=0`**：仲裁器没有识别ICache的请求
  - 原因：地址不在Flash范围内（0x30000000-0x3FFFFFFF）
  - 检查 `io_masters_1_ar_bits_addr` 的实际值
  
- **如果 `arReq_1=1` 但 `arGrant_1=0`**：仲裁器识别了请求但没有授权
  - 原因：DCache正在占用总线（arReq_0=1且优先级更高）
  - 检查 `arReq_0` 和 `arGrant_0`
  
- **如果 `arGrant_1=1`**：仲裁器授权了ICache
  - 检查 `io_slaves_0_ar_valid` 是否拉高
  - 下一步：继续步骤3

### 步骤3：检查Flash控制器是否响应
在波形中查看 `flashCtrl/s_axi_arvalid` 和 `s_axi_arready`：
- **如果 `s_axi_arvalid=0`**：Flash控制器没有收到请求
  - 原因：仲裁器到Flash控制器的连接有问题（不太可能）
  
- **如果 `s_axi_arvalid=1` 但 `s_axi_arready=0`**：Flash控制器收到请求但未响应
  - 原因：Flash控制器内部状态异常或复位问题
  - 检查 `flashCtrl/rst_n` 是否正确
  
- **如果握手成功**：Flash控制器应该开始QSPI操作
  - 检查 `io_qspi_cs` 是否拉低
  - 检查 `io_qspi_clk` 是否翻转

## 快速添加信号的TCL命令

```tcl
# ICache AXI主接口
add_wave /tb_top/dut/icache/io_memAXI4Bus_ar_valid
add_wave /tb_top/dut/icache/io_memAXI4Bus_ar_ready
add_wave -radix hex /tb_top/dut/icache/io_memAXI4Bus_ar_bits_addr
add_wave /tb_top/dut/icache/io_memAXI4Bus_r_valid
add_wave /tb_top/dut/icache/io_memAXI4Bus_r_ready
add_wave -radix hex /tb_top/dut/icache/io_memAXI4Bus_r_bits_data

# AXI仲裁器
add_wave /tb_top/dut/readArb/arReq_1
add_wave /tb_top/dut/readArb/arGrant_1
add_wave /tb_top/dut/readArb/io_slaves_0_ar_valid
add_wave -radix hex /tb_top/dut/readArb/io_slaves_0_ar_bits_addr

# Flash控制器
add_wave /tb_top/dut/flashCtrl/s_axi_arvalid
add_wave /tb_top/dut/flashCtrl/s_axi_arready
add_wave -radix hex /tb_top/dut/flashCtrl/s_axi_araddr

# QSPI物理层
add_wave /tb_top/io_qspi_cs
add_wave /tb_top/io_qspi_clk
add_wave /tb_top/io_qspi_dq

# ICache状态
add_wave /tb_top/dut/icache/io_cpuReq_valid
add_wave /tb_top/dut/icache/io_cpuReq_ready
add_wave -radix hex /tb_top/dut/icache/io_cpuReq_bits_addr
```

## 最可能的问题

根据经验，最可能的问题是：

1. **ICache没有发出AXI请求**（概率60%）
   - ICache可能认为地址0x30000000的数据已经在缓存中
   - 或者ICache状态机卡在某个状态
   
2. **地址映射问题**（概率30%）
   - ICache发出的地址不是0x30000000
   - 或者地址被错误地路由到DDR3而不是Flash
   
3. **Flash控制器初始化问题**（概率10%）
   - Flash控制器复位信号异常
   - Flash控制器内部状态机卡住

## 下一步行动

1. 在Vivado波形窗口中添加上述信号
2. 找到PC从0x30000000变化的时刻
3. 在该时刻检查 `io_memAXI4Bus_ar_valid` 的值
4. 根据诊断流程逐步排查
5. 将观察到的信号值反馈，我可以进一步分析
