# shellcheck shell=bash
# To be sourced in bash: waits for the jobs of the current shell.
# (In dash, `$(jobs -p)` runs in a subshell that has no jobs.)
FAIL=0
for job in $(jobs -p)
do
echo "$job"
    wait "$job" || FAIL=$((FAIL + 1))
done
echo "($0) waitjobs result: $FAIL"
