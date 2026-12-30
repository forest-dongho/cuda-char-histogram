#!/bin/bash

FILE="data/wiki_64MB.txt"
OUT="riepilogo_64MB.csv"

echo "version,tCPU_ms,H2D_ms,Kernel_ms,D2H_ms,TotalGPU_ms" > "$OUT"

gcc -O3 Naive_implementation_CPU/cpu_impl.c -o Naive_implementation_CPU/cpu_impl
tCPU_s=$(./Naive_implementation_CPU/cpu_impl "$FILE" | grep "elapsed" | awk '{print $5}')
tCPU_ms=$(awk "BEGIN {printf \"%.3f\", $tCPU_s * 1000}")
echo "cpu_impl,$tCPU_ms,0,0,0,0" >> "$OUT"

for exe in \
    Naive_implementation_GPU/gpu_impl \
    Opt_1/first_opt \
    Opt_2/second_opt \
    Opt_3/third_opt \
    Opt_4/fourth_opt
do
    name=$(basename "$exe")
    DB="/tmp/${name}_rep.sqlite"
    rm -f "/tmp/${name}_rep.nsys-rep" "$DB"

    nsys profile --trace=cuda --export=sqlite --force-overwrite=true -o "/tmp/${name}_rep" "./$exe" "$FILE" > /dev/null 2>&1

    h2d=$(sqlite3 "$DB" "SELECT printf('%.3f', COALESCE(SUM(end-start)/1e6, 0)) FROM CUPTI_ACTIVITY_KIND_MEMCPY WHERE copyKind=1;")
    kernel=$(sqlite3 "$DB" "SELECT printf('%.3f', COALESCE(SUM(end-start)/1e6, 0)) FROM CUPTI_ACTIVITY_KIND_KERNEL;")
    d2h=$(sqlite3 "$DB" "SELECT printf('%.3f', COALESCE(SUM(end-start)/1e6, 0)) FROM CUPTI_ACTIVITY_KIND_MEMCPY WHERE copyKind=2;")
    tot=$(awk "BEGIN {printf \"%.3f\", $h2d + $kernel + $d2h}")

    echo "$name,0,$h2d,$kernel,$d2h,$tot" >> "$OUT"
done

cat "$OUT"