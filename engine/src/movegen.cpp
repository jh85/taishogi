// Legal moves in the sense of 7.5, the Emperor's test (5.5), the check test (section 6), perft.
#include <bit>
#include <cstdlib>
#include <cstring>

#include "movegen_impl.h"
#include "tai.h"

namespace tai {

namespace {

struct Scratch {
    SeenSet seen;
    uint32_t singleIdx[NSQ];
    uint8_t defended[NSQ];
    std::vector<Move> cands, globals;
    std::vector<int> group, best;
};
thread_local Scratch t_scratch;

// Compares two move strings byte by byte (7.5, "ASCII order") without building std::strings.
int compareStrings(const Move& a, const Move& b) {
    auto write = [](const Move& m, char* buf) {
        char* p = buf;
        auto sq = [&](Sq s) {
            int file = N - sqX(s);
            if (file >= 10) *p++ = char('0' + file / 10);
            *p++ = char('0' + file % 10);
            *p++ = char('a' + sqY(s));
        };
        sq(m.from);
        for (int i = 0; i < m.nLand; ++i) sq(m.land[i]);
        if (m.promote) *p++ = '+';
        *p = 0;
    };
    char sa[16], sb[16];
    write(a, sa);
    write(b, sb);
    return std::strcmp(sa, sb);
}

// 7.5: the fewest landings, and among those the string that comes first in ASCII order.
bool better(const Move& a, const Move& b) {
    if (a.nLand != b.nLand) return a.nLand < b.nLand;
    return compareStrings(a, b) < 0;
}

bool sameCaptures(const Move& a, const Move& b) {
    if (a.ncap != b.ncap) return false;
    for (int i = 0; i < a.ncap; ++i) {
        bool found = false;
        for (int j = 0; j < b.ncap; ++j) found |= a.cap[i] == b.cap[j];
        if (!found) return false;
    }
    return true;
}

// The move of piece p from `from` along a path of forEachMultiPath: captures at the first landing
// on each square, promotion and conversion at the end (section 4; 5.6: the one captured last
// decides). False if the path goes on after the capture of the last royal (section 6): then it is
// not a move.
inline bool buildMultiMove(const Position& pos, const Rules& R, Sq from, Piece p, const Sq* path, int n,
                           int oppRoyals, Move& m) {
    m.from = from;
    m.nLand = uint8_t(n);
    m.ncap = 0;
    int cls = 0, royals = 0;
    for (int i = 0; i < n; ++i) {
        Sq q = path[i];
        m.land[i] = q;
        Piece t = q == from ? Piece(0) : pos.board[q];
        if (t) {
            bool again = false;
            for (int j = 0; j < m.ncap; ++j) again |= m.cap[j] == q;
            if (!again) {
                m.cap[m.ncap++] = q;
                if (R.convClass[t]) cls = R.convClass[t];
                royals += R.royal[t];
            }
        }
        if (i + 1 < n && oppRoyals > 0 && royals == oppRoyals) return false;
    }
    m.after = m.ncap ? R.conv[cls][p] : p;
    m.promote = m.after != p;
    return true;
}

struct LegalSink {
    const Rules& R;
    MoveList& out;
    uint32_t* singleIdx;   // null unless the index of each destination's move is wanted
    Sq from;
    Piece p;
    void land(Sq to, Piece target) {
        Move m;
        m.from = from;
        m.land[0] = to;
        m.nLand = 1;
        if (target) {
            m.ncap = 1;
            m.cap[0] = to;
            m.after = R.conv[R.convClass[target]][p];
            m.promote = m.after != p;
        } else {
            m.after = p;
        }
        if (singleIdx) singleIdx[to] = uint32_t(out.size());
        out.push_back(m);
    }
};

struct DefendedSink {
    uint8_t* map;
    void land(Sq, Piece) {}
    void own(Sq to) { map[to] = 1; }
};

// 5.5 rule 3, for every capture of the Emperor on `empFrom` at once: map[q] is set for every piece
// of `defenders` on q on which another piece of `defenders`, not an Emperor, could land if the
// Emperor had left its square and stood on q instead. Standing on q, the Emperor blocks what the
// captured piece blocked, so only its start square changes.
void buildDefended(const Position& pos, Side defenders, Sq empFrom, uint8_t* map) {
    const Rules& R = pos.rules();
    Piece board[NSQ];
    std::memcpy(board, pos.board, sizeof board);
    board[empFrom] = 0;
    std::memset(map, 0, NSQ);
    DefendedSink sink{map};
    for (int y = 0; y < N; ++y) {
        uint32_t bits = pos.occ[defenders][y];
        while (bits) {
            int x = std::countr_zero(bits);
            bits &= bits - 1;
            Sq s = makeSq(x, y);
            const MoveTable& mt = *R.mv[board[s]];
            if (mt.emperor) continue;
            genSingles(board, mt, defenders, s, sink);
        }
    }
}

// 5.5: every empty square; every enemy piece that passes the test; never the Emperor's own square.
template <class F>
inline void forEachEmperorMove(const Position& pos, Sq from, Piece p, uint8_t* defended, F&& f) {
    Side us = sideOf(p);
    bool haveMap = false;
    for (int s = 0; s < NSQ; ++s) {
        Piece t = pos.board[s];
        if (!t) {
            f(Sq(s), Piece(0));
            continue;
        }
        if (sideOf(t) == us) continue;
        if (!haveMap) {
            buildDefended(pos, other(us), from, defended);
            haveMap = true;
        }
        if (!defended[s]) f(Sq(s), t);
    }
}

// Sorts the candidates into moves (7.5: same result, same move), puts the canonical one of each
// into `out` and the others into `aliases`. `sameResult` tells whether two candidates are one move.
template <class Same>
void resolve(std::vector<Move>& cands, Scratch& sc, MoveList& out, std::vector<Alias>* aliases, Same&& sameResult) {
    if (cands.empty()) return;
    sc.group.assign(cands.size(), 0);
    sc.best.clear();
    for (size_t i = 0; i < cands.size(); ++i) {
        size_t g = 0;
        for (; g < sc.best.size(); ++g)
            if (sameResult(cands[size_t(sc.best[g])], cands[i])) break;
        if (g == sc.best.size())
            sc.best.push_back(int(i));
        else if (better(cands[i], cands[size_t(sc.best[g])]))
            sc.best[g] = int(i);
        sc.group[i] = int(g);
    }
    size_t base = out.size();
    for (int b : sc.best) out.push_back(cands[size_t(b)]);
    if (aliases)
        for (size_t i = 0; i < cands.size(); ++i) {
            size_t g = size_t(sc.group[i]);
            if (!samePath(cands[i], cands[size_t(sc.best[g])])) aliases->push_back({cands[i], uint32_t(base + g)});
        }
}

}  // namespace

void generateLegal(const Position& pos, MoveList& out, std::vector<Alias>* aliases) {
    out.clear();
    if (aliases) aliases->clear();
    const Rules& R = pos.rules();
    Side us = pos.stm, them = other(us);
    int oppRoyals = pos.royals[them];
    Scratch& sc = t_scratch;
    sc.globals.clear();
    for (int y = 0; y < N; ++y) {
        uint32_t bits = pos.occ[us][y];
        while (bits) {
            int x = std::countr_zero(bits);
            bits &= bits - 1;
            Sq from = makeSq(x, y);
            Piece p = pos.board[from];
            const MoveTable& mt = *R.mv[p];
            LegalSink sink{R, out, aliases && mt.multi ? sc.singleIdx : nullptr, from, p};
            if (mt.emperor) {
                forEachEmperorMove(pos, from, p, sc.defended, [&](Sq to, Piece target) { sink.land(to, target); });
                continue;
            }
            // Moves of one landing: each destination is one move, and its string is canonical.
            sc.seen.next();
            DedupeSink<LegalSink> ds{sink, sc.seen, mt.dedupe};
            genSingles(pos.board, mt, us, from, ds);
            if (!mt.multi) continue;
            // Moves of two or three landings. Three cases (7.5):
            // - nothing is captured before the last landing, and the piece does not end where it
            //   started: the same move as the single landing on that square, which has fewer landings;
            // - the piece ends where it started, unchanged in kind: the board changes only by the
            //   captures, so the move is the same whichever piece makes it (a pass, or igui by a
            //   piece that does not promote); settled over the whole position at the end;
            // - otherwise the start square, the end square, the piece after the move and the set of
            //   captured squares are visible in the result, and the canonical string is chosen
            //   among the paths of this piece.
            sc.cands.clear();
            forEachMultiPath(pos.board, mt, us, from, [&](const Sq* path, int n) {
                Move m;
                if (!buildMultiMove(pos, R, from, p, path, n, oppRoyals, m)) return;
                Sq to = m.to();
                if (to != from && (m.ncap == 0 || (m.ncap == 1 && m.cap[0] == to))) {
                    if (aliases) aliases->push_back({m, sc.singleIdx[to]});
                    return;
                }
                if (to == from && !m.promote)
                    sc.globals.push_back(m);
                else
                    sc.cands.push_back(m);
            });
            resolve(sc.cands, sc, out, aliases, [](const Move& a, const Move& b) {
                return a.to() == b.to() && a.after == b.after && sameCaptures(a, b);
            });
        }
    }
    resolve(sc.globals, sc, out, aliases, [](const Move& a, const Move& b) { return sameCaptures(a, b); });
}

void generatePieceMoves(const Position& pos, Sq s, MoveList& out) {
    const Rules& R = pos.rules();
    Piece p = pos.board[s];
    if (!p) return;
    Side us = sideOf(p);
    const MoveTable& mt = *R.mv[p];
    Scratch& sc = t_scratch;
    LegalSink sink{R, out, nullptr, s, p};
    if (mt.emperor) {
        forEachEmperorMove(pos, s, p, sc.defended, [&](Sq to, Piece target) { sink.land(to, target); });
        return;
    }
    sc.seen.next();
    DedupeSink<LegalSink> ds{sink, sc.seen, mt.dedupe};
    genSingles(pos.board, mt, us, s, ds);
    if (!mt.multi) return;
    int oppRoyals = pos.royals[other(us)];
    forEachMultiPath(pos.board, mt, us, s, [&](const Sq* path, int n) {
        Move m;
        if (buildMultiMove(pos, R, s, p, path, n, oppRoyals, m)) out.push_back(m);
    });
}

bool findPieceMove(const Position& pos, const Move& want, Move& out) {
    const Rules& R = pos.rules();
    Piece p = pos.board[want.from];
    if (!p || sideOf(p) != pos.stm) return false;
    Side us = pos.stm;
    const MoveTable& mt = *R.mv[p];
    if (want.nLand == 1) {
        Sq to = want.land[0];
        Piece target = pos.board[to];
        if (to == want.from || (target && sideOf(target) == us)) return false;
        if (mt.emperor) {
            // 5.5: an empty square, or a piece that no other piece of its side could recapture on
            if (target && attackedBy(pos, other(us), to, want.from)) return false;
        } else {
            struct FindSink {
                Sq to;
                bool found = false;
                void land(Sq s, Piece) { found |= s == to; }
            } sink{to};
            genSingles(pos.board, mt, us, want.from, sink);
            if (!sink.found) return false;
        }
        LegalSink make{R, t_scratch.cands, nullptr, want.from, p};
        t_scratch.cands.clear();
        make.land(to, target);
        out = t_scratch.cands[0];
        return true;
    }
    if (!mt.multi) return false;
    bool found = false;
    int oppRoyals = pos.royals[other(us)];
    forEachMultiPath(pos.board, mt, us, want.from, [&](const Sq* path, int n) {
        if (found || n != want.nLand) return;
        for (int i = 0; i < n; ++i)
            if (path[i] != want.land[i]) return;
        found = buildMultiMove(pos, R, want.from, p, path, n, oppRoyals, out);
    });
    return found;
}

bool hasAnyMove(const Position& pos) {
    const Rules& R = pos.rules();
    Side us = pos.stm;
    struct AnySink {
        bool any = false;
        void land(Sq, Piece) { any = true; }
    } sink;
    // A move of several landings begins with a landing that is a move by itself, so moves of one
    // landing decide, and the Emperor's moves.
    for (int y = 0; y < N; ++y) {
        uint32_t bits = pos.occ[us][y];
        while (bits) {
            int x = std::countr_zero(bits);
            bits &= bits - 1;
            Sq from = makeSq(x, y);
            Piece p = pos.board[from];
            const MoveTable& mt = *R.mv[p];
            if (mt.emperor) {
                if (pos.pieces[0] + pos.pieces[1] < NSQ) return true;   // an empty square
                forEachEmperorMove(pos, from, p, t_scratch.defended, [&](Sq, Piece) { sink.any = true; });
            } else {
                genSingles(pos.board, mt, us, from, sink);
            }
            if (sink.any) return true;
        }
    }
    return false;
}

// ---------------------------------------------------------------- attacks and check

bool attackedBy(const Position& pos, Side att, Sq target, Sq transparent) {
    const Rules& R = pos.rules();
    const Piece* board = pos.board;
    int tx = sqX(target), ty = sqY(target);
    // 1. Moves that do not care what stands in between: leaps, the lion's 24 squares, the single
    //    landings of a line move. They come from at most 3 squares away.
    {
        int lo = std::max(0, tx - 3), hi = std::min(N - 1, tx + 3);
        uint32_t window = ((uint32_t(1) << (hi - lo + 1)) - 1) << lo;
        for (int y = std::max(0, ty - 3); y <= std::min(N - 1, ty + 3); ++y) {
            uint32_t bits = pos.occ[att][y] & window;
            while (bits) {
                int x = std::countr_zero(bits);
                bits &= bits - 1;
                Sq s = makeSq(x, y);
                if (s == target) continue;
                if (R.mv[board[s]]->jumpReach >> ((ty - y + 3) * 7 + (tx - x + 3)) & 1) return true;
            }
        }
    }
    // 2. Slides: the first piece seen from the target in each direction.
    for (int d = 0; d < 8; ++d) {
        Sq s = target;
        int back = kOpposite[d];
        for (int k = 1; k <= g_edge[d][target]; ++k) {
            s = Sq(s + g_delta[d]);
            Piece p = board[s];
            if (!p || s == transparent) continue;
            if (sideOf(p) == att && R.mv[p]->slideLimDir[back] >= k) return true;
            break;
        }
    }
    // 3. Hook moves and flying slides.
    auto empty = [&](Sq s) { return !board[s] || s == transparent; };
    for (int y = 0; y < N; ++y) {
        uint32_t bits = pos.farOcc[att][y];
        while (bits) {
            int x = std::countr_zero(bits);
            bits &= bits - 1;
            Sq s = makeSq(x, y);
            if (s == target) continue;
            const MoveTable& mt = *R.mv[board[s]];
            int dx = tx - x, dy = ty - y;
            for (int d = 0; d < 8; ++d) {
                bool fly = mt.flyMask >> d & 1, hook = mt.hookMask >> d & 1;
                if (!fly && !hook) continue;
                // target = s + i * d + j * p with p at right angles to d: i and j are fixed by the target
                int norm = kDx[d] * kDx[d] + kDy[d] * kDy[d];
                int num = dx * kDx[d] + dy * kDy[d];
                if (num <= 0 || num % norm) continue;
                int i = num / norm;
                int rx = dx - i * kDx[d], ry = dy - i * kDy[d];
                if (rx == 0 && ry == 0) {
                    if (fly) return true;   // 5.4: everything in between is jumped
                    bool clear = true;
                    Sq q = s;
                    for (int k = 1; k < i && clear; ++k) {
                        q = Sq(q + g_delta[d]);
                        clear = empty(q);
                    }
                    if (clear) return true;
                    continue;
                }
                if (!hook || i > g_edge[d][s]) continue;
                for (int e = 0; e < 2; ++e) {
                    int p = kPerp[d][e];
                    int pnum = rx * kDx[p] + ry * kDy[p];
                    if (pnum <= 0 || pnum % norm) continue;
                    int j = pnum / norm;
                    if (rx != j * kDx[p] || ry != j * kDy[p]) continue;
                    // the way to the corner, the corner itself, and the way from the corner must be empty
                    bool clear = true;
                    Sq q = s;
                    for (int k = 1; k <= i && clear; ++k) {
                        q = Sq(q + g_delta[d]);
                        clear = empty(q);
                    }
                    for (int k = 1; k < j && clear; ++k) {
                        q = Sq(q + g_delta[p]);
                        clear = empty(q);
                    }
                    if (clear) return true;
                }
            }
        }
    }
    return false;
}

bool attackedBySlow(const Position& pos, Side att, Sq target, Sq transparent) {
    const Rules& R = pos.rules();
    Piece board[NSQ];
    std::memcpy(board, pos.board, sizeof board);
    if (transparent != NO_SQ) board[transparent] = 0;
    struct Sink {
        Sq target;
        bool hit = false;
        void land(Sq to, Piece) { hit |= to == target; }
        void own(Sq to) { hit |= to == target; }
    } sink{target};
    for (int s = 0; s < NSQ; ++s) {
        Piece p = board[s];
        if (!p || sideOf(p) != att || s == target || R.mv[p]->emperor) continue;
        genSingles(board, *R.mv[p], att, Sq(s), sink);
        if (sink.hit) return true;
    }
    return false;
}

bool canCaptureAllRoyals(const Position& pos, Side att) {
    const Rules& R = pos.rules();
    Side vic = other(att);
    int n = pos.royals[vic];
    if (n == 0) return false;
    if (n == 1) {
        Sq r = NO_SQ;
        for (int y = 0; y < N; ++y)
            if (pos.royalOcc[vic][y]) {
                r = makeSq(std::countr_zero(pos.royalOcc[vic][y]), y);
                break;
            }
        // A move that lands on the royal's square at a later landing also lands there as its only
        // landing (5.5 rule 4), so moves of one landing decide.
        if (attackedBy(pos, att, r)) return true;
        // An Emperor captures the royal if no other piece of the royal's side could recapture (5.5).
        for (int y = 0; y < N; ++y) {
            uint32_t bits = pos.royalOcc[att][y];
            while (bits) {
                int x = std::countr_zero(bits);
                bits &= bits - 1;
                Sq e = makeSq(x, y);
                if (R.emperor[pos.board[e]] && !attackedBy(pos, vic, r, e)) return true;
            }
        }
        return false;
    }
    // Two or three royals: only a lion move or a line multi-step move captures more than one piece,
    // and it does not go further than 3 squares from where it starts.
    if (n > 3) return false;
    int rx[3], ry[3], k = 0;
    for (int y = 0; y < N; ++y) {
        uint32_t bits = pos.royalOcc[vic][y];
        while (bits) {
            rx[k] = std::countr_zero(bits);
            ry[k++] = y;
            bits &= bits - 1;
        }
    }
    for (int i = 1; i < n; ++i)
        if (std::abs(rx[i] - rx[0]) > 6 || std::abs(ry[i] - ry[0]) > 6) return false;
    for (int y = std::max(0, ry[0] - 3); y <= std::min(N - 1, ry[0] + 3); ++y) {
        int lo = std::max(0, rx[0] - 3), hi = std::min(N - 1, rx[0] + 3);
        uint32_t bits = pos.multiOcc[att][y] & (((uint32_t(1) << (hi - lo + 1)) - 1) << lo);
        while (bits) {
            int x = std::countr_zero(bits);
            bits &= bits - 1;
            Sq from = makeSq(x, y);
            bool all = false;
            forEachMultiPath(pos.board, *R.mv[pos.board[from]], att, from, [&](const Sq* path, int len) {
                if (all || len < n) return;
                int royals = 0;
                for (int i = 0; i < len; ++i) {
                    Sq q = path[i];
                    if (q == from || !R.royal[pos.board[q]]) continue;
                    bool again = false;
                    for (int j = 0; j < i; ++j) again |= path[j] == q;
                    royals += !again;
                }
                all = royals == n;
            });
            if (all) return true;
        }
    }
    return false;
}

bool canCaptureAllRoyalsSlow(const Position& pos, Side att) {
    if (pos.royals[other(att)] == 0) return false;
    Position q = pos;
    q.stm = att;
    MoveList moves;
    for (int s = 0; s < NSQ; ++s) {
        if (!q.board[s] || sideOf(q.board[s]) != att) continue;
        moves.clear();
        generatePieceMoves(q, Sq(s), moves);
        for (const Move& m : moves)
            if (capturesAllRoyals(q, m)) return true;
    }
    return false;
}

// ---------------------------------------------------------------- perft

uint64_t perft(Position& pos, int depth) {
    if (depth <= 0) return 1;
    if (pos.gameOver()) return 0;
    constexpr int kMaxDepth = 16;
    static thread_local MoveList lists[kMaxDepth];
    MoveList local;
    MoveList& moves = depth < kMaxDepth ? lists[depth] : local;
    generateLegal(pos, moves);
    if (depth == 1) return moves.size();
    uint64_t total = 0;
    Undo u;
    for (const Move& m : moves) {
        makeMove(pos, m, u);
        total += perft(pos, depth - 1);
        unmakeMove(pos, u);
    }
    return total;
}

}  // namespace tai
