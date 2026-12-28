#!/bin/sh
# After run_experiment.sh: the statistics, the positions at candidate limits and the move records.
# Writes to engine/data/:
#
#   summary.md      the statistics of the four variants and their comparison (scripts/analyze_games.py),
#                   and what is on the board when a long game passes a candidate limit
#                   (scripts/limit_positions.py), and the kinds of the pieces left at the end
#                   (scripts/final_material.py)
#   records/        move records of the shortest, a median and the longest game of every variant, in
#                   the format `tai-engine game FILE` and `tai game FILE` read; index.txt says which
#
# Usage: engine/scripts/summarize_experiment.sh [LIMIT]      (LIMIT: the limit the games were played with)
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
engine=${ENGINE:-$here/build/tai-engine}
limit=${1:-1000000}
data=${DATA:-$here/data}
mkdir -p "$data/records"
tmp=$(mktemp -d)

python3 "$here/scripts/analyze_games.py" --pick "$tmp/picked.txt" --long 3000 "$tmp/long.txt" \
    "default_plain=$data/games_default_plain.csv" "default_avoid=$data/games_default_avoid.csv" \
    "enwiki_plain=$data/games_enwiki_plain.csv" "enwiki_avoid=$data/games_enwiki_avoid.csv" > "$data/summary.md"
{
    echo "### What is on the board when a game passes a candidate limit"
    echo
    echo "Every game of more than 3,000 plies was played again from its seed, and the position after the"
    echo "given number of plies was looked at. \"Still running\": the game is longer than the limit, so a"
    echo "limit of that many plies would have stopped it there. \"Looked at\": where more than 2,000 games"
    echo "of a variant were still running, 2,000 of them were looked at, taken at equal steps in the order"
    echo "of the game numbers; the last four columns count among the games looked at."
    echo
    python3 "$here/scripts/limit_positions.py" "$tmp/long.txt" 3000 4000 5000 6000 8000 10000 15000 20000 30000 50000 \
        --game-limit "$limit" --engine "$engine"
    echo "### The kinds of the pieces left at the end"
    echo
    echo "The first 4,000 games of every variant, played again from their seeds."
    echo
    python3 "$here/scripts/final_material.py" --engine "$engine" \
        "default_plain=$data/games_default_plain.csv" "default_avoid=$data/games_default_avoid.csv" \
        "enwiki_plain=$data/games_enwiki_plain.csv" "enwiki_avoid=$data/games_enwiki_avoid.csv"
} >> "$data/summary.md"

# Move records: the starting SFEN, then one move per line.
: > "$data/records/index.txt"
while read -r name which game gameseed plies reason; do
    table=${name%_*}
    case "$name" in *_avoid) flag="--avoid" ;; *) flag="" ;; esac
    out="$data/records/${name}_${which}.txt"
    "$engine" --promotion "$table" replay "$gameseed" --limit "$limit" $flag > "$out" 2> /dev/null
    got=$(($(wc -l < "$out") - 1))
    [ "$got" = "$plies" ] || { echo "replay of game $game ($name): $got plies, expected $plies" >&2; exit 1; }
    echo "${name}_${which}.txt: promotion table $table${flag:+, $flag}, game $game, seed $gameseed, $plies plies, $reason" \
        >> "$data/records/index.txt"
done < "$tmp/picked.txt"
rm -r "$tmp"
cat "$data/records/index.txt"
