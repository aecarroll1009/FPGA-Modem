#!/bin/bash
# Runs the chip's testbenches with Icarus Verilog
#   ./run_tb.sh            runs all of them
#   ./run_tb.sh deframer   runs just deframer_tb

cd "$(dirname "$0")" || exit 1

tests="$*"
if [ -z "$tests" ]; then
	tests="cordic_core mixer_core cic_decimate rx_top symbol_timing diff_detector deframer
		byte_bus tt_um_aecarroll1009_modem"
fi

sim=$(mktemp)
failed=0
for t in $tests; do
	if ! { iverilog -g2012 -s "${t}_tb" -o "$sim" src/*.sv "test/${t}_tb.sv" && vvp -n "$sim"; }; then
		echo "FAIL: $t"
		failed=1
	fi
done

rm -f "$sim"
exit $failed
