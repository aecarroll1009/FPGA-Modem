#!/bin/bash
# Runs the chip's testbenches with Icarus Verilog
#   ./run_tb.sh            runs all of them
#   ./run_tb.sh deframer   runs just deframer_tb

cd "$(dirname "$0")"

tests="$@"
if [ -z "$tests" ]; then
	tests=$(basename -a -s _tb.sv test/*_tb.sv)
fi

tmp=$(mktemp -d)
cp src/*.sv test/*.sv "$tmp"

# Icarus does not allow "ns = a ? b : c" when ns is an enum, so the temporary copies
# of these two have ps and ns as plain logic, the real files are not changed
sed -i 's/} ps, ns;/} states; logic [2:0] ps, ns;/' "$tmp/deframer.sv" "$tmp/cordic_core.sv"

# Icarus also does not allow "int a [0:2] = '{1, 2, 3};", so the temporary copies
# of these two testbenches fill the array in an initial block instead
perl -i -pe 's/^(\s*)(.+?) (\w+) \[0:\d+\] = \x27\{(.*?)\};/my ($i,$t,$n,@v)=($1,$2,$3,split(m{\s*,\s*},$4)); my $k=0; "$i$t $n [0:$#v];\n${i}initial begin " . join(" ", map {"$n\[".($k++)."] = $_;"} @v) . " end"/e' "$tmp/cordic_core_tb.sv" "$tmp/mixer_core_tb.sv"

failed=0
for t in $tests; do
	# -y tells iverilog which folder to look in for the other modules, grep hides a harmless warning
	if iverilog -g2012 -s ${t}_tb -o "$tmp/sim" -Y .sv -y "$tmp" "$tmp/${t}_tb.sv" \
		2> >(grep -v "sorry: constant selects" >&2) && vvp -n "$tmp/sim"; then :
	else
		echo "FAIL: $t"
		failed=1
	fi
done

rm -rf "$tmp"
exit $failed
