// Geometry, the move of every kind for both sides, and the two rules objects (one per promotion table).
#include "tai.h"

#include <cstring>
#include <mutex>

#include "movegen_impl.h"
#include "piece_data.inc"

namespace tai {

// Spec 6: the move limit of the rules, from the generated table file (move_limit_plies of the JSON).
const int64_t kMoveLimit = kMoveLimitPliesData;

//                     F   B   L   R  FL  FR  BL  BR      (as seen by Sente; x grows to Sente's right)
const int kDx[8] = {0, 0, -1, 1, -1, 1, -1, 1};
const int kDy[8] = {-1, 1, 0, 0, -1, -1, 1, 1};
const int kOpposite[8] = {1, 0, 3, 2, 7, 6, 5, 4};
const int kPerp[8][2] = {{2, 3}, {2, 3}, {0, 1}, {0, 1}, {6, 5}, {7, 4}, {4, 7}, {5, 6}};
int8_t g_edge[8][NSQ];
int16_t g_delta[8];
LineSeq g_lineSeqs[4][16];
int g_nLineSeqs[4];
const char* const kStartSfen = kStartSfenData;

#ifdef TAI_FIXED_TABLE
Rules g_fixedRules;
#define TAI_DEFAULT_RULES g_fixedRules
#else
#define TAI_DEFAULT_RULES g_rules[0]
#endif

namespace {

MoveTable g_moves[kNumKinds][2];
Rules g_rules[2];
int g_codeIndex[26][26];
std::once_flag g_once;

// Two routes of the move can end on the same square (on some board, from some square) exactly if
// they do on an empty board without edges, because pieces and edges only take routes away.
bool routesCollide(const MoveTable& mt) {
    constexpr int R = 2 * N + 1, C = N;   // offsets up to 2 * (N - 1): a hook move of N - 1 and N - 1 squares
    static thread_local std::vector<uint8_t> grid;
    grid.assign(size_t(R * 2) * size_t(R * 2), 0);
    bool collide = false;
    auto hit = [&](int dx, int dy) {
        uint8_t& g = grid[size_t((dy + 2 * C) * 2 * R + (dx + 2 * C))];
        if (g) collide = true;
        g = 1;
    };
    for (int i = 0; i < mt.nSlide; ++i)
        for (int k = 1; k <= std::min<int>(mt.slideLim[i], N - 1); ++k)
            hit(k * kDx[mt.slideDir[i]], k * kDy[mt.slideDir[i]]);
    for (int i = 0; i < mt.nLeap; ++i) hit(mt.leapDx[i], mt.leapDy[i]);
    for (int d = 0; d < 8; ++d) {
        if (mt.flyMask >> d & 1)
            for (int k = 1; k < N; ++k) hit(k * kDx[d], k * kDy[d]);
        if (mt.hookMask >> d & 1)
            for (int k = 1; k < N; ++k) {
                hit(k * kDx[d], k * kDy[d]);
                for (int e = 0; e < 2; ++e) {
                    int p = kPerp[d][e];
                    for (int j = 1; j < N; ++j) hit(k * kDx[d] + j * kDx[p], k * kDy[d] + j * kDy[p]);
                }
            }
        for (int k = 1; k <= mt.lineN[d]; ++k) hit(k * kDx[d], k * kDy[d]);
    }
    if (mt.lion)
        for (int dy = -2; dy <= 2; ++dy)
            for (int dx = -2; dx <= 2; ++dx)
                if (dx || dy) hit(dx, dy);
    return collide;
}

void buildMoveTable(const KindData& k, Side side, MoveTable& mt) {
    mt = MoveTable();
    auto boardDir = [&](int ownerDir) { return side == SENTE ? ownerDir : kOpposite[ownerDir]; };
    auto reach = [&](int dx, int dy) { mt.jumpReach |= uint64_t(1) << ((dy + 3) * 7 + (dx + 3)); };
    for (int i = 0; i < 8; ++i) {
        int d = boardDir(i);
        if (k.slide[i]) {
            uint8_t lim = uint8_t(std::min<int>(k.slide[i], N));
            mt.slideDir[mt.nSlide] = uint8_t(d);
            mt.slideLim[mt.nSlide] = lim;
            ++mt.nSlide;
            mt.slideLimDir[d] = lim;
        }
        if (k.fly >> i & 1) mt.flyMask |= uint8_t(1 << d);
        if (k.hook >> i & 1) mt.hookMask |= uint8_t(1 << d);
        if (k.line[i]) {
            mt.lineN[d] = k.line[i];
            mt.lineMask |= uint8_t(1 << d);
            for (int j = 1; j <= k.line[i]; ++j) reach(j * kDx[d], j * kDy[d]);
        }
    }
    for (int i = 0; i < k.nLeap; ++i) {
        int right = k.leap[i][0], forward = k.leap[i][1];
        mt.leapDx[mt.nLeap] = int8_t(side == SENTE ? right : -right);
        mt.leapDy[mt.nLeap] = int8_t(side == SENTE ? -forward : forward);
        reach(mt.leapDx[mt.nLeap], mt.leapDy[mt.nLeap]);
        ++mt.nLeap;
    }
    mt.lion = k.lion;
    mt.emperor = k.emperor;
    if (mt.lion)
        for (int dy = -2; dy <= 2; ++dy)
            for (int dx = -2; dx <= 2; ++dx)
                if (dx || dy) reach(dx, dy);
    mt.multi = mt.lion || mt.lineMask;
    mt.far = mt.hookMask || mt.flyMask;
    mt.dedupe = routesCollide(mt);
}

struct CountSink {
    int n = 0;
    void land(Sq, Piece) { ++n; }
};

void buildRules(PromotionTable table, Rules& R) {
    R = Rules();
    R.table = table;
    R.name = table == PromotionTable::Default ? "default" : "enwiki";
    Piece empty[NSQ] = {};
    for (int c = 0; c < kNumCodes; ++c) {
        const CodeData& cd = kCodeData[c];
        int promoKind = table == PromotionTable::Default ? cd.promo : cd.promoEn;
        if (promoKind >= 0) ++R.promotingKinds;
        for (int s = 0; s < 2; ++s) {
            Side side = Side(s);
            Piece plain = makePiece(side, c * 2), plus = makePiece(side, c * 2 + 1);
            Piece teaching = makePiece(side, kCodeDV * 2 + 1), buddhist = makePiece(side, kCodeDS * 2 + 1);
            for (int prom = 0; prom < 2; ++prom) {
                Piece p = prom ? plus : plain;
                char* t = R.token[p];
                if (prom) *t++ = '+';
                *t++ = side == SENTE ? cd.sfen[0] : char(cd.sfen[0] + 32);
                *t++ = side == SENTE ? cd.sfen[1] : char(cd.sfen[1] + 32);
                *t = 0;
                R.conv[0][p] = R.conv[1][p] = R.conv[2][p] = p;
                if (prom && promoKind < 0) continue;   // the notation does not exist under this table
                R.valid[p] = true;
                int kind = prom ? promoKind : c;
                R.kind[p] = int16_t(kind);
                R.mv[p] = &g_moves[kind][s];
                R.royal[p] = prom ? cd.royalPromoted : cd.royal;
                R.emperor[p] = g_moves[kind][s].emperor;
                R.convClass[p] = c == kCodeDV ? 1 : c == kCodeDS ? 2 : 0;
                // Section 4: compulsory promotion on a capture. 5.6: conversion replaces it, except
                // for the royals, which stay as they are, and for the piece that promotes to a
                // royal (the Drunk elephant), which promotes as on any capture.
                bool canPromote = !prom && promoKind >= 0;
                Piece promoted = canPromote ? plus : p;
                bool exempt = R.royal[p] || (canPromote && cd.royalPromoted);
                R.conv[0][p] = promoted;
                R.conv[1][p] = exempt ? promoted : teaching;
                R.conv[2][p] = exempt ? promoted : buddhist;
                if (R.emperor[p]) {
                    R.mobility[p] = NSQ - 1;
                } else {
                    CountSink sink;
                    SeenSet seen;
                    DedupeSink<CountSink> ds{sink, seen, true};
                    seen.next();
                    genSingles(empty, *R.mv[p], side, makeSq(N / 2, N / 2), ds);
                    R.mobility[p] = int16_t(sink.n);
                }
            }
        }
    }
}

void build() {
    for (int d = 0; d < 8; ++d) {
        g_delta[d] = int16_t(kDy[d] * N + kDx[d]);
        for (int s = 0; s < NSQ; ++s) {
            int x = sqX(Sq(s)), y = sqY(Sq(s)), n = 0;
            while (true) {
                x += kDx[d];
                y += kDy[d];
                if (x < 0 || x >= N || y < 0 || y >= N) break;
                ++n;
            }
            g_edge[d][s] = int8_t(n);
        }
    }
    for (int n = 2; n <= 3; ++n) {
        const char* const* seqs = n == 2 ? kLine2 : kLine3;
        int count = n == 2 ? kNLine2 : kNLine3;
        g_nLineSeqs[n] = count;
        for (int i = 0; i < count; ++i) {
            LineSeq& q = g_lineSeqs[n][i];
            q.n = uint8_t(std::strlen(seqs[i]));
            for (int j = 0; j < q.n; ++j) q.d[j] = uint8_t(seqs[i][j] - '0');
        }
    }
    for (int k = 0; k < kNumKinds; ++k)
        for (int s = 0; s < 2; ++s) buildMoveTable(kKindData[k], Side(s), g_moves[k][s]);
    for (auto& row : g_codeIndex)
        for (int& v : row) v = -1;
    for (int c = 0; c < kNumCodes; ++c) g_codeIndex[kCodeData[c].sfen[0] - 'A'][kCodeData[c].sfen[1] - 'A'] = c;
    buildRules(PromotionTable::Default, TAI_DEFAULT_RULES);
    buildRules(PromotionTable::EnWiki, g_rules[1]);
}

}  // namespace

const Rules& rulesFor(PromotionTable t) {
    std::call_once(g_once, build);
    return t == PromotionTable::Default ? TAI_DEFAULT_RULES : g_rules[1];
}

bool parsePromotionTable(std::string_view name, PromotionTable& out) {
    if (name == "default") {
        out = PromotionTable::Default;
        return true;
    }
    if (name == "enwiki" || name == "en") {
        out = PromotionTable::EnWiki;
        return true;
    }
    return false;
}

const char* kindName(int kind) { return kind >= 0 && kind < kNumKinds ? kKindData[kind].name : ""; }

std::string squareName(Sq s) {
    std::string out = std::to_string(N - sqX(s));
    out += char('a' + sqY(s));
    return out;
}

bool parseSquare(std::string_view text, Sq& out) {
    size_t i = 0;
    int file = 0;
    if (text.empty() || text[0] == '0') return false;
    while (i < text.size() && text[i] >= '0' && text[i] <= '9') {
        file = file * 10 + (text[i] - '0');
        if (file > N) return false;
        ++i;
    }
    if (i == 0 || i + 1 != text.size()) return false;
    int rank = text[i] - 'a';
    if (file < 1 || rank < 0 || rank >= N) return false;
    out = makeSq(N - file, rank);
    return true;
}

Piece pieceFromToken(const Rules& R, std::string_view token) {
    bool prom = !token.empty() && token[0] == '+';
    if (prom) token.remove_prefix(1);
    if (token.size() != 2) return 0;
    char a = token[0], b = token[1];
    Side side;
    if (a >= 'A' && a <= 'Z' && b >= 'A' && b <= 'Z') {
        side = SENTE;
    } else if (a >= 'a' && a <= 'z' && b >= 'a' && b <= 'z') {
        side = GOTE;
        a = char(a - 32);
        b = char(b - 32);
    } else {
        return 0;
    }
    std::call_once(g_once, build);
    int c = g_codeIndex[a - 'A'][b - 'A'];
    if (c < 0) return 0;
    Piece p = makePiece(side, c * 2 + (prom ? 1 : 0));
    return R.valid[p] ? p : 0;
}

// Code index of two upper-case letters, or -1. For the SFEN reader, which reports an unknown code
// and a `+` on a code that cannot promote as different errors.
int codeIndexOf(char a, char b) {
    std::call_once(g_once, build);
    if (a < 'A' || a > 'Z' || b < 'A' || b > 'Z') return -1;
    return g_codeIndex[a - 'A'][b - 'A'];
}

}  // namespace tai
