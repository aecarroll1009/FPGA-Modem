#!/bin/bash
# Runs the testbenches with Icarus Verilog
#   ./run_tb.sh            runs all of them
#   ./run_tb.sh deframer   runs just deframer_tb

cd "$(dirname "$0")" || exit 1

tests="$*"
if [ -z "$tests" ]; then
	tests="sample_adapter cordic_core mixer_core FIR_filter decimate rx_top symbol_timing diff_detector deframer
		ram_port_mux audio_player userInput level_meter status_display clear_screen counter VGA_framebuffer"
fi

tmp=$(mktemp -d)

# Icarus does not allow "ns = a ? b : c" when ns is an enum, so these three get temporary
# copies where ps and ns are plain logic, the real files are not changed
for f in RX/deframer.sv CORDIC/cordic_core.sv Audio/audio_player.sv; do
	sed 's/} ps, ns;/} states; logic [2:0] ps, ns;/' $f > "$tmp/$(basename $f)"
done

# Icarus also does not allow "int a [0:2] = '{1, 2, 3};", so these testbenches get temporary
# copies where the array is filled in an initial block instead
for f in CORDIC/cordic_core_tb.sv CORDIC/mixer_core_tb.sv Audio/audio_player_tb.sv; do
	perl -pe 's/^(\s*)(.+?) (\w+) \[0:\d+\] = \x27\{(.*?)\};/my ($i,$t,$n,@v)=($1,$2,$3,split(m{\s*,\s*},$4)); my $k=0; "$i$t $n [0:$#v];\n${i}initial begin " . join(" ", map {"$n\[".($k++)."] = $_;"} @v) . " end"/e' $f > "$tmp/$(basename $f)"
done

failed=0
for t in $tests; do
	tb=$(ls "$tmp/${t}_tb.sv" 2>/dev/null || ls ${t}_tb.sv */${t}_tb.sv 2>/dev/null)
	# -y tells iverilog which folders to look in for the other modules, grep hides a harmless warning
	if iverilog -g2012 -s ${t}_tb -o "$tmp/sim" -Y .sv -y "$tmp" -y . -y RX -y FIR -y CORDIC -y Memory -y IO -y Audio -y VGA \
		$tb 2> >(grep -v "sorry: constant selects" >&2) && vvp -n "$tmp/sim"; then :
	else
		echo "FAIL: $t"
		failed=1
	fi
done

rm -rf "$tmp"
exit $failed
