// The random player and one self-play game.
#include <chrono>
#include <numeric>

#include "tools.h"

namespace tai {

const char* endReasonName(EndReason r) {
    switch (r) {
        case EndReason::RoyalsCaptured: return "royals_captured";
        case EndReason::RepetitionDraw: return "repetition_draw";
        case EndReason::MutualPerpetualDraw: return "mutual_perpetual_check_draw";
        case EndReason::PerpetualCheck: return "perpetual_check_loss";
        case EndReason::NoLegalMove: return "no_legal_move";
        case EndReason::MoveLimit: return "move_limit";
        default: return "none";
    }
}

uint64_t gameSeed(uint64_t baseSeed, uint64_t game) { return splitmix64(baseSeed * 0x9E3779B97F4A7C15ull + game); }

int trainingValue(const GameRecord& g) { return g.winner == SENTE ? 1 : g.winner == GOTE ? -1 : 0; }

// 1. A win in 1 if there is one: the first of the move list.
// 2. Otherwise a win in 3 if there is one: the first of the move list whose first move does not
//    bring the position to its fourth occurrence.
// 3. Otherwise a legal move drawn uniformly from the moves in the sense of 7.5. With the flag
//    --avoid: uniformly from the moves after which the opponent has no win in 1 (that is, after
//    which we are not in check), and from all moves if there is no such move.
int chooseMove(Game& game, const MoveList& legal, Rng& rng, const GameOptions& opt, Choice* how) {
    if (how) *how = Choice::None;
    if (legal.empty()) return -1;
    Position& pos = game.pos;
    if (!opt.noMate) {
        int w1 = findWinIn1(pos, legal);
        if (w1 >= 0) {
            if (how) *how = Choice::WinIn1;
            return w1;
        }
        for (int w3 = findWinIn3(pos, legal, 0); w3 >= 0; w3 = findWinIn3(pos, legal, w3 + 1)) {
            if (game.occurrencesAfter(legal[size_t(w3)]) >= 3) continue;
            if (how) *how = Choice::WinIn3;
            return w3;
        }
    }
    if (how) *how = Choice::Random;
    uint64_t n = legal.size();
    if (!opt.avoid) return int(rng.below(n));
    // Draw without replacement until a move is found after which we are not in check. Every move
    // that passes is equally likely to be the first one drawn that passes, so the choice is uniform
    // over those moves. If none passes, one more draw over all moves.
    static thread_local std::vector<uint32_t> pool;
    pool.resize(n);
    std::iota(pool.begin(), pool.end(), 0u);
    Side us = pos.stm;
    Undo u;
    for (uint64_t left = n; left > 0; --left) {
        uint64_t j = rng.below(left);
        uint32_t idx = pool[j];
        makeMove(pos, legal[idx], u);
        bool unsafe = inCheck(pos, us);
        unmakeMove(pos, u);
        if (!unsafe) return int(idx);
        pool[j] = pool[left - 1];
    }
    return int(rng.below(n));
}

Position randomPlacement(const Rules& R, Rng& rng, int pieces, int area, int emperorPercent) {
    Position pos(R);
    std::vector<Piece> all[2], royal[2], emperor[2];
    for (int p = 1; p < NPIECE; ++p) {
        if (!R.valid[p]) continue;
        Side s = sideOf(Piece(p));
        all[s].push_back(Piece(p));
        if (R.emperor[p])
            emperor[s].push_back(Piece(p));
        else if (R.royal[p])
            royal[s].push_back(Piece(p));
    }
    area = std::max(2, std::min(area, N));
    auto freeSquare = [&]() {
        while (true) {
            Sq s = makeSq(int(rng.below(uint64_t(area))), int(rng.below(uint64_t(area))));
            if (!pos.board[s]) return s;
        }
    };
    for (int s = 0; s < 2; ++s) {
        bool em = int(rng.below(100)) < emperorPercent;
        const std::vector<Piece>& from = em ? emperor[s] : royal[s];
        pos.put(freeSquare(), from[rng.below(from.size())]);
    }
    int room = area * area - 2;
    for (int i = 0; i < std::min(pieces, room); ++i) {
        int s = int(rng.below(2));
        Piece p = all[s][rng.below(all[s].size())];
        if (R.emperor[p] && int(rng.below(100)) >= emperorPercent) continue;   // keep Emperors rare when asked to
        pos.put(freeSquare(), p);
    }
    pos.stm = Side(rng.below(2));
    pos.hash = pos.computeHash();
    return pos;
}

GameRecord playGame(const Rules& R, uint64_t seed, const GameOptions& opt, bool keepMoves) {
    auto t0 = std::chrono::steady_clock::now();
    GameRecord rec;
    rec.seed = seed;
    Position start(R);
    loadSfen(kStartSfen, start);
    Game game(start);
    Rng rng(seed);
    MoveList legal;
    uint64_t positions = 0, legalSum = 0;
    while (true) {
        generateLegal(game.pos, legal);
        Status st = game.status(opt.limit, legal.empty() ? 0 : 1);
        if (st.over) {
            rec.reason = st.reason;
            rec.winner = st.winner;
            break;
        }
        ++positions;
        legalSum += legal.size();
        Choice how;
        int idx = chooseMove(game, legal, rng, opt, &how);
        const Move& m = legal[size_t(idx)];
        rec.winIn1 += how == Choice::WinIn1;
        rec.winIn3 += how == Choice::WinIn3;
        rec.captures += m.ncap > 0;
        rec.promotions += m.promote;
        if (keepMoves) rec.moves.push_back(moveString(m));
        game.play(m);
    }
    rec.plies = game.plies();
    rec.meanLegal = positions ? double(legalSum) / double(positions) : 0;
    const Position& p = game.pos;
    for (int s = 0; s < NSQ; ++s) {
        Piece q = p.board[s];
        if (!q) continue;
        Side side = sideOf(q);
        ++rec.pieces[side];
        rec.promoted[side] += notationOf(q) & 1;
        rec.royals[side] += R.royal[q];
        if (!R.royal[q]) rec.mobility[side] += R.mobility[q];
    }
    rec.finalSfen = toSfen(p, addToNumber("1", rec.plies));
    rec.seconds = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
    return rec;
}

}  // namespace tai
