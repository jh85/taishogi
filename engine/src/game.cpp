// End of the game (section 6): royals captured, fourfold repetition, no legal move, the move limit.
#include <bit>

#include "tai.h"

namespace tai {

std::string Status::text() const {
    if (!over) return "ongoing";
    std::string who = winner == SENTE ? "sente_wins " : "gote_wins ";
    switch (reason) {
        case EndReason::RoyalsCaptured: return who + "royals_captured";
        case EndReason::NoLegalMove: return who + "no_legal_move";
        case EndReason::PerpetualCheck: return who + "perpetual_check";
        case EndReason::MoveLimit: return "draw move_limit";
        default: return "draw repetition";
    }
}

namespace {

// The pieces of a position in board order, one word each. Two positions with the same number of
// pieces are equal exactly if these lists are.
void pack(const Position& p, std::vector<uint32_t>& out) {
    for (int y = 0; y < N; ++y) {
        uint32_t bits = p.occ[0][y] | p.occ[1][y];
        while (bits) {
            int x = std::countr_zero(bits);
            bits &= bits - 1;
            Sq s = makeSq(x, y);
            out.push_back(uint32_t(s) << 16 | p.board[s]);
        }
    }
}

}  // namespace

bool Game::sameAsKept(const Position& p, int32_t i) const {
    ++comparisons_;
    const Kept& k = kept_[size_t(i)];
    if (k.stm != uint8_t(p.stm)) return false;
    if (p.pieces[0] + p.pieces[1] != perPosition_) return false;
    const uint32_t* q = packed_.data() + size_t(i) * size_t(perPosition_);
    size_t n = 0;
    for (int y = 0; y < N; ++y) {
        uint32_t bits = p.occ[0][y] | p.occ[1][y];
        while (bits) {
            int x = std::countr_zero(bits);
            bits &= bits - 1;
            Sq s = makeSq(x, y);
            if (q[n++] != (uint32_t(s) << 16 | p.board[s])) return false;
        }
    }
    return true;
}

int Game::occurrences(const Position& p, int32_t* first) const {
    int count = 0;
    auto it = last_.find(keyOf(p));
    if (it == last_.end()) return 0;
    for (int32_t i = it->second; i >= 0; i = kept_[size_t(i)].prev) {
        if (!sameAsKept(p, i)) continue;
        ++count;
        if (first) *first = i;   // the chain runs from the newest to the oldest
    }
    return count;
}

Status Game::status(int64_t limit, int hasMove) const {
    Status st;
    Side x = pos.stm;
    // 1. A side without royals has lost.
    if (pos.royals[x] == 0 || pos.royals[other(x)] == 0) {
        st.over = true;
        st.winner = pos.royals[x] == 0 ? other(x) : x;
        st.reason = EndReason::RoyalsCaptured;
        return st;
    }
    // 2. The fourth occurrence of the position. Every move after the first occurrence, up to and
    //    including the move that produced the fourth, is looked at: a side that gave check with
    //    every one of its moves loses, unless both did.
    int32_t first = -1;
    if (occurrences(pos, &first) >= 3) {
        bool all[2] = {true, true};
        for (size_t i = size_t(first); i < kept_.size(); ++i)
            if (!kept_[i].gaveCheck) all[kept_[i].stm] = false;
        st.over = true;
        if (all[SENTE] == all[GOTE]) {
            st.reason = all[SENTE] ? EndReason::MutualPerpetualDraw : EndReason::RepetitionDraw;
        } else {
            st.reason = EndReason::PerpetualCheck;
            st.winner = all[SENTE] ? GOTE : SENTE;
        }
        return st;
    }
    // 3. No legal move: the side to move loses.
    bool any = hasMove < 0 ? hasAnyMove(pos) : hasMove != 0;
    if (!any) {
        st.over = true;
        st.winner = other(x);
        st.reason = EndReason::NoLegalMove;
        return st;
    }
    // 4. The move limit: a draw. The other end conditions come first.
    if (limit >= 0 && plies_ >= uint64_t(limit)) {
        st.over = true;
        st.reason = EndReason::MoveLimit;
    }
    return st;
}

void Game::play(const Move& m) {
    if (m.ncap) {
        // No position up to here can occur again.
        kept_.clear();
        packed_.clear();
        last_.clear();
    }
    bool keep = m.ncap == 0;
    uint64_t key = 0;
    if (keep) {
        key = keyOf(pos);
        if (kept_.empty()) perPosition_ = pos.pieces[0] + pos.pieces[1];
        pack(pos, packed_);
    }
    Side mover = pos.stm;
    Undo u;
    makeMove(pos, m, u);
    lastGaveCheck_ = inCheck(pos, pos.stm);
    ++plies_;
    if (keep) {
        auto [it, fresh] = last_.try_emplace(key, int32_t(kept_.size()));
        int32_t prev = -1;
        if (!fresh) {
            prev = it->second;
            it->second = int32_t(kept_.size());
        }
        kept_.push_back({key, prev, uint8_t(mover), lastGaveCheck_});
    }
}

int Game::occurrencesAfter(const Move& m) {
    if (m.ncap) return 0;
    Undo u;
    makeMove(pos, m, u);
    int n = occurrences(pos, nullptr);
    unmakeMove(pos, u);
    return n;
}

}  // namespace tai
