// Win in 1 and win in 3 for the side to move. Positions only: repetition is not looked at.
//
//   Win in 1: a legal move that captures all of the opponent's remaining royals.
//   Win in 3: a legal move m that is not a win in 1, such that the opponent has no legal reply, or
//             every legal reply is followed by a win in 1 for us. A reply that captures all of our
//             royals refutes m.
//
// "We have a win in 1" is the same as "the opponent is in check" (section 6). So m fails as soon as
// one reply is found after which the opponent is not in check, and m wins when the whole list of
// replies has been tried without finding one. The order in which replies are tried changes the
// speed and never the answer: first the reply that refuted the last candidate, then the moves of
// the opponent's royals, then the full list.
#include <bit>

#include "tai.h"

namespace tai {

int findWinIn1(const Position& pos, const MoveList& legal) {
    if (pos.royals[other(pos.stm)] == 0) return -1;
    for (size_t i = 0; i < legal.size(); ++i)
        if (capturesAllRoyals(pos, legal[i])) return int(i);
    return -1;
}

namespace {

struct Search {
    Side us;
    bool haveKiller = false;
    Move killer;
    MoveList pieceMoves;

    // The opponent is to move in `pos`. True if the reply refutes our move.
    bool refutes(Position& pos, const Move& r) {
        if (capturesAllRoyals(pos, r)) return true;
        Undo u;
        makeMove(pos, r, u);
        bool check = canCaptureAllRoyals(pos, us);
        unmakeMove(pos, u);
        return !check;
    }

    // Tries every valid move of the piece on `s`. True if one of them refutes; it becomes the killer.
    bool pieceRefutes(Position& pos, Sq s) {
        pieceMoves.clear();
        generatePieceMoves(pos, s, pieceMoves);
        for (const Move& r : pieceMoves)
            if (refutes(pos, r)) {
                killer = r;
                haveKiller = true;
                return true;
            }
        return false;
    }

    // The opponent is to move in `pos`, after our candidate. True if the candidate wins.
    bool wins(Position& pos) {
        const Rules& R = pos.rules();
        Side them = pos.stm;
        Move r;
        if (haveKiller && findPieceMove(pos, killer, r) && refutes(pos, r)) return false;
        // a reply that captures all of our royals
        if (canCaptureAllRoyals(pos, them)) return false;
        // Every valid move of every piece of the opponent, one piece at a time; a move with the
        // same result as another is tried again, which changes nothing. If the opponent is in
        // check, its royals go first: they are the likeliest to have an answer. Emperors go last
        // otherwise: they have the longest move lists.
        bool check = canCaptureAllRoyals(pos, us);
        for (int pass = 0; pass < 2; ++pass) {
            for (int y = 0; y < N; ++y) {
                uint32_t bits = pos.occ[them][y];
                while (bits) {
                    int x = std::countr_zero(bits);
                    bits &= bits - 1;
                    Sq s = makeSq(x, y);
                    Piece p = pos.board[s];
                    bool first = check ? R.royal[p] : !R.emperor[p];
                    if (first != (pass == 0)) continue;
                    if (pieceRefutes(pos, s)) return false;
                }
            }
        }
        return true;   // also when there is no reply at all
    }
};

}  // namespace

int findWinIn3(Position& pos, const MoveList& legal, int start) {
    if (pos.gameOver()) return -1;
    static thread_local Search search;
    search.us = pos.stm;
    search.haveKiller = false;
    Undo u;
    for (size_t i = size_t(start); i < legal.size(); ++i) {
        const Move& m = legal[i];
        if (capturesAllRoyals(pos, m)) continue;   // a win in 1, not a win in 3
        makeMove(pos, m, u);
        bool win = search.wins(pos);
        unmakeMove(pos, u);
        if (win) return int(i);
    }
    return -1;
}

int findWinIn3Slow(Position& pos, const MoveList& legal, int start) {
    if (pos.gameOver()) return -1;
    Undo u, v;
    MoveList replies, ours;
    for (size_t i = size_t(start); i < legal.size(); ++i) {
        const Move& m = legal[i];
        if (capturesAllRoyals(pos, m)) continue;
        makeMove(pos, m, u);
        generateLegal(pos, replies);
        bool win = true;
        for (const Move& r : replies) {
            if (capturesAllRoyals(pos, r)) {
                win = false;
                break;
            }
            makeMove(pos, r, v);
            generateLegal(pos, ours);
            bool mate = findWinIn1(pos, ours) >= 0;
            unmakeMove(pos, v);
            if (!mate) {
                win = false;
                break;
            }
        }
        unmakeMove(pos, u);
        if (win) return int(i);
    }
    return -1;
}

}  // namespace tai
