// The generator of one piece's moves, as templates over the consumer of the moves.
// Used by the legal move generator, the check test, the Emperor's test and the tables.
#pragma once

#include <algorithm>
#include <vector>

#include "tai.h"

namespace tai {

// A landing sequence of 5.2: distances from the start square, 0 is the start square itself.
struct LineSeq {
    uint8_t n;
    uint8_t d[3];
};
extern LineSeq g_lineSeqs[4][16];   // [2] and [3]: the sequences of X&2 and X&3
extern int g_nLineSeqs[4];

int codeIndexOf(char a, char b);

// Marks squares already produced for the piece in hand.
struct SeenSet {
    uint32_t stamp = 0;
    uint32_t at[NSQ] = {};
    void next() { ++stamp; }
    bool testAndSet(Sq s) {
        if (at[s] == stamp) return true;
        at[s] = stamp;
        return false;
    }
};

// Passes each destination on once.
template <class Inner>
struct DedupeSink {
    Inner& inner;
    SeenSet& seen;
    bool dedupe;
    void land(Sq to, Piece target) {
        if (dedupe && seen.testAndSet(to)) return;
        inner.land(to, target);
    }
};

template <class Sink>
inline void sinkOwn(Sink& sink, Sq to) {
    if constexpr (requires { sink.own(to); }) sink.own(to);
}

// Every move of one landing of a piece of `side` that moves as `mt` and stands on `from`, except
// the Emperor's move: sink.land(to, target) for an empty square (target 0) or a capture. A sink
// with a member own(to) is also told every square on which the move is stopped by a piece of its
// own side. A square can be reported more than once if mt.dedupe is set.
template <class Sink>
inline void genSingles(const Piece* board, const MoveTable& mt, Side side, Sq from, Sink& sink) {
    auto visit = [&](Sq s) {
        Piece t = board[s];
        if (!t || sideOf(t) != side)
            sink.land(s, t);
        else
            sinkOwn(sink, s);
    };
    // F3, F*: stops in front of a friendly piece and on the first enemy piece
    for (int i = 0; i < mt.nSlide; ++i) {
        int d = mt.slideDir[i];
        int lim = std::min<int>(mt.slideLim[i], g_edge[d][from]);
        Sq s = from;
        for (int k = 0; k < lim; ++k) {
            s = Sq(s + g_delta[d]);
            Piece t = board[s];
            if (!t) {
                sink.land(s, 0);
                continue;
            }
            if (sideOf(t) != side)
                sink.land(s, t);
            else
                sinkOwn(sink, s);
            break;
        }
    }
    if (mt.nLeap) {
        int x0 = sqX(from), y0 = sqY(from);
        for (int i = 0; i < mt.nLeap; ++i) {
            int x = x0 + mt.leapDx[i], y = y0 + mt.leapDy[i];
            if (x < 0 || x >= N || y < 0 || y >= N) continue;
            visit(makeSq(x, y));
        }
    }
    if (mt.far) {
        for (int d = 0; d < 8; ++d) {
            // 5.4: any square of the line that is empty or holds an enemy piece; everything is jumped
            if (mt.flyMask >> d & 1) {
                Sq s = from;
                for (int k = g_edge[d][from]; k > 0; --k) {
                    s = Sq(s + g_delta[d]);
                    visit(s);
                }
            }
            // 5.3: slide; on every empty square reached the piece may stop, or turn 90 degrees to
            // either side and slide on; it stops where it captures
            if (mt.hookMask >> d & 1) {
                Sq c = from;
                for (int k = g_edge[d][from]; k > 0; --k) {
                    c = Sq(c + g_delta[d]);
                    Piece t = board[c];
                    if (t) {
                        if (sideOf(t) != side)
                            sink.land(c, t);
                        else
                            sinkOwn(sink, c);
                        break;
                    }
                    sink.land(c, 0);
                    for (int e = 0; e < 2; ++e) {
                        int p = kPerp[d][e];
                        Sq s = c;
                        for (int j = g_edge[p][c]; j > 0; --j) {
                            s = Sq(s + g_delta[p]);
                            Piece u = board[s];
                            if (!u) {
                                sink.land(s, 0);
                                continue;
                            }
                            if (sideOf(u) != side)
                                sink.land(s, u);
                            else
                                sinkOwn(sink, s);
                            break;
                        }
                    }
                }
            }
        }
    }
    if (mt.multi) {
        // 5.1: one step, or a leap to one of the 16 squares two away, over anything
        if (mt.lion) {
            int x0 = sqX(from), y0 = sqY(from);
            for (int dy = -2; dy <= 2; ++dy) {
                int y = y0 + dy;
                if (y < 0 || y >= N) continue;
                for (int dx = -2; dx <= 2; ++dx) {
                    int x = x0 + dx;
                    if (x < 0 || x >= N || (!dx && !dy)) continue;
                    visit(makeSq(x, y));
                }
            }
        }
        // 5.2: the sequences `1`, `2`, `3`: squares between are jumped
        for (int d = 0; d < 8; ++d) {
            int lim = std::min<int>(mt.lineN[d], g_edge[d][from]);
            Sq s = from;
            for (int k = 0; k < lim; ++k) {
                s = Sq(s + g_delta[d]);
                visit(s);
            }
        }
    }
}

// Every path of two or three landings of the piece (the lion move's two steps, the sequences of
// 5.2 with more than one landing): f(path, n). A path is given if every landing square other than
// the start square is on the board and does not hold a friendly piece. The rule that ends a move
// at the capture of the last royal (section 6) is not applied here. The same path can be given
// twice (a Furious fiend's two steps along a line are also `1 2` of its line move).
template <class F>
inline void forEachMultiPath(const Piece* board, const MoveTable& mt, Side side, Sq from, F&& f) {
    auto landable = [&](Sq s) {
        Piece t = board[s];
        return !t || sideOf(t) != side;
    };
    Sq path[3];
    if (mt.lion) {
        int x0 = sqX(from), y0 = sqY(from);
        for (int d1 = 0; d1 < 8; ++d1) {
            int x1 = x0 + kDx[d1], y1 = y0 + kDy[d1];
            if (x1 < 0 || x1 >= N || y1 < 0 || y1 >= N) continue;
            path[0] = makeSq(x1, y1);
            if (!landable(path[0])) continue;
            for (int d2 = 0; d2 < 8; ++d2) {
                int x2 = x1 + kDx[d2], y2 = y1 + kDy[d2];
                if (x2 < 0 || x2 >= N || y2 < 0 || y2 >= N) continue;
                path[1] = makeSq(x2, y2);
                if (path[1] != from && !landable(path[1])) continue;
                f(path, 2);
            }
        }
    }
    if (mt.lineMask) {
        for (int d = 0; d < 8; ++d) {
            int n = mt.lineN[d];
            if (!n) continue;
            int edge = g_edge[d][from];
            for (int i = 0; i < g_nLineSeqs[n]; ++i) {
                const LineSeq& q = g_lineSeqs[n][i];
                if (q.n < 2) continue;
                bool ok = true;
                for (int j = 0; j < q.n && ok; ++j) {
                    if (q.d[j] > edge) {
                        ok = false;
                        break;
                    }
                    path[j] = Sq(from + q.d[j] * g_delta[d]);
                    if (q.d[j] != 0 && !landable(path[j])) ok = false;
                }
                if (ok) f(path, q.n);
            }
        }
    }
}

}  // namespace tai
