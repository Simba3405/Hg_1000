// ZIS Architecture - Global Definitions
// Zero-One Instruction Set

// Address space: 15-bit = 32K words = 128KB
`define ADDR_WIDTH      15
`define DATA_WIDTH      32
`define MEM_SIZE        32768  // 32K words

// Instruction format
`define OPCODE_MOV      2'b00
`define OPCODE_JMP      2'b01
`define OPCODE_RES1     2'b10
`define OPCODE_RES2     2'b11

// Address regions
`define ADDR_BIOS_START     15'h0000
`define ADDR_BIOS_END       15'h00FF
`define ADDR_PROG_START     15'h0400
`define ADDR_PROG_END       15'h4FFF
`define ADDR_DATA_START     15'h5000
`define ADDR_DATA_END       15'h5FFF
`define ADDR_MMIO_START     15'h6000
`define ADDR_MMIO_END       15'h7FFF
`define ADDR_SYS_START      15'h6100
`define ADDR_SYS_END        15'h7FFF

// MMIO addresses - ALU
`define ADDR_ALU_ADD_A      15'h6000
`define ADDR_ALU_ADD_B      15'h6001
`define ADDR_ALU_ADD_OUT    15'h6002
`define ADDR_ALU_SUB_A      15'h6003
`define ADDR_ALU_SUB_B      15'h6004
`define ADDR_ALU_SUB_OUT    15'h6005

// MMIO addresses - Logic
`define ADDR_LOG_AND_A      15'h6010
`define ADDR_LOG_AND_B      15'h6011
`define ADDR_LOG_AND_OUT    15'h6012
`define ADDR_LOG_OR_A       15'h6013
`define ADDR_LOG_OR_B       15'h6014
`define ADDR_LOG_OR_OUT     15'h6015
`define ADDR_LOG_NOT_A      15'h6016
`define ADDR_LOG_NOT_OUT    15'h6017
`define ADDR_LOG_XOR_A      15'h6018
`define ADDR_LOG_XOR_B      15'h6019
`define ADDR_LOG_XOR_OUT    15'h601A
`define ADDR_LOG_SHL_A      15'h601B
`define ADDR_LOG_SHL_AMT    15'h601C
`define ADDR_LOG_SHL_OUT    15'h601D
`define ADDR_LOG_SHR_A      15'h601E
`define ADDR_LOG_SHR_OUT    15'h601F

// MMIO addresses - Comparator
`define ADDR_CMP_A          15'h6020
`define ADDR_CMP_B          15'h6021
`define ADDR_CMP_OUT        15'h6022
`define ADDR_CMP_ZERO_IN    15'h6023
`define ADDR_CMP_ZERO_OUT   15'h6024

// MMIO addresses - General Registers
`define ADDR_REG_AX         15'h6030
`define ADDR_REG_BX         15'h6031

// MMIO addresses - GPIO/system registers
`define ADDR_GPIO_DIR       15'h6100
`define ADDR_GPIO_OUT       15'h6101
`define ADDR_GPIO_IN        15'h6102
`define ADDR_GPIO_SET       15'h6103
`define ADDR_GPIO_CLR       15'h6104
`define ADDR_SYS_CTRL       15'h6105
`define ADDR_SYS_STATUS     15'h6106
`define ADDR_SYS_SP         15'h6107
`define ADDR_SYS_BP         15'h6108
`define ADDR_SYS_ONE        15'h610C
`define ADDR_SYS_ZERO       15'h610D
`define ADDR_SYS_PC         15'h610E

// MMIO addresses - external hard disk controller
`define ADDR_HD_LBA        15'h6200
`define ADDR_HD_DATA       15'h6201
`define ADDR_HD_CMD        15'h6202
`define ADDR_HD_STATUS     15'h6203

// MMIO addresses - High-speed buffer (0x7000-0x70FF)
`define ADDR_OUT_BUF_START  15'h7000
`define ADDR_OUT_BUF_END    15'h70FF

