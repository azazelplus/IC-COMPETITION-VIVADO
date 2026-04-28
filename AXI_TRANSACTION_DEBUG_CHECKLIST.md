# AXI读事务调试信号追踪清单

## 问题描述
PC成功复位到0x30000000，但最终停止在0x30000008，怀疑第一次从Flash读取指令失败。

---

## 信号追踪清单（按优先级排序）

### 第一步：确认CPU发起了读请求

#### 1.1 PC寄存器
```
tb_top/dut/cpu/core/pcreg/pc
```
- **预期**：从0x30000000开始，每次+4递增
- **检查点**：PC是否卡在0x30000008不动？

#### 1.2 AXI读地址通道（AR）
```
tb_top/dut/cpu/imem_axi_ar_valid     # CPU发起读地址请求
tb_top/dut/cpu/imem_axi_ar_ready     # Flash控制器准备好
tb_top/dut/cpu/imem_axi_ar_bits_addr # 读地址
```
- **关键时刻**：找到第一次 `ar_valid` 从0→1的时刻
- **检查握手**：在 `ar_valid=1` 的同一时钟周期，`ar_ready` 是否也=1？
  - ✅ 如果都是1：握手成功，继续下一步
  - ❌ 如果 `ar_ready=0`：Flash控制器没有响应，问题在Flash侧

---

### 第二步：确认Flash控制器响应

#### 2.1 AXI读数据通道（R）
```
tb_top/dut/cpu/imem_axi_r_valid      # Flash返回数据有效
tb_top/dut/cpu/imem_axi_r_ready      # CPU准备好接收
tb_top/dut/cpu/imem_axi_r_bits_data  # 读取的指令数据
tb_top/dut/cpu/imem_axi_r_bits_resp  # 响应状态
tb_top/dut/cpu/imem_axi_r_bits_last  # 最后一个数据
```
- **关键时刻**：AR握手后，等待 `r_valid` 拉高
- **检查延迟**：从AR握手到R响应之间隔了多少时钟周期？
  - 正常：几十到几百个周期（取决于Flash访问延迟）
  - 异常：超过1000周期或一直不响应
- **检查数据**：`r_bits_data` 是否等于 `0x37010000`（第一条指令的机器码）？
- **检查状态**：`r_bits_resp` 应该=0（OKAY），如果=2（SLVERR）说明地址错误

---

### 第三步：检查QSPI物理层

#### 3.1 QSPI控制信号
```
tb_top/io_qspi_cs                    # 片选（低电平有效）
tb_top/io_qspi_clk                   # QSPI时钟
tb_top/io_qspi_dq[3:0]               # 数据线
```
- **关键时刻**：AR握手后，观察QSPI信号变化
- **检查片选**：`io_qspi_cs` 应该从1→0（激活Flash）
- **检查时钟**：`io_qspi_clk` 应该开始翻转
- **检查数据**：`io_qspi_dq` 应该有数据传输（不是全0或全Z）

#### 3.2 Flash模型内部状态
```
tb_top/u_spi_flash/spi_cntrl_ns      # Flash状态机
tb_top/u_spi_flash/ram[0]            # Flash第一个字节
tb_top/u_spi_flash/ram[1]            # Flash第二个字节
```
- **检查初始化**：`ram[0]` 应该=0x37（第一条指令的第一个字节）
- **检查状态机**：观察状态机是否从IDLE→WAIT_STATE→READ

---

## 常见问题诊断

### 问题A：ar_ready一直是0
**原因**：Flash控制器没有正确初始化或地址映射错误
**排查**：
1. 检查 `tb_top/dut/cpu/flashCtrl` 的复位信号
2. 检查地址是否在Flash映射范围内（0x30000000-0x30FFFFFF）

### 问题B：ar握手成功但r_valid一直不拉高
**原因**：Flash控制器卡在某个状态
**排查**：
1. 检查 `io_qspi_cs` 是否拉低
2. 检查 `io_qspi_clk` 是否翻转
3. 如果QSPI信号都正常，问题在Flash模型

### 问题C：r_valid拉高但r_bits_data是错误的
**原因**：Flash初始化文件加载失败或地址计算错误
**排查**：
1. 检查 `u_spi_flash/ram[0:31]` 的值是否正确
2. 在仿真log中搜索 "Loading file" 或 "INIT_FILE"

### 问题D：PC卡在0x30000008
**原因**：第一条指令执行成功，但第二条指令读取失败
**排查**：
1. 重复上述步骤，但关注第二次AXI事务（地址=0x30000004）
2. 检查是否是burst传输问题（ar_bits_len）

---

## 快速诊断流程图

```
开始
  ↓
PC是否从0x30000000递增？
  ├─ 否 → CPU复位或时钟问题
  └─ 是 → 继续
       ↓
ar_valid是否拉高？
  ├─ 否 → CPU取指逻辑问题
  └─ 是 → 继续
       ↓
ar_ready是否同时拉高？
  ├─ 否 → Flash控制器未响应（问题A）
  └─ 是 → 继续
       ↓
r_valid是否在合理时间内拉高？
  ├─ 否 → Flash控制器卡住（问题B）
  └─ 是 → 继续
       ↓
r_bits_data是否正确？
  ├─ 否 → Flash数据错误（问题C）
  └─ 是 → 继续
       ↓
PC是否继续递增？
  ├─ 否 → 后续指令读取失败（问题D）
  └─ 是 → 正常运行！
```

---

## 预期的正常波形特征

### 时间线（假设复位在100ns释放）

```
时间      | PC值        | ar_valid | ar_ready | r_valid | r_data      | 说明
----------|-------------|----------|----------|---------|-------------|------------------
100ns     | 0x30000000  | 0        | x        | 0       | x           | 复位刚释放
110ns     | 0x30000000  | 1        | 1        | 0       | x           | 第1次AR握手
120-200ns | 0x30000000  | 0        | x        | 0       | x           | 等待Flash响应
210ns     | 0x30000000  | 0        | x        | 1       | 0x37010000  | R响应，读到指令
220ns     | 0x30000004  | 1        | 1        | 0       | x           | 第2次AR握手
...       | ...         | ...      | ...      | ...     | ...         | 继续执行
```

---

## 在Vivado中添加信号的步骤

1. 在Objects窗口中，展开 `tb_top` 层次结构
2. 找到上述信号路径
3. 右键点击信号 → `Add to Wave Window`
4. 在波形窗口中，右键点击信号 → `Radix` → 选择 `Hexadecimal`（对于地址和数据）
5. 点击 `Zoom Fit` 查看全局，然后放大到关键时刻

---

**提示**：如果信号名称找不到，可能是层次结构不同。使用Vivado的 `Search` 功能（Ctrl+F）搜索信号名称。
