// Tai shogi engine core: board, pieces, moves, move generation, game state.
// Rules: tai_spec_en.md v0.3. Section numbers in the comments are those of the specification.
#pragma once

#include <cstdint>
#include <string>
#include <string_view>
#include <unordered_map>
#include <vector>

namespace tai {

constexpr int N = 25;              // the board is N x N
constexpr int NSQ = N * N;
constexpr int NCODE = 93;          // two-letter codes
constexpr int NNOT = 2 * NCODE;    // notations of one side: code * 2 + (1 if it carries `+`)
constexpr int NPIECE = 1 + 2 * NNOT;

// The move limit of the rules in plies (section 6): a game that reaches it is a draw. The same for
// both promotion tables. The number is not written in the engine's sources: it is
// move_limit_plies of tai_pieces.json, which scripts/gen_tables.py puts into the generated table
// file piece_data.inc; tables.cpp defines the constant from there (constant initialization, so it
// is set before any code runs).
extern const int64_t kMoveLimit;

// A square is y * N + x, with x = 25 - file (0 is file 25) and y = rank - 1 (0 is rank a).
// This is the order in which SFEN writes the board. Sente moves towards y = 0.
using Sq = int16_t;
constexpr Sq NO_SQ = -1;
// A piece is 0 (empty), 1 + notation for Sente, 1 + NNOT + notation for Gote.
// Not every notation exists under every promotion table: see Rules::valid.
using Piece = uint16_t;

enum Side : int { SENTE = 0, GOTE = 1 };

inline Side other(Side s) { return Side(s ^ 1); }
inline Side sideOf(Piece p) { return p > NNOT ? GOTE : SENTE; }
inline int notationOf(Piece p) { return (p - 1) % NNOT; }
inline Piece makePiece(Side s, int notation) { return Piece(1 + notation + (s == GOTE ? NNOT : 0)); }
inline int sqX(Sq s) { return s % N; }
inline int sqY(Sq s) { return s / N; }
inline Sq makeSq(int x, int y) { return Sq(y * N + x); }

// Board directions. Index i is the owner direction i (F B L R FL FR BL BR) of a Sente piece;
// a Gote piece's owner direction i is board direction kOpposite[i].
extern const int kDx[8], kDy[8];
extern const int kOpposite[8];
extern const int kPerp[8][2];          // the two directions at right angles
extern int8_t g_edge[8][NSQ];          // squares available from a square in a direction
extern int16_t g_delta[8];             // square index step of a direction

// The move of a kind for one side, in board directions (section 3).
struct MoveTable {
    uint8_t nSlide = 0, slideDir[8] = {}, slideLim[8] = {};   // F3, F*: the limit is at most N
    uint8_t slideLimDir[8] = {};        // the same by direction; 0: no slide that way
    uint8_t nLeap = 0;                  // F!2, !(1,2)
    int8_t leapDx[8] = {}, leapDy[8] = {};
    uint8_t flyMask = 0;                // F~ (5.4)
    uint8_t hookMask = 0;               // F^ (5.3)
    uint8_t lineN[8] = {};              // F&2, F&3 (5.2): 0, 2 or 3 by direction
    uint8_t lineMask = 0;
    bool lion = false;                  // 5.1
    bool emperor = false;               // 5.5
    bool multi = false;                 // lion or line: can land more than once in a move
    bool far = false;                   // hook or fly: reaches a square that neither a ray nor a jump finds
    bool dedupe = false;                // two of its routes can end on the same square
    // Squares it reaches with one landing whatever stands in between: leaps, the lion's 24 squares,
    // the squares at distance 1 to n of a line move. Bit (dy + 3) * 7 + (dx + 3).
    uint64_t jumpReach = 0;
};

enum class PromotionTable { Default = 0, EnWiki = 1 };

// Everything that depends on the promotion table in force (section 4). One object per table,
// built once and never changed; a position points to the one it was created with.
// The table is not part of an SFEN: a position file must be read with the table it was written under.
struct Rules {
    PromotionTable table = PromotionTable::Default;
    const char* name = "";              // "default" or "enwiki"
    bool valid[NPIECE] = {};            // the notation exists: XX always, +XX if XX promotes; +DV and +DS in both tables
    bool royal[NPIECE] = {};            // EM, CP, +DE (section 6)
    bool emperor[NPIECE] = {};
    uint8_t convClass[NPIECE] = {};     // as a captured piece (5.6): 1 Deva or Teaching king, 2 Dark spirit or Buddhist spirit
    // conv[c][p]: the piece p after a move in which the last piece of 5.6 it captured has class c;
    // c = 0: a capture of other pieces only (promotion, section 4). The exceptions of 5.6 are in the table.
    Piece conv[3][NPIECE] = {};
    const MoveTable* mv[NPIECE] = {};   // how the piece moves
    int16_t kind[NPIECE] = {};          // index of the kind it moves as (kindName)
    int16_t mobility[NPIECE] = {};      // its moves on an empty board from the centre square (statistics only)
    char token[NPIECE][4] = {};         // as written in SFEN: "LI", "+li", ...
    int promotingKinds = 0;             // 88 or 36
};

// The rules object of a table. The two objects live for the whole run and are read-only.
const Rules& rulesFor(PromotionTable t);
#ifdef TAI_FIXED_TABLE
extern Rules g_fixedRules;   // the default table, in the measurement build only
#endif
// "default" / "enwiki" (also "en"); false if the name is not one of them.
bool parsePromotionTable(std::string_view name, PromotionTable& out);
const char* kindName(int kind);

// ---------------------------------------------------------------- text

std::string squareName(Sq s);                       // "13y"
bool parseSquare(std::string_view text, Sq& out);
// 0 if the token is not a piece under these rules ("+PA" under the English Wikipedia table, "+CP", "Xx").
Piece pieceFromToken(const Rules& R, std::string_view token);

// ---------------------------------------------------------------- position

struct Position {
    Piece board[NSQ];
    uint32_t occ[2][N];        // occupied squares of a side, one word per rank (bit x)
    uint32_t royalOcc[2][N];   // its royals
    uint32_t multiOcc[2][N];   // its pieces with the lion move or a line multi-step move
    uint32_t farOcc[2][N];     // its pieces with a hook move or a flying slide
    int royals[2];
    int pieces[2];
    Side stm;
    uint64_t hash;             // Zobrist: piece and square of every piece, and the side to move

    explicit Position(const Rules& r) : rules_(&r) { clear(); }
    explicit Position(PromotionTable t = PromotionTable::Default) : Position(rulesFor(t)) {}
#ifdef TAI_FIXED_TABLE
    // Measurement build: the default table fixed at compile time (REPORT.md, "The promotion table").
    // The rules are one object at a fixed address, and no position is asked for its table.
    const Rules& rules() const { return g_fixedRules; }
#else
    const Rules& rules() const { return *rules_; }
#endif
    void clear();
    void put(Sq s, Piece p);
    void remove(Sq s);
    bool gameOver() const { return royals[0] == 0 || royals[1] == 0; }
    uint64_t computeHash() const;   // from scratch; equals `hash`

private:
    const Rules* rules_;
};

uint64_t zobristPiece(Piece p, Sq s);
extern const uint64_t kZobristSide;

// Reads an SFEN (7.1, 7.3) under the rules of `pos`. Returns "" on success, otherwise the reason it
// was refused, in the words of the Lean model. `moveNumber`: the fourth field as a decimal string
// ("1" if it is not a number; it is for information only). A position in which a side has no royal
// is refused unless allowTerminal is set (7.5, "Final position").
std::string loadSfen(std::string_view text, Position& pos, std::string* moveNumber = nullptr,
                     bool allowTerminal = false);
std::string boardSfen(const Position& pos);
std::string toSfen(const Position& pos, std::string_view moveNumber);
std::string addToNumber(std::string_view decimal, uint64_t k);   // decimal + k, any length
extern const char* const kStartSfen;

// ---------------------------------------------------------------- moves

struct Move {
    Sq from = 0;
    Sq land[3] = {};     // the squares landed on, in order (7.5); nLand of them
    Sq cap[3] = {};      // the squares of the captured pieces, in the order of capture; ncap of them
    Piece after = 0;     // the piece as it stands on the last landing square after the move
    uint8_t nLand = 1;
    uint8_t ncap = 0;
    uint8_t promote = 0; // the piece changes kind, by promotion or by conversion: the trailing `+`
    Sq to() const { return land[nLand - 1]; }
};

inline bool samePath(const Move& a, const Move& b) {
    if (a.from != b.from || a.nLand != b.nLand) return false;
    for (int i = 0; i < a.nLand; ++i)
        if (a.land[i] != b.land[i]) return false;
    return true;
}

using MoveList = std::vector<Move>;

// A valid string that is not canonical, and the index of the move it denotes.
struct Alias {
    Move move;
    uint32_t canonical;
};

std::string moveString(const Move& m);
// The squares of the captured pieces sorted by name, comma separated; "-" if none.
std::string capturesString(const Move& m);
// Number of royals of the side not to move that the move captures.
int royalsCaptured(const Position& pos, const Move& m);
inline bool capturesAllRoyals(const Position& pos, const Move& m) {
    int n = pos.royals[other(pos.stm)];
    return n > 0 && m.ncap >= n && royalsCaptured(pos, m) == n;
}

struct Undo {
    Sq from, to;
    Piece moved;
    uint8_t ncap;
    Sq capSq[3];
    Piece capPiece[3];
};

void makeMove(Position& pos, const Move& m, Undo& u);
void unmakeMove(Position& pos, const Undo& u);

// The legal moves of the side to move: each move once, in its canonical form (7.5).
// The order depends only on the position. With `aliases`, also every other valid string and the
// move it denotes. Royals are not looked at: the caller ends the game (section 6).
void generateLegal(const Position& pos, MoveList& out, std::vector<Alias>* aliases = nullptr);
// Every valid move of the piece on `s` (it must belong to the side to move): one entry per path,
// route variants included, a path possibly more than once.
void generatePieceMoves(const Position& pos, Sq s, MoveList& out);
// The valid move of the side to move with the path of `want` (its start square and landings), if
// there is one: true, and `out` is that move with its captures and the piece after it.
bool findPieceMove(const Position& pos, const Move& want, Move& out);
// True if the side to move has at least one move.
bool hasAnyMove(const Position& pos);

// True if a piece of `att` other than an Emperor has a move that lands on `target`, whatever
// stands on `target` (5.5 rules 3 and 4). `transparent`, if given, is taken to be empty.
bool attackedBy(const Position& pos, Side att, Sq target, Sq transparent = NO_SQ);
// The same by definition: every piece of `att` is asked for its moves. For tests.
bool attackedBySlow(const Position& pos, Side att, Sq target, Sq transparent = NO_SQ);

// True if `attacker` could capture all royals of the other side with one move (section 6, "check").
// False if the other side has no royal. Does not depend on the side to move.
bool canCaptureAllRoyals(const Position& pos, Side attacker);
inline bool inCheck(const Position& pos, Side s) { return canCaptureAllRoyals(pos, other(s)); }
// The same by definition, through full move generation. For tests.
bool canCaptureAllRoyalsSlow(const Position& pos, Side attacker);

// Finds the move a string denotes (any valid string). Returns its index in `legal`, or -1.
int findMove(const MoveList& legal, const std::vector<Alias>& aliases, std::string_view text);

// perft of 7.5: 0 if a side has no royal; moves counted in the sense of 7.5.
uint64_t perft(Position& pos, int depth);

// ---------------------------------------------------------------- game

enum class EndReason { None, RoyalsCaptured, RepetitionDraw, MutualPerpetualDraw, PerpetualCheck, NoLegalMove, MoveLimit };

struct Status {
    bool over = false;
    int winner = -1;                    // SENTE, GOTE, or -1 (draw, or not over)
    EndReason reason = EndReason::None;
    std::string text() const;           // as in golden/games.txt
};

// A game with its history (section 6). The starting position counts as its first occurrence.
//
// Repetition is exact. The hash only selects candidates; an earlier position counts as an
// occurrence of the present one only if the side to move and the whole board are equal. A capture
// cannot be undone (and nothing promotes without one), so no position before the last capture can
// occur again: the game keeps the positions since that capture only, and looks back only that far.
class Game {
public:
    // Replaces the hash that selects the candidates. For tests: a bad hash must not change any result.
    using HashFn = uint64_t (*)(const Position&);

    Position pos;
    explicit Game(const Position& start, HashFn hashFn = nullptr) : pos(start), hashFn_(hashFn) {}
    // State of the game. `limit`: the move limit in plies, negative for none; it counts the plies of
    // this game, whatever the move number of the starting SFEN (section 6). `hasMove`: whether the
    // side to move has a legal move (-1 to let it find out).
    Status status(int64_t limit = -1, int hasMove = -1) const;
    void play(const Move& m);
    uint64_t plies() const { return plies_; }
    bool lastGaveCheck() const { return lastGaveCheck_; }
    // Number of earlier occurrences of the position that `m` leads to. Exact.
    int occurrencesAfter(const Move& m);
    // Number of positions kept: those before each ply since the last capture.
    size_t keptPositions() const { return kept_.size(); }
    // Number of full position comparisons made so far.
    uint64_t comparisons() const { return comparisons_; }

private:
    struct Kept {
        uint64_t key;       // hash of the position before the ply
        int32_t prev;       // the kept position before this one with the same key, or -1
        uint8_t stm;        // side to move in that position; it made the ply
        bool gaveCheck;     // the ply gave check
    };
    uint64_t keyOf(const Position& p) const { return hashFn_ ? hashFn_(p) : p.hash; }
    bool sameAsKept(const Position& p, int32_t i) const;
    // Earlier occurrences of `p` among the kept positions; `first` is the oldest of them.
    int occurrences(const Position& p, int32_t* first) const;

    HashFn hashFn_;
    uint64_t plies_ = 0;
    bool lastGaveCheck_ = false;
    int perPosition_ = 0;                          // pieces on the board in the kept positions
    std::vector<Kept> kept_;
    std::vector<uint32_t> packed_;                 // perPosition_ entries (square << 16 | piece) per kept position
    std::unordered_map<uint64_t, int32_t> last_;   // key -> the most recent kept position with it
    mutable uint64_t comparisons_ = 0;
};

// ---------------------------------------------------------------- mate search (mate.cpp)

// Index of the first legal move that captures all of the opponent's royals, or -1.
int findWinIn1(const Position& pos, const MoveList& legal);
// Index of the first legal move from `start` on that wins in 3 (REPORT.md gives the definition), or -1.
// `pos` is changed and restored. Repetition is not looked at.
int findWinIn3(Position& pos, const MoveList& legal, int start = 0);
// The same by brute force over full move lists. For tests.
int findWinIn3Slow(Position& pos, const MoveList& legal, int start = 0);

// ---------------------------------------------------------------- random numbers

// xoshiro256**, seeded through splitmix64. The same seed gives the same sequence on every platform.
class Rng {
public:
    explicit Rng(uint64_t seed);
    uint64_t next();
    uint64_t below(uint64_t n);   // uniform in [0, n), unbiased
private:
    uint64_t s_[4];
};

uint64_t splitmix64(uint64_t x);

}  // namespace tai
