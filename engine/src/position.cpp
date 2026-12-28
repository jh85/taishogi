// Position, hash, make/unmake, the SFEN reader and writer (7.1 to 7.4), move strings (7.5).
#include <algorithm>
#include <cstring>

#include "movegen_impl.h"
#include "tai.h"

namespace tai {

uint64_t splitmix64(uint64_t x) {
    x += 0x9E3779B97F4A7C15ull;
    x = (x ^ (x >> 30)) * 0xBF58476D1CE4E5B9ull;
    x = (x ^ (x >> 27)) * 0x94D049BB133111EBull;
    return x ^ (x >> 31);
}

Rng::Rng(uint64_t seed) {
    for (auto& s : s_) {
        seed = splitmix64(seed);
        s = seed;
    }
}

uint64_t Rng::next() {
    auto rotl = [](uint64_t x, int k) { return (x << k) | (x >> (64 - k)); };
    uint64_t result = rotl(s_[1] * 5, 7) * 9;
    uint64_t t = s_[1] << 17;
    s_[2] ^= s_[0];
    s_[3] ^= s_[1];
    s_[1] ^= s_[2];
    s_[0] ^= s_[3];
    s_[2] ^= t;
    s_[3] = rotl(s_[3], 45);
    return result;
}

uint64_t Rng::below(uint64_t n) {
    if (n <= 1) return 0;
    uint64_t limit = UINT64_MAX - UINT64_MAX % n;
    uint64_t v;
    do {
        v = next();
    } while (v >= limit);
    return v % n;
}

const uint64_t kZobristSide = 0x5B2C9D3A61F0E847ull;

uint64_t zobristPiece(Piece p, Sq s) { return splitmix64((uint64_t(p) << 20) ^ uint64_t(s) ^ 0xA5A5000000000000ull); }

void Position::clear() {
    std::memset(board, 0, sizeof board);
    std::memset(occ, 0, sizeof occ);
    std::memset(royalOcc, 0, sizeof royalOcc);
    std::memset(multiOcc, 0, sizeof multiOcc);
    std::memset(farOcc, 0, sizeof farOcc);
    royals[0] = royals[1] = 0;
    pieces[0] = pieces[1] = 0;
    stm = SENTE;
    hash = 0;
}

void Position::put(Sq s, Piece p) {
    const Rules& R = rules();
    Side side = sideOf(p);
    int y = sqY(s);
    uint32_t bit = uint32_t(1) << sqX(s);
    board[s] = p;
    occ[side][y] |= bit;
    ++pieces[side];
    if (R.royal[p]) {
        royalOcc[side][y] |= bit;
        ++royals[side];
    }
    const MoveTable& mt = *R.mv[p];
    if (mt.multi) multiOcc[side][y] |= bit;
    if (mt.far) farOcc[side][y] |= bit;
    hash ^= zobristPiece(p, s);
}

void Position::remove(Sq s) {
    const Rules& R = rules();
    Piece p = board[s];
    Side side = sideOf(p);
    int y = sqY(s);
    uint32_t bit = uint32_t(1) << sqX(s);
    board[s] = 0;
    occ[side][y] &= ~bit;
    --pieces[side];
    if (R.royal[p]) {
        royalOcc[side][y] &= ~bit;
        --royals[side];
    }
    multiOcc[side][y] &= ~bit;
    farOcc[side][y] &= ~bit;
    hash ^= zobristPiece(p, s);
}

uint64_t Position::computeHash() const {
    uint64_t h = stm == GOTE ? kZobristSide : 0;
    for (int s = 0; s < NSQ; ++s)
        if (board[s]) h ^= zobristPiece(board[s], Sq(s));
    return h;
}

void makeMove(Position& pos, const Move& m, Undo& u) {
    u.from = m.from;
    u.to = m.to();
    u.moved = pos.board[m.from];
    u.ncap = m.ncap;
    for (int i = 0; i < m.ncap; ++i) {
        u.capSq[i] = m.cap[i];
        u.capPiece[i] = pos.board[m.cap[i]];
        pos.remove(m.cap[i]);
    }
    pos.remove(m.from);
    pos.put(u.to, m.after);
    pos.stm = other(pos.stm);
    pos.hash ^= kZobristSide;
}

void unmakeMove(Position& pos, const Undo& u) {
    pos.stm = other(pos.stm);
    pos.hash ^= kZobristSide;
    pos.remove(u.to);
    pos.put(u.from, u.moved);
    for (int i = 0; i < u.ncap; ++i) pos.put(u.capSq[i], u.capPiece[i]);
}

int royalsCaptured(const Position& pos, const Move& m) {
    const Rules& R = pos.rules();
    int n = 0;
    for (int i = 0; i < m.ncap; ++i) n += R.royal[pos.board[m.cap[i]]];
    return n;
}

// ---------------------------------------------------------------- SFEN

namespace {

// Length in bytes of the UTF-8 character that starts at text[i] (1 for a byte that starts none).
size_t charLen(std::string_view text, size_t i) {
    unsigned char c = static_cast<unsigned char>(text[i]);
    size_t n = c < 0x80 ? 1 : c < 0xC0 ? 1 : c < 0xE0 ? 2 : c < 0xF0 ? 3 : 4;
    return std::min(n, text.size() - i);
}

bool isDigit(char c) { return c >= '0' && c <= '9'; }

std::vector<std::string_view> splitOn(std::string_view text, char sep) {
    std::vector<std::string_view> out;
    size_t start = 0;
    for (size_t i = 0; i <= text.size(); ++i) {
        if (i == text.size() || text[i] == sep) {
            out.push_back(text.substr(start, i - start));
            start = i + 1;
        }
    }
    return out;
}

struct RankToken {
    int empties;   // > 0: a run of empty squares; 0: a piece
    Piece piece;
};

}  // namespace

std::string addToNumber(std::string_view decimal, uint64_t k) {
    std::string a(decimal.rbegin(), decimal.rend());
    std::string b = std::to_string(k);
    std::reverse(b.begin(), b.end());
    std::string out;
    int carry = 0;
    for (size_t i = 0; i < std::max(a.size(), b.size()) || carry; ++i) {
        int v = carry + (i < a.size() ? a[i] - '0' : 0) + (i < b.size() ? b[i] - '0' : 0);
        out.push_back(char('0' + v % 10));
        carry = v / 10;
    }
    while (out.size() > 1 && out.back() == '0') out.pop_back();
    std::reverse(out.begin(), out.end());
    return out;
}

// The move number as the Lean model reads it: the fourth of the fields that are not empty, if it is
// a natural number (digits, with single underscores allowed between digits), and 1 otherwise.
static std::string moveNumberOf(std::string_view line) {
    int field = 0;
    std::string_view fourth;
    for (std::string_view f : splitOn(line, ' ')) {
        if (f.empty()) continue;
        if (++field == 4) {
            fourth = f;
            break;
        }
    }
    if (fourth.empty()) return "1";
    std::string digits;
    bool lastUnderscore = true;   // an underscore may not come first
    for (char c : fourth) {
        if (isDigit(c)) {
            digits.push_back(c);
            lastUnderscore = false;
        } else if (c == '_' && !lastUnderscore) {
            lastUnderscore = true;
        } else {
            return "1";
        }
    }
    if (lastUnderscore) return "1";
    size_t nz = digits.find_first_not_of('0');
    return nz == std::string::npos ? "0" : digits.substr(nz);
}

std::string loadSfen(std::string_view text, Position& pos, std::string* moveNumber, bool allowTerminal) {
    const Rules& R = pos.rules();
    pos.clear();
    // 7.1: exactly four fields, separated by single spaces
    std::vector<std::string_view> fields = splitOn(text, ' ');
    if (fields.size() != 4) return "expected 4 fields, found " + std::to_string(fields.size());
    std::vector<std::string_view> rows = splitOn(fields[0], '/');
    if (int(rows.size()) != N) return "expected " + std::to_string(N) + " ranks, found " + std::to_string(rows.size());
    std::vector<RankToken> toks;
    for (int y = 0; y < N; ++y) {
        std::string_view row = rows[size_t(y)];
        toks.clear();
        size_t i = 0;
        while (i < row.size()) {
            char c = row[i];
            if (isDigit(c)) {
                // digits that follow each other are one number (7.1); no leading zero (7.3)
                if (c == '0') return "run of empty squares with a leading zero";
                int n = 0;
                while (i < row.size() && isDigit(row[i])) {
                    n = std::min(n * 10 + (row[i] - '0'), 1000000);
                    ++i;
                }
                toks.push_back({n, 0});
                continue;
            }
            bool prom = c == '+';
            if (prom) ++i;
            if (i >= row.size()) return "truncated piece code";
            size_t la = charLen(row, i);
            if (i + la >= row.size()) return "truncated piece code";
            size_t lb = charLen(row, i + la);
            std::string_view a = row.substr(i, la), b = row.substr(i + la, lb);
            std::string shown = "'" + std::string(a) + std::string(b) + "'";
            auto upper = [](std::string_view s) { return s.size() == 1 && s[0] >= 'A' && s[0] <= 'Z'; };
            auto lower = [](std::string_view s) { return s.size() == 1 && s[0] >= 'a' && s[0] <= 'z'; };
            Side side;
            if (upper(a) && upper(b))
                side = SENTE;
            else if (lower(a) && lower(b))
                side = GOTE;
            else
                return "bad piece letters " + shown;
            int code = side == SENTE ? codeIndexOf(a[0], b[0]) : codeIndexOf(char(a[0] - 32), char(b[0] - 32));
            if (code < 0) return "unknown code " + shown;
            Piece p = makePiece(side, code * 2 + (prom ? 1 : 0));
            if (!R.valid[p]) return "'+' on a code that cannot promote: " + shown;
            toks.push_back({0, p});
            i += la + lb;
        }
        int left = N;   // squares of the rank not yet written
        std::string rank(1, char('a' + y));
        for (const RankToken& t : toks) {
            if (t.empties) {
                if (t.empties > left) return "rank " + rank + " is too long";
                left -= t.empties;
            } else {
                if (left < 1) return "rank " + rank + " is too long";
                pos.put(makeSq(N - left, y), t.piece);
                --left;
            }
        }
        if (left != 0) return "rank " + rank + " does not add up to " + std::to_string(N) + " squares";
    }
    if (fields[1] == "b")
        pos.stm = SENTE;
    else if (fields[1] == "w")
        pos.stm = GOTE;
    else
        return "bad side to move '" + std::string(fields[1]) + "'";
    if (pos.stm == GOTE) pos.hash ^= kZobristSide;
    // 7.1: the third field and the move number are not looked at
    if (moveNumber) *moveNumber = moveNumberOf(text);
    if (!allowTerminal) {
        if (pos.royals[SENTE] == 0) return "Sente has no royal (\xC2\xA7" "7.3)";
        if (pos.royals[GOTE] == 0) return "Gote has no royal (\xC2\xA7" "7.3)";
    }
    return "";
}

std::string boardSfen(const Position& pos) {
    const Rules& R = pos.rules();
    std::string out;
    out.reserve(800);
    for (int y = 0; y < N; ++y) {
        if (y) out += '/';
        int run = 0;
        for (int x = 0; x < N; ++x) {
            Piece p = pos.board[makeSq(x, y)];
            if (!p) {
                ++run;
                continue;
            }
            if (run) out += std::to_string(run);
            run = 0;
            out += R.token[p];
        }
        if (run) out += std::to_string(run);
    }
    return out;
}

std::string toSfen(const Position& pos, std::string_view moveNumber) {
    std::string out = boardSfen(pos);
    out += pos.stm == SENTE ? " b - " : " w - ";
    out += moveNumber;
    return out;
}

// ---------------------------------------------------------------- move strings

std::string moveString(const Move& m) {
    std::string out = squareName(m.from);
    for (int i = 0; i < m.nLand; ++i) out += squareName(m.land[i]);
    if (m.promote) out += '+';
    return out;
}

std::string capturesString(const Move& m) {
    if (!m.ncap) return "-";
    std::vector<std::string> names;
    for (int i = 0; i < m.ncap; ++i) names.push_back(squareName(m.cap[i]));
    std::sort(names.begin(), names.end());
    std::string out;
    for (size_t i = 0; i < names.size(); ++i) {
        if (i) out += ',';
        out += names[i];
    }
    return out;
}

// A move string as the Lean model splits it: an optional trailing `+`, then squares, each a run of
// digits without a leading zero followed by one lower-case letter; at least two squares.
static bool parseMoveText(std::string_view text, Move& m) {
    m = Move();
    if (!text.empty() && text.back() == '+') {
        m.promote = 1;
        text.remove_suffix(1);
    }
    Sq sqs[4];
    int n = 0;
    size_t i = 0;
    while (i < text.size()) {
        size_t j = i;
        while (j < text.size() && isDigit(text[j])) ++j;
        if (j == i || j >= text.size() || text[j] < 'a' || text[j] > 'z') return false;
        if (n == 4) return false;
        if (!parseSquare(text.substr(i, j + 1 - i), sqs[n])) return false;
        ++n;
        i = j + 1;
    }
    if (n < 2) return false;
    m.from = sqs[0];
    m.nLand = uint8_t(n - 1);
    for (int k = 1; k < n; ++k) m.land[k - 1] = sqs[k];
    return true;
}

int findMove(const MoveList& legal, const std::vector<Alias>& aliases, std::string_view text) {
    Move want;
    if (!parseMoveText(text, want)) return -1;
    for (size_t i = 0; i < legal.size(); ++i)
        if (legal[i].promote == want.promote && samePath(legal[i], want)) return int(i);
    for (const Alias& a : aliases)
        if (a.move.promote == want.promote && samePath(a.move, want)) return int(a.canonical);
    return -1;
}

}  // namespace tai
