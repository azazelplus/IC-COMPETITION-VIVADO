# 临时脚本：从波形文件提取关键信号值
# 用于调试CPU执行异常问题

open_wave_database tb_top_behav.wdb

puts "=== Analyzing AXI Transaction ==="

# 定义要追踪的信号
set signals {
    "tb_top/clock"
    "tb_top/reset"
    "tb_top/dut/cpu/core/pcreg/pc"
    "tb_top/dut/cpu/imem_axi_ar_valid"
    "tb_top/dut/cpu/imem_axi_ar_ready"
    "tb_top/dut/cpu/imem_axi_ar_bits_addr"
    "tb_top/dut/cpu/imem_axi_r_valid"
    "tb_top/dut/cpu/imem_axi_r_ready"
    "tb_top/dut/cpu/imem_axi_r_bits_data"
    "tb_top/io_qspi_cs"
}

# 尝试打印每个信号在100ns时的值
foreach sig $signals {
    puts "\n$sig"
    if {[catch {
        set val [get_value -time 100ns $sig]
        puts "  @ 100ns: $val"
    } err]} {
        puts "  ERROR: $err"
    }
}

close_wave_database
exit
