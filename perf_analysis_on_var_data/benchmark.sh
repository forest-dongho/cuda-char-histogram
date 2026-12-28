#!/bin/bash

EXEC="./scaling_analysis"

# Output file for times
echo "dataset,filename,file_size,tCPU,H2D,Kernel,D2H" > tempi.csv

for dir in ../data ../datiUniformi; do
    for f in "$dir"/*.txt; do
        echo "Running $f"
        line=$($EXEC "$f" | grep "^CSV,")
        echo "$dir,$(basename "$f"),${line#CSV,}" >> tempi.csv
    done
done

# Nsight compute metrics
METRICS="dram__throughput.avg.pct_of_peak_sustained_elapsed,lts__throughput.avg.pct_of_peak_sustained_elapsed,sm__warps_active.avg.pct_of_peak_sustained_active,smsp__inst_executed.avg.per_cycle_active,sm__throughput.avg.pct_of_peak_sustained_elapsed,l1tex__data_bank_conflicts_pipe_lsu_mem_shared_op_ld.sum,l1tex__data_bank_conflicts_pipe_lsu_mem_shared_op_st.sum"

rm -f ncu_results.csv
for f in ../data/wiki_64KB.txt ../data/wiki_1MB.txt ../data/wiki_64MB.txt ../data/wiki_256MB.txt ../datiUniformi/uniform_64MB.txt; do
    echo "Profiling $f"
    echo "FILE: $f" >> ncu_results.csv
    ncu --csv --metrics "$METRICS" "$EXEC" "$f" >> ncu_results.csv
done

echo "Done! Results in tempi.csv and ncu_results.csv"