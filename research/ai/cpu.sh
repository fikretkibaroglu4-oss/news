#!/bin/sh
# cpu.sh SERVER_DIR MODEL [THREADS]: speed of a model on this processor, as it is and held back to older instruction sets, as weak PCs have them.
# KINDS="x64" P=64 N=8 shortens it.
# The release holds one library per kind of processor and picks the best; a copy with a single one forces it.
d=$1; m=$2; t=${3:-2}; w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
for k in ${KINDS:-best haswell sandybridge x64}; do
  rm -rf "$w/b"; mkdir "$w/b"; cp -P "$d"/*.so* "$d/llama-bench" "$w/b/"
  [ $k = best ] || for f in "$w"/b/libggml-cpu-*.so; do case $f in *-$k.so) ;; *) rm "$f";; esac; done
  printf '%-12s ' $k; LD_LIBRARY_PATH="$w/b" "$w/b/llama-bench" -m "$m" -t "$t" -p ${P:-256} -n ${N:-32} -r 1 -b 128 -ub 128 -o json 2>/dev/null | python3 -c 'import json,sys; r=json.load(sys.stdin); print("  ".join("%s %.1f tokens/s" % ("reads" if x["n_gen"]==0 else "writes", x["avg_ts"]) for x in r))'
done
