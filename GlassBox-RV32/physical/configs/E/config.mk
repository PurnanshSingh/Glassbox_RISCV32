export DESIGN_NAME = glassbox_rv32
export DESIGN_NICKNAME = rv32_E
export PLATFORM = sky130hd

export VERILOG_FILES = $(sort $(wildcard /work/rtl/E/*.v))

export SDC_FILE = /work/constraint.sdc

export CORE_UTILIZATION = 35
export PLACE_DENSITY = 0.55
export CORE_ASPECT_RATIO = 1
export CORE_MARGIN = 5

export NUM_CORES = 8
export SYNTH_MEMORY_MAX_BITS = 16384
