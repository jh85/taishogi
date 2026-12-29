// Text output in the formats of golden/, the checker for golden/, the random player and self-play.
#pragma once

#include <iosfwd>
#include <string>
#include <vector>

#include "tai.h"

namespace tai {

// The move limit used where the engine plays a game by itself (self-play, replay of a seed) and no
// --limit is given: the limit of the rules (section 6; kMoveLimit, from the generated table file).
// A game that reaches it ends without a winner. The replay of a given move record (`game`) has no limit unless one is given,
// like the Lean model, so that a record can be replayed whatever its length; `--limit rule` gives
// the limit of the rules there.
inline const int64_t& kDefaultMoveLimit = kMoveLimit;

// ---- blocks.cpp: every function prints what `lake exe tai` prints for the same command.
void printGolden(const Rules& R, std::istream& in, std::ostream& out);
void printStrings(const Rules& R, std::istream& in, std::ostream& out);
void printGames(const Rules& R, std::istream& in, std::ostream& out, int64_t limit);
// perft of the first line of `in`; false if it is not a position.
bool printPerft(const Rules& R, std::istream& in, std::ostream& out, int depth, int threads);
void printCount(const Rules& R, std::istream& in, std::ostream& out, int depth);
// Compares a file of golden/ with the engine. Returns the number of mismatches; -1 if the file
// holds nothing that could be checked. perft lines are checked up to maxDepth.
long verifyGolden(const Rules& R, std::istream& in, std::ostream& out, int maxDepth, int threads);
// perft below every legal move of the position, on `threads` threads; the moves are sorted by string.
uint64_t perftDivide(const Position& pos, int depth, int threads, std::vector<std::pair<std::string, uint64_t>>* divide);

std::vector<std::string> readLines(std::istream& in);   // as Lean's IO.FS.lines: "\n" or "\r\n"
bool isBlank(const std::string& line);                  // as Lean's String.trimAscii.isEmpty

// ---- player.cpp
struct GameOptions {
    bool avoid = false;      // the flag --avoid
    bool noMate = false;     // uniformly random moves, no mate checker
    int64_t limit = kDefaultMoveLimit;
};

enum class Choice { None, WinIn1, WinIn3, Random };

// The random player (REPORT.md, "The random player"). Returns the index of the move in `legal`, -1 if
// there is none. `game` is changed and restored.
int chooseMove(Game& game, const MoveList& legal, Rng& rng, const GameOptions& opt, Choice* how = nullptr);

struct GameRecord {
    uint64_t seed = 0;
    uint64_t plies = 0;
    EndReason reason = EndReason::None;
    int winner = -1;             // SENTE, GOTE, or -1
    uint32_t winIn1 = 0, winIn3 = 0, captures = 0, promotions = 0;   // moves played of each sort
    double meanLegal = 0;        // mean number of legal moves over the positions in which a move was chosen
    int pieces[2] = {}, promoted[2] = {}, royals[2] = {}, mobility[2] = {};
    double seconds = 0;
    std::string finalSfen;
    std::vector<std::string> moves;   // only if asked for
};

const char* endReasonName(EndReason r);
// One game from the initial position. A function of the rules, the seed and the options.
GameRecord playGame(const Rules& R, uint64_t seed, const GameOptions& opt, bool keepMoves);
// +1, -1 or 0 for Sente. A game stopped by the move limit counts as a draw for training.
int trainingValue(const GameRecord& g);
uint64_t gameSeed(uint64_t baseSeed, uint64_t game);

// A random placement for tests: one royal for each side and up to `pieces` other pieces of either
// side, drawn from all notations of the table, on the squares with x < area and y < area. The first
// royal of a side is an Emperor with probability emperorPercent / 100.
Position randomPlacement(const Rules& R, Rng& rng, int pieces, int area, int emperorPercent);

// ---- selfplay.cpp: the commands selfplay, replay, genpos, bench, mate
int runSelfplay(const Rules& R, const std::vector<std::string>& args);
int runReplay(const Rules& R, const std::vector<std::string>& args);
int runGenpos(const Rules& R, const std::vector<std::string>& args);
int runBench(const Rules& R, const std::vector<std::string>& args);
int runMate(const Rules& R, const std::vector<std::string>& args);

}  // namespace tai
