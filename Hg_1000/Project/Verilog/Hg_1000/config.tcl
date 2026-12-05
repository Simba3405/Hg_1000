# ==========================================
#  Hg_1000 CPU 设计配置 (OpenLane 1.0.2)
#  平衡优化版 - 保留综合优化，禁用FSM提取
# ==========================================

# ----- 设计信息 -----
set ::env(DESIGN_NAME) "zis_top"
set ::env(VERILOG_FILES) [list \
  $::env(DESIGN_DIR)/src/zis_alu.v \
  $::env(DESIGN_DIR)/src/zis_core.v \
  $::env(DESIGN_DIR)/src/zis_defines.v \
  $::env(DESIGN_DIR)/src/zis_hard_disk.v \
  $::env(DESIGN_DIR)/src/zis_hard_disk_model.v \
  $::env(DESIGN_DIR)/src/zis_io.v \
  $::env(DESIGN_DIR)/src/zis_memory.v \
  $::env(DESIGN_DIR)/src/zis_top.v \
]

# ----- 时钟约束 -----
set ::env(CLOCK_PORT) "clk"
set ::env(CLOCK_PERIOD) "10.0"

# ----- PDK 设置 -----
set ::env(PDK) "sky130A"
set ::env(PDK_ROOT) "/home/user/.volare"

# ----- 综合策略（平衡优化与速度）-----
set ::env(SYNTH_STRATEGY) "AREA 2"       # 面积优化，力度2（中等）
set ::env(SYNTH_ABC_AREA) "1"            # ABC 面积优先
set ::env(SYNTH_FSM) "0"                 # 强制跳过 FSM 提取（避免内存爆炸）
set ::env(SYNTH_OPT) "1"                 # 开启综合优化（保留）
set ::env(SYNTH_OPTO) "1"                # 开启额外优化（保留）
set ::env(SYNTH_BUFFERING) "1"           # 允许插入缓冲器（优化时序）

# ----- 扇出约束 -----
set ::env(MAX_FANOUT_CONSTRAINT) "16"
set ::env(SYNTH_DRIVING_CELL) "sky130_fd_sc_hd__inv_1"
set ::env(SYNTH_DRIVING_CELL_PIN) "Y"

# ----- 负载约束 -----
set ::env(OUTPUT_CAP_LOAD) "10.0"
set ::env(SYNTH_CAP_LOAD) "10.0"

# ----- 布局布线基础（如需后续全流程）-----
set ::env(FP_CORE_UTIL) "45"              # 芯片利用率45%（较宽松）
set ::env(PLACE_OPTIMIZATION) "1"         # 布局优化开启
set ::env(CTS_TARGET_SKEW) "50"           # 时钟偏移目标 50ps（适中）
set ::env(GLB_RT_MAX_LAYER_CHANGE) "2"    # 允许一定层变化
set ::env(ROUTING_CORES) "6"              # 多核布线

# ----- 关键环境变量（防止脚本错误）-----
set ::env(PWD) "/openlane"
set ::env(MAX_FANOUT_CONSTRAINT) "16"