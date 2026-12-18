export PATH := /cygdrive/c/Hwdev/iverilog/bin:/c/Hwdev/iverilog/bin:$(PATH)

MAKEFLAGS += -k

SIM ?= icarus
IVERILOG ?= iverilog
VVP ?= vvp
VLIB ?= vlib
VLOG ?= vlog
VSIM ?= vsim
TESTS := $(basename $(wildcard *.sv))
VCD_ARG = $(if $(filter 1,$(VCD)),+vcd=build/$@.vcd)

.PHONY: all clean $(TESTS)
.DELETE_ON_ERROR:

all: $(TESTS)
	@echo "$(words $(TESTS)) tests passed"

-include Makefile.local

ifeq ($(SIM),icarus)
$(TESTS): %: build/%.vvp
	@$(VVP) $< $(VCD_ARG)
	@echo "PASS $@"

build/%.vvp: %.sv ../rtl/top.v $(wildcard *.svh) Makefile | build
	@$(IVERILOG) -g2012 $(IVFLAGS) -s $* -o $@ $< ../rtl/top.v

else ifeq ($(SIM),modelsim)
# Separate libraries allow parallel runs. ModelSim may exit with 0 on $fatal
# unless we explicitly return the simulation status after run -all.
MSLIB = build/modelsim/$@
$(TESTS): | build/modelsim
	@test -d $(MSLIB) || $(VLIB) $(MSLIB)
	@$(VLOG) -quiet -sv $(VLOGFLAGS) -work $(MSLIB) $@.sv ../rtl/top.v
	@$(VSIM) -batch -quiet -t 1ps $(VSIMFLAGS) -lib $(MSLIB) -onfinish stop \
		-do 'onerror {quit -code 1}; run -all; quit -code [coverage attribute -concise -name TESTSTATUS]' $@ $(VCD_ARG)
	@echo "PASS $@"
else
$(error Unknown SIM '$(SIM)'. Use icarus or modelsim)
endif

build build/modelsim:
	@mkdir -p $@

clean:
	@rm -f build/*.vvp build/*.vcd
	@rm -rf build/modelsim
