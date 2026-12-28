#!/bin/sh
# The game-length experiment: random player against random player from the initial position, in
# four variants: each promotion table (default, enwiki), without and with the flag --avoid.
# Writes to engine/data/:
#
#   games_<table>_<plain|avoid>.csv     one line per game, in the order of the game numbers
#   finals_<table>_<plain|avoid>.tsv    the final position of every game that did not end by capture
#   experiment.log                      the time each variant took
#
# Usage: engine/scripts/run_experiment.sh [GAMES_PLAIN] [GAMES_AVOID] [LIMIT] [SEED] [THREADS]
# The same GAMES, LIMIT and SEED give the same games (the `seconds` column aside); THREADS does
# not change them. Then: engine/scripts/summarize_experiment.sh
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
engine=${ENGINE:-$here/build/tai-engine}
plain=${1:-800000}
avoid=${2:-360000}
limit=${3:-1000000}
seed=${4:-20261228}
threads=${5:-$(nproc)}
data=${DATA:-$here/data}
mkdir -p "$data"
: > "$data/experiment.log"

run() {  # table, name, games, extra flags
    table=$1; name=$2; games=$3
    shift 3
    start=$(date +%s)
    "$engine" --promotion "$table" selfplay --games "$games" --seed "$seed" --limit "$limit" --threads "$threads" "$@" \
        --csv "$data/games_${table}_$name.csv" --finals "$data/finals_${table}_$name.tsv" 2>> "$data/experiment.log"
    echo "${table}_$name: $games games, limit $limit, seed $seed, $threads threads, $(( $(date +%s) - start )) s" \
        >> "$data/experiment.log"
}
for table in default enwiki; do
    run "$table" plain "$plain"
    run "$table" avoid "$avoid" --avoid
done
cat "$data/experiment.log"
