#!/bin/bash
# Online checks: one server, three players. Usage: tests_net.sh path/to/godot [delay,jitter,loss] [host]
G=$1; LAG=${2:-0,0,0}; P=$((25000 + RANDOM % 2000)); D=$(mktemp -d); cd "$(dirname "$0")"
run() { n=$1; shift; timeout 260 "$G" --headless --max-fps 60 --path . -- "$@" lag=$LAG > "$D/$n" 2>&1 & }
if [ "$3" = host ]; then # one player hosts, one joins
	run a host port=$P back=8 name=Abe testnet-h; A=$!; run b join=127.0.0.1:$P name=Bea testnet-b; wait $A $!; touch "$D"/{c,s}; NEED=12
else
	run s server port=$P back=14; S=$!; sleep 6
	run a join=127.0.0.1:$P name=Abe testnet-a; A=$!; run b join=127.0.0.1:$P name=Bea testnet-b; B=$!
	for i in $(seq 300); do grep -q "Camp cleared" "$D/a" && break; sleep .5; done
	run c join=127.0.0.1:$P name=Cal testnet-c; C=$!; wait $C
	for i in $(seq 300); do grep -q READY "$D/a" && break; sleep .5; done; sleep 2; pkill -P $S; kill $S 2>/dev/null; wait $A $B 2>/dev/null
	NEED=28
fi
cat "$D"/{a,b,c} | grep -E "^(PASS|FAIL)"; echo "--- server"; grep -E "playing|Hosting" "$D/s"; grep -h -A3 -E "ERROR" "$D"/* | grep -v "^--" | awk '!s[$0]++' | head -${LINES_MAX:-20}
ok=$(cat "$D"/{a,b,c} | grep -c ^PASS); bad=$(cat "$D"/{a,b,c} | grep -c ^FAIL); echo "ONLINE: $ok passed, $bad failed"; [ $bad = 0 ] && [ $ok -ge $NEED ]
