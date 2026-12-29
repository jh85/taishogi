// Unit tests of the Tai shogi engine. Every test runs under both promotion tables unless it says
// otherwise. golden/ and the comparison with the Lean executable are separate (README.md).
#include <algorithm>
#include <cstring>
#include <iostream>
#include <map>
#include <set>
#include <sstream>
#include <thread>

#include "tools.h"

using namespace tai;

static long g_checks = 0, g_failures = 0;

#define CHECK(cond)                                                                      \
    do {                                                                                 \
        ++g_checks;                                                                      \
        if (!(cond)) {                                                                   \
            if (++g_failures <= 30) std::cout << "FAILED " << __FILE__ << ":" << __LINE__ << ": " << #cond << '\n'; \
        }                                                                                \
    } while (0)

#define CHECK_MSG(cond, msg)                                                             \
    do {                                                                                 \
        ++g_checks;                                                                      \
        if (!(cond)) {                                                                   \
            if (++g_failures <= 30)                                                      \
                std::cout << "FAILED " << __FILE__ << ":" << __LINE__ << ": " << #cond << "  [" << (msg) << "]\n"; \
        }                                                                                \
    } while (0)

static const PromotionTable kTables[2] = {PromotionTable::Default, PromotionTable::EnWiki};

// "13y EM, 13a em": a position from squares and tokens. A Crown prince is added on 25y / 25a for a
// side without a royal, as in golden/special.txt.
static Position make(const Rules& R, Side stm, const std::string& spec, bool addRoyals = true) {
    Position pos(R);
    std::istringstream ss(spec);
    std::string sq, tok;
    while (ss >> sq >> tok) {
        Sq s;
        Piece p = pieceFromToken(R, tok);
        if (!parseSquare(sq, s) || !p) {
            std::cout << "bad test position: " << sq << " " << tok << '\n';
            ++g_failures;
            continue;
        }
        pos.put(s, p);
    }
    if (addRoyals) {
        Sq s;
        if (pos.royals[SENTE] == 0 && parseSquare("25y", s)) pos.put(s, pieceFromToken(R, "CP"));
        if (pos.royals[GOTE] == 0 && parseSquare("25a", s)) pos.put(s, pieceFromToken(R, "cp"));
    }
    pos.stm = stm;
    pos.hash = pos.computeHash();
    return pos;
}

static Position startPosition(const Rules& R) {
    Position pos(R);
    std::string err = loadSfen(kStartSfen, pos);
    CHECK_MSG(err.empty(), err);
    return pos;
}

static bool sameBoard(const Position& a, const Position& b) {
    return a.stm == b.stm && std::memcmp(a.board, b.board, sizeof a.board) == 0;
}

static bool consistent(const Position& p) {
    Position q(p.rules());
    for (int s = 0; s < NSQ; ++s)
        if (p.board[s]) q.put(Sq(s), p.board[s]);
    q.stm = p.stm;
    q.hash = q.computeHash();
    return q.hash == p.hash && p.hash == p.computeHash() && std::memcmp(q.occ, p.occ, sizeof q.occ) == 0 &&
           std::memcmp(q.royalOcc, p.royalOcc, sizeof q.royalOcc) == 0 &&
           std::memcmp(q.multiOcc, p.multiOcc, sizeof q.multiOcc) == 0 &&
           std::memcmp(q.farOcc, p.farOcc, sizeof q.farOcc) == 0 && q.royals[0] == p.royals[0] &&
           q.royals[1] == p.royals[1] && q.pieces[0] == p.pieces[0] && q.pieces[1] == p.pieces[1];
}

// The move a string denotes, or a move with nLand 0.
static Move moveOf(const Position& pos, const std::string& text) {
    MoveList legal;
    std::vector<Alias> aliases;
    generateLegal(pos, legal, &aliases);
    int idx = findMove(legal, aliases, text);
    Move none;
    none.nLand = 0;
    return idx >= 0 ? legal[size_t(idx)] : none;
}

static bool isMove(const Position& pos, const std::string& text) { return moveOf(pos, text).nLand != 0; }

static std::string canonical(const Position& pos, const std::string& text) {
    Move m = moveOf(pos, text);
    return m.nLand ? moveString(m) : "";
}

static std::string tokenAfter(const Position& pos, const std::string& text, const std::string& square) {
    Position p = pos;
    Move m = moveOf(p, text);
    if (!m.nLand) return "(not a move)";
    Undo u;
    makeMove(p, m, u);
    Sq s;
    parseSquare(square, s);
    return p.board[s] ? p.rules().token[p.board[s]] : "";
}

// Positions for the property tests: random placements, and positions from random games.
static std::vector<Position> samplePositions(const Rules& R, uint64_t seed, int placements, int games) {
    std::vector<Position> out;
    Rng rng(seed);
    for (int i = 0; i < placements; ++i) {
        int area = i % 3 == 0 ? 6 : i % 3 == 1 ? 10 : N;
        int pieces = int(rng.below(uint64_t(std::min(area * area - 4, 90)))) + 1;
        out.push_back(randomPlacement(R, rng, pieces, area, 30));
    }
    for (int g = 0; g < games; ++g) {
        Game game(startPosition(R));
        MoveList legal;
        std::vector<uint32_t> caps;
        for (int ply = 0; ply < 700; ++ply) {
            generateLegal(game.pos, legal);
            if (game.status(-1, legal.empty() ? 0 : 1).over) break;
            if (ply % 37 == 0) out.push_back(game.pos);
            size_t idx = rng.below(legal.size());
            if (rng.below(10) < 4) {
                caps.clear();
                for (size_t i = 0; i < legal.size(); ++i)
                    if (legal[i].ncap) caps.push_back(uint32_t(i));
                if (!caps.empty()) idx = caps[rng.below(caps.size())];
            }
            game.play(legal[idx]);
        }
    }
    return out;
}

// ---------------------------------------------------------------- tables

static void testTables() {
    const Rules& D = rulesFor(PromotionTable::Default);
    const Rules& E = rulesFor(PromotionTable::EnWiki);
    CHECK(D.promotingKinds == 88 && E.promotingKinds == 36);
    CHECK(std::string(D.name) == "default" && std::string(E.name) == "enwiki");
    int validD = 0, validE = 0, royalD = 0, royalE = 0, kindDiffers = 0;
    for (int p = 1; p <= NNOT; ++p) {
        validD += D.valid[p];
        validE += E.valid[p];
        royalD += D.royal[p];
        royalE += E.royal[p];
        CHECK(!E.valid[p] || D.valid[p]);   // every notation of the option exists by default
        if (D.valid[p] && E.valid[p]) {
            CHECK(D.royal[p] == E.royal[p]);
            CHECK(D.convClass[p] == E.convClass[p]);
            if (D.kind[p] != E.kind[p]) {
                ++kindDiffers;
                CHECK(std::string(D.token[p]) == "+OR");   // 4: the only notation whose meaning depends on the table
                CHECK(std::string(kindName(D.kind[p])) == "Bat" && std::string(kindName(E.kind[p])) == "Wizard stork");
            }
        }
    }
    CHECK(validD == 93 + 88 && validE == 93 + 36);
    CHECK(royalD == 3 && royalE == 3 && kindDiffers == 1);
    for (PromotionTable t : kTables) {
        const Rules& R = rulesFor(t);
        auto P = [&](const char* tok) { return pieceFromToken(R, tok); };
        CHECK(R.royal[P("EM")] && R.royal[P("CP")] && R.royal[P("+DE")] && R.royal[P("+de")] && !R.royal[P("DE")]);
        CHECK(P("+CP") == 0 && P("+EM") == 0 && P("+DH") == 0 && P("+DK") == 0 && P("+FK") == 0);
        CHECK(P("+DV") && P("+DS") && P("+dv") && P("+ds") && P("+OR") && P("+KR") && P("+LI") && P("+RO"));
        CHECK(P("Pa") == 0 && P("XX") == 0 && P("P") == 0 && P("++PA") == 0 && P("KI") == 0);
        // 4, 5.6: promotion and conversion
        CHECK(R.conv[0][P("RO")] == P("+RO") && R.conv[0][P("+RO")] == P("+RO"));
        CHECK(R.conv[0][P("DK")] == P("DK") && R.conv[2][P("DH")] == P("+DS") && R.conv[1][P("DK")] == P("+DV"));
        CHECK(R.conv[1][P("PA")] == P("+DV") && R.conv[2][P("pa")] == P("+ds") && R.conv[1][P("+RO")] == P("+DV"));
        CHECK(R.conv[1][P("EM")] == P("EM") && R.conv[2][P("CP")] == P("CP") && R.conv[1][P("+DE")] == P("+DE"));
        CHECK(R.conv[0][P("DE")] == P("+DE") && R.conv[1][P("DE")] == P("+DE") && R.conv[2][P("DE")] == P("+DE"));
        CHECK(R.conv[1][P("+DV")] == P("+DV") && R.conv[2][P("+DV")] == P("+DS") && R.conv[1][P("+DS")] == P("+DV"));
        CHECK(R.conv[0][P("DV")] == P("+DV") && R.conv[2][P("DV")] == P("+DS") && R.conv[1][P("DS")] == P("+DV"));
        CHECK(R.convClass[P("DV")] == 1 && R.convClass[P("+dv")] == 1 && R.convClass[P("ds")] == 2 &&
              R.convClass[P("+DS")] == 2 && R.convClass[P("PA")] == 0);
    }
    auto P = [&](const Rules& R, const char* tok) { return pieceFromToken(R, tok); };
    CHECK(P(D, "+PA") != 0 && P(E, "+PA") == 0 && P(D, "+GO") != 0 && P(E, "+GO") == 0);
    CHECK(D.conv[0][P(D, "PA")] == P(D, "+PA") && E.conv[0][P(E, "PA")] == P(E, "PA"));
    CHECK(D.conv[0][P(D, "SE")] == P(D, "+SE") && E.conv[0][P(E, "SE")] == P(E, "SE"));
    // the Great dragon from a Kirin moves 3 squares diagonally forward; the initial Great dragon does not
    for (PromotionTable t : kTables) {
        const Rules& R = rulesFor(t);
        CHECK(R.mv[P(R, "+KR")]->slideLimDir[4] == 3 && R.mv[P(R, "GD")]->slideLimDir[4] == 0);
        CHECK(R.mv[P(R, "GD")]->nLeap == 4 && R.mv[P(R, "+KR")]->nLeap == 0);
    }
    // a Gote piece moves as the Sente piece rotated by 180 degrees
    for (int p = 1; p <= NNOT; ++p) {
        if (!D.valid[p]) continue;
        const MoveTable& a = *D.mv[p];
        const MoveTable& b = *D.mv[p + NNOT];
        for (int d = 0; d < 8; ++d) {
            CHECK(a.slideLimDir[d] == b.slideLimDir[kOpposite[d]] && a.lineN[d] == b.lineN[kOpposite[d]]);
            CHECK((a.hookMask >> d & 1) == (b.hookMask >> kOpposite[d] & 1));
            CHECK((a.flyMask >> d & 1) == (b.flyMask >> kOpposite[d] & 1));
        }
        CHECK(a.lion == b.lion && a.emperor == b.emperor && a.nLeap == b.nLeap);
    }
}

// ---------------------------------------------------------------- SFEN

static void testSfen() {
    for (PromotionTable t : kTables) {
        const Rules& R = rulesFor(t);
        Position pos = startPosition(R);
        CHECK(pos.pieces[0] == 177 && pos.pieces[1] == 177 && pos.royals[0] == 2 && pos.royals[1] == 2);
        CHECK(toSfen(pos, "1") == kStartSfen);
        CHECK(consistent(pos));
        Sq s;
        CHECK(parseSquare("13y", s) && std::string(R.token[pos.board[s]]) == "EM");
        CHECK(parseSquare("13a", s) && std::string(R.token[pos.board[s]]) == "em");
        CHECK(squareName(makeSq(0, 0)) == "25a" && squareName(makeSq(24, 24)) == "1y");
        CHECK(!parseSquare("0a", s) && !parseSquare("26a", s) && !parseSquare("1z", s) && !parseSquare("01a", s) &&
              !parseSquare("a", s) && !parseSquare("13", s) && !parseSquare("13yy", s));
        MoveList legal;
        generateLegal(pos, legal);
        CHECK(legal.size() == 304);
        CHECK(!inCheck(pos, SENTE) && !inCheck(pos, GOTE));
    }
    const Rules& D = rulesFor(PromotionTable::Default);
    const Rules& E = rulesFor(PromotionTable::EnWiki);
    std::string empty23;
    for (int i = 0; i < 23; ++i) empty23 += "/25";
    auto sfen = [&](const std::string& top, const std::string& rest) { return top + empty23 + "/12CP12 " + rest; };
    auto load = [&](const Rules& R, const std::string& text) {
        Position p(R);
        return loadSfen(text, p);
    };
    CHECK(load(D, sfen("12cp12", "b - 1")).empty());
    CHECK(load(D, sfen("12cp12", "w - 1")).empty());
    CHECK(load(D, sfen("12cp12", "b 5e x")).empty());                    // third field and move number: ignored
    CHECK(load(D, sfen("12cp12", "b - 1 x")) == "expected 4 fields, found 5");
    CHECK(load(D, sfen("12cp12", "b -")) == "expected 4 fields, found 3");
    CHECK(load(D, sfen("12cp12", "b  - 1")) == "expected 4 fields, found 5");   // single spaces
    CHECK(load(D, sfen("12cp12", "x - 1")) == "bad side to move 'x'");
    CHECK(load(D, sfen("012cp12", "b - 1")) == "run of empty squares with a leading zero");
    CHECK(load(D, sfen("12cp11", "b - 1")) == "rank a does not add up to 25 squares");
    CHECK(load(D, sfen("12cp13", "b - 1")) == "rank a is too long");
    CHECK(load(D, sfen("cp1212", "b - 1")) == "rank a is too long");     // digits that follow each other are one number
    CHECK(load(D, sfen("12ki12", "b - 1")) == "unknown code 'ki'");
    CHECK(load(D, sfen("12Cp12", "b - 1")) == "bad piece letters 'Cp'");
    CHECK(load(D, sfen("12cp11p", "b - 1")) == "truncated piece code");
    CHECK(load(D, sfen("12+cp12", "b - 1")) == "'+' on a code that cannot promote: 'cp'");
    CHECK(load(D, sfen("12go12", "b - 1")) == "Gote has no royal (\xC2\xA7" "7.3)");
    CHECK(load(D, "12cp12" + empty23 + "/12DE12 b - 1") == "Sente has no royal (\xC2\xA7" "7.3)");
    CHECK(load(D, "12cp12" + empty23 + " b - 1") == "expected 25 ranks, found 24");
    // the option: `+` on one of the 57 kinds that do not promote there is an error
    CHECK(load(D, sfen("+pa11cp12", "b - 1")).empty());
    CHECK(load(E, sfen("+pa11cp12", "b - 1")) == "'+' on a code that cannot promote: 'pa'");
    CHECK(load(E, sfen("+ro+dv+ds+or+kr+de+li5cp12", "b - 1")).empty());
    CHECK(load(E, sfen("+go11cp12", "b - 1")) == "'+' on a code that cannot promote: 'go'");
    // a position without a royal is refused unless the caller asks for the final position of a game
    Position p(D);
    CHECK(loadSfen(sfen("12go12", "b - 1"), p, nullptr, true).empty() && p.royals[GOTE] == 0);
    // the move number, as the Lean model reads it
    std::string n;
    CHECK(loadSfen(sfen("12cp12", "b - 41"), p, &n).empty() && n == "41");
    CHECK(loadSfen(sfen("12cp12", "b - x"), p, &n).empty() && n == "1");
    CHECK(loadSfen(sfen("12cp12", "b - 007"), p, &n).empty() && n == "7");
    CHECK(loadSfen(sfen("12cp12", "b - 1_0"), p, &n).empty() && n == "10");
    CHECK(loadSfen(sfen("12cp12", "b - 1__0"), p, &n).empty() && n == "1");
    CHECK(loadSfen(sfen("12cp12", "b - "), p, &n).empty() && n == "1");
    CHECK(addToNumber("99", 1) == "100" && addToNumber("12345678901234567890123", 7) == "12345678901234567890130" &&
          addToNumber("0", 0) == "0" && addToNumber("1", 468) == "469");
}

// ---------------------------------------------------------------- make / unmake, hash, 7.5

static void testMakeUnmakeAndCanonical() {
    for (PromotionTable t : kTables) {
        const Rules& R = rulesFor(t);
        std::vector<Position> positions = samplePositions(R, 11 + uint64_t(t), 150, 3);
        MoveList legal, raw;
        std::vector<Alias> aliases;
        long nMoves = 0, nAliases = 0;
        for (const Position& start : positions) {
            Position pos = start;
            CHECK(consistent(pos));
            generateLegal(pos, legal, &aliases);
            nMoves += long(legal.size());
            nAliases += long(aliases.size());
            // every move: make, check, unmake; no two legal moves lead to the same position
            std::map<std::string, size_t> reached;
            Undo u;
            for (size_t i = 0; i < legal.size(); ++i) {
                const Move& m = legal[i];
                CHECK(m.promote == (m.after != pos.board[m.from]));
                makeMove(pos, m, u);
                CHECK(consistent(pos));
                bool fresh = reached.emplace(boardSfen(pos), i).second;
                CHECK_MSG(fresh, moveString(m));
                unmakeMove(pos, u);
                CHECK(sameBoard(pos, start) && pos.hash == start.hash);
            }
            CHECK(consistent(pos));
            // every other valid string leads to the position of its canonical move, and is not
            // shorter, nor equally long and earlier in ASCII order
            for (const Alias& a : aliases) {
                const Move& c = legal[a.canonical];
                makeMove(pos, a.move, u);
                auto it = reached.find(boardSfen(pos));
                CHECK(it != reached.end() && it->second == a.canonical);
                unmakeMove(pos, u);
                CHECK(c.nLand < a.move.nLand || (c.nLand == a.move.nLand && moveString(c) < moveString(a.move)));
            }
            // the valid moves of all pieces, by definition: the positions they reach are exactly the
            // positions of the legal moves, and each legal move is the best string of its position
            std::map<std::string, std::pair<int, std::string>> best;
            for (int s = 0; s < NSQ; ++s) {
                if (!pos.board[s] || sideOf(pos.board[s]) != pos.stm) continue;
                raw.clear();
                generatePieceMoves(pos, Sq(s), raw);
                for (const Move& m : raw) {
                    Move found;
                    CHECK(findPieceMove(pos, m, found) && found.after == m.after && found.ncap == m.ncap);
                    makeMove(pos, m, u);
                    std::string key = boardSfen(pos);
                    unmakeMove(pos, u);
                    std::pair<int, std::string> cand{m.nLand, moveString(m)};
                    auto it = best.find(key);
                    if (it == best.end())
                        best.emplace(key, cand);
                    else if (cand < it->second)
                        it->second = cand;
                }
            }
            CHECK(best.size() == reached.size());
            for (const auto& [key, idx] : reached) {
                auto it = best.find(key);
                CHECK(it != best.end() && it->second.second == moveString(legal[idx]));
            }
            CHECK(hasAnyMove(pos) == !legal.empty());
        }
        CHECK(nMoves > 50000 && nAliases > 1000);
    }
}

// ---------------------------------------------------------------- the Emperor, attacks, check

static void testAttacksAndCheck() {
    for (PromotionTable t : kTables) {
        const Rules& R = rulesFor(t);
        std::vector<Position> positions = samplePositions(R, 77 + uint64_t(t), 240, 3);
        Rng rng(5);
        long attacks = 0, checks = 0, emperorCaptures = 0, emperorRefused = 0;
        MoveList legal;
        for (const Position& pos : positions) {
            for (int side = 0; side < 2; ++side) {
                bool fast = canCaptureAllRoyals(pos, Side(side));
                CHECK(fast == canCaptureAllRoyalsSlow(pos, Side(side)));
                checks += fast;
                // every square, with a random square taken to be empty
                for (int i = 0; i < 40; ++i) {
                    Sq target = Sq(rng.below(NSQ));
                    Sq transparent = rng.below(3) == 0 ? NO_SQ : Sq(rng.below(NSQ));
                    // the square taken to be empty is that of an Emperor of the other side in every use
                    if (transparent == target || (transparent != NO_SQ && pos.board[transparent] &&
                                                  sideOf(pos.board[transparent]) == Side(side)))
                        transparent = NO_SQ;
                    bool a = attackedBy(pos, Side(side), target, transparent);
                    CHECK(a == attackedBySlow(pos, Side(side), target, transparent));
                    attacks += a;
                }
            }
            // 5.5: the Emperor's captures in the move list are exactly those the test allows
            generateLegal(pos, legal);
            std::set<std::pair<Sq, Sq>> listed;
            for (const Move& m : legal)
                if (R.emperor[pos.board[m.from]] && m.ncap) listed.insert({m.from, m.to()});
            for (int s = 0; s < NSQ; ++s) {
                Piece p = pos.board[s];
                if (!p || sideOf(p) != pos.stm || !R.emperor[p]) continue;
                for (int q = 0; q < NSQ; ++q) {
                    Piece v = pos.board[q];
                    if (!v || sideOf(v) == pos.stm) continue;
                    bool allowed = !attackedBySlow(pos, other(pos.stm), Sq(q), Sq(s));
                    CHECK(allowed == (listed.count({Sq(s), Sq(q)}) == 1));
                    CHECK(allowed == !attackedBy(pos, other(pos.stm), Sq(q), Sq(s)));
                    emperorCaptures += allowed;
                    emperorRefused += !allowed;
                }
            }
        }
        CHECK_MSG(attacks > 1000 && checks > 20 && emperorCaptures > 200 && emperorRefused > 200,
                  std::to_string(attacks) + " " + std::to_string(checks) + " " + std::to_string(emperorCaptures) + " " + std::to_string(emperorRefused));
    }
    for (PromotionTable t : kTables) {
        const Rules& R = rulesFor(t);
        // the example of 5.5
        Position e1 = make(R, SENTE, "1e EM 1c pa 1g ro 25a cp");
        CHECK(!isMove(e1, "1e1c") && isMove(e1, "1e1g") && isMove(e1, "1e25a") && isMove(e1, "1e13m") && !isMove(e1, "1e1e"));
        Position e2 = make(R, SENTE, "1e EM 1c pa 2g ro 25a cp");
        CHECK(isMove(e2, "1e1c"));
        // two Emperors: each could capture the other; both sides are in check
        Position e3 = make(R, SENTE, "13y EM 13a em", false);
        CHECK(isMove(e3, "13y13a") && inCheck(e3, SENTE) && inCheck(e3, GOTE));
        // protected by a Gold general: no capture; the Gold is protected by the Emperor only, which does not count
        Position e4 = make(R, SENTE, "13y EM 13a em 12a go 5e pa", false);
        CHECK(!isMove(e4, "13y13a") && isMove(e4, "13y12a") && isMove(e4, "13y5e") && inCheck(e4, SENTE) && !inCheck(e4, GOTE));
        // recapture by a hook move round a corner, a flying slide, the landing 3 of a Lion dog, a Knight
        // (the only piece with a flying slide, the Free bear, does not exist under the option)
        bool def5 = t == PromotionTable::Default;
        Position e5 = make(R, SENTE, std::string("13y EM 20e pa 18c pa 19d pa 12e pa 12b ld 12c go 12d go 3m pa 4k kn") +
                                         (def5 ? " 17b +bb" : ""));
        Position e5h = make(R, SENTE, "13y EM 5e pa 9i hm 9e pa 5i PA 20a pa");
        CHECK(isMove(e5h, "13y5e") && !isMove(e5h, "13y20a") && !isMove(e5h, "13y9e") && isMove(e5h, "13y5i") == false);
        Position e5i = make(R, SENTE, "13y EM 5e pa 9i hm 5i PA 20a pa");
        CHECK(!isMove(e5i, "13y5e"));
        CHECK(isMove(e5, "13y20e") == !def5);
        CHECK(!isMove(e5, "13y12e"));
        CHECK(!isMove(e5, "13y3m"));
        CHECK(isMove(e5, "13y13m"));
        // the test applies when the piece is the last royal
        Position e6 = make(R, SENTE, "13y EM 13a cp 12a go", false);
        CHECK(!isMove(e6, "13y13a") && !isMove(e6, "13y12a") && !inCheck(e6, GOTE));
        // section 6, "Check": determined anew in every position
        Position v1 = make(R, SENTE, "1y EM 13c GO 13a cp 13e ro", false);
        CHECK(inCheck(v1, GOTE) && isMove(v1, "1y13a"));
        Undo u;
        makeMove(v1, moveOf(v1, "13c12c"), u);
        CHECK(!inCheck(v1, GOTE));
        makeMove(v1, moveOf(v1, "13e1e"), u);
        CHECK(inCheck(v1, GOTE));
        // the Emperor in the Rook's line: the test is made with the Emperor off its square
        Position v2 = make(R, SENTE, "13c EM 13a cp 13e ro", false);
        CHECK(!inCheck(v2, GOTE) && !isMove(v2, "13c13a"));
        // two and three royals: check only if all can be captured in one move
        Position c1 = make(R, SENTE, "13m LI 13l cp 12k em", false);
        CHECK(inCheck(c1, GOTE));   // Sente has no royal here; the test does not depend on that
        Position c2 = make(R, SENTE, "13m LI 13l cp 12k em 25y CP", false);
        CHECK(inCheck(c2, GOTE) && canonical(c2, "13m13l12k+") == "13m13l12k+");
        Position c3 = make(R, SENTE, "13m LI 13l cp 5e em 25y CP", false);
        CHECK(!inCheck(c3, GOTE));
        Position c4 = make(R, SENTE, "13m LD 13l cp 13k +de 13j cp 25y CP", false);
        CHECK(inCheck(c4, GOTE) && isMove(c4, "13m13l13k13j+"));
        Position c5 = make(R, SENTE, "13m LD 13l cp 13k +de 12j cp 25y CP", false);
        CHECK(!inCheck(c5, GOTE));
        // a full board (not reachable in play): a side with an Emperor and no legal move
        std::string full;
        for (int y = 0; y < N; ++y)
            for (int x = 0; x < N; ++x) {
                std::string name = squareName(makeSq(x, y));
                const char* tok = name == "13y" ? "EM" : name == "25a" ? "cp" : name == "24a" ? "go"
                                : name == "25b" || name == "24b" ? "PN" : "PA";
                full += name + " " + tok + " ";
            }
        Position f = make(R, SENTE, full, false);
        MoveList legal;
        generateLegal(f, legal);
        CHECK(legal.empty() && !hasAnyMove(f));
        Game g(f);
        CHECK(g.status().over && g.status().winner == GOTE && g.status().reason == EndReason::NoLegalMove);
    }
}

// ---------------------------------------------------------------- special moves, by example

static void testExamples() {
    for (PromotionTable t : kTables) {
        const Rules& R = rulesFor(t);
        bool def = t == PromotionTable::Default;
        // 5.2: every landing sequence; 1 2 1 is the same move as 2 1 unless 5.6 says otherwise
        Position l1 = make(R, SENTE, "13m LD 13l pa 13k pa 13j pa");
        for (const char* s : {"13m13l+", "13m13l13m+", "13m13l13k+", "13m13l13k13l+", "13m13l13k13j+", "13m13l13j+",
                              "13m13k+", "13m13k13l+", "13m13k13j+", "13m13j+"})
            CHECK_MSG(isMove(l1, s), s);
        CHECK(!isMove(l1, "13m13l") && !isMove(l1, "13m13j13k+") && !isMove(l1, "13m13k13m+"));
        CHECK(canonical(l1, "13m13l13k13l+") == "13m13k13l+");
        Position l2 = make(R, SENTE, "13m LD 13l dv 13k ds 13j pa");
        CHECK(canonical(l2, "13m13l13k13l+") == "13m13l13k13l+" && canonical(l2, "13m13k13l+") == "13m13k13l+");
        CHECK(tokenAfter(l2, "13m13l13k13l+", "13l") == "+DS" && tokenAfter(l2, "13m13k13l+", "13l") == "+DV");
        // a lone Lion dog: 80 strings, 25 moves; one pass, written with the ASCII-first string
        Position l3 = make(R, SENTE, "13m LD");
        MoveList legal;
        std::vector<Alias> aliases;
        generateLegal(l3, legal, &aliases);
        int ld = 0;
        Sq s13m;
        parseSquare("13m", s13m);
        for (const Move& m : legal) ld += m.from == s13m;
        CHECK(ld == 25 && canonical(l3, "13m13l13m") == "13m12l13m");
        // 7.5: a pass is the same move whichever piece makes it
        Position l4 = make(R, SENTE, "13m LI 5e LD");
        CHECK(canonical(l4, "5e5d5e") == "13m12l13m" && canonical(l4, "13m14n13m") == "13m12l13m");
        // two Soaring eagles capture the same Pawn and step back. Under the option they do not
        // promote, so it is one move; by default each becomes a Gold general on its own square.
        Position l5 = make(R, SENTE, "12m SE 14m SE 13l pa");
        if (def)
            CHECK(canonical(l5, "14m13l14m+") == "14m13l14m+" && canonical(l5, "12m13l12m+") == "12m13l12m+" &&
                  !isMove(l5, "14m13l14m"));
        else
            CHECK(canonical(l5, "14m13l14m") == "12m13l12m" && canonical(l5, "12m13l12m") == "12m13l12m" &&
                  !isMove(l5, "14m13l14m+"));
        // 5.1: lion move; igui; the leap; a Furious fiend's two steps along a line
        Position i1 = make(R, SENTE, "13m LI 13l pa 5e LD");
        CHECK(isMove(i1, "13m13l13m+") && isMove(i1, "13m13l12k+") && isMove(i1, "13m11k") && isMove(i1, "13m13k"));
        CHECK(canonical(i1, "13m12l11k") == "13m11k" && !isMove(i1, "13m13l13m") && !isMove(i1, "13m13j"));
        Position i2 = make(R, SENTE, "13m +LI 13l pa 12k pa 13j pa");
        CHECK(isMove(i2, "13m13l12k") && isMove(i2, "13m13l13j") && isMove(i2, "13m13l13k13j") && !isMove(i2, "13m12k13j") &&
              !isMove(i2, "13m13l+"));
        // 5.3: hook move; 5.4: flying slide
        Position h1 = make(R, SENTE, "13m HM 13j pa 10m PA");
        CHECK(isMove(h1, "13m13j+") && isMove(h1, "13m5k") && isMove(h1, "13m11a") && !isMove(h1, "13m13i") &&
              !isMove(h1, "13m10m") && !isMove(h1, "13m9m") && isMove(h1, "13m11m") && !isMove(h1, "13m12l12k"));
        Position h2 = make(R, SENTE, "13m PE");
        CHECK(isMove(h2, "13m11m") && isMove(h2, "13m15m") && isMove(h2, "13m13k") && isMove(h2, "13m12n") &&
              isMove(h2, "13m11o") && !isMove(h2, "13m13o") && !isMove(h2, "13m10p"));
        if (def) {
            Position f1 = make(R, SENTE, "13m +BB 12l PA 11k pa 10j pa");
            CHECK(!isMove(f1, "13m12l") && isMove(f1, "13m11k") && isMove(f1, "13m10j") && isMove(f1, "13m9i") &&
                  tokenAfter(f1, "13m10j", "11k") == "pa");
        } else {
            CHECK(pieceFromToken(R, "+BB") == 0);   // no piece has a flying slide under the option
            for (int p = 1; p < NPIECE; ++p) CHECK(!R.valid[p] || R.mv[p]->flyMask == 0);
        }
        // the two Great dragons
        Position g1 = make(R, SENTE, "13m GD 5m +KR 12m PA");
        CHECK(isMove(g1, "13m11m") && isMove(g1, "13m10m") && !isMove(g1, "13m9m") && !isMove(g1, "13m12l") &&
              isMove(g1, "5m4l") && isMove(g1, "5m2j") && !isMove(g1, "5m1i"));
        // 5.6 and 7.5: conversion, also of a piece that cannot promote; `+` exactly when the piece changes
        Position c1 = make(R, SENTE, std::string("13m PA 13l dv 7m DH 7l ds 4m DE 4l dv 20m +DE 20l ds 24y EM 24x +dv "
                                                 "17m +DV 17l dv 22m DV 21l ds 16e DK 16d pa 2m +DS 2l +ds 2e PA 2d pa") +
                                         (def ? " 10m +PA 10l dv" : ""));
        if (def) {
            CHECK(tokenAfter(c1, "10m10l+", "10l") == "+DV" && !isMove(c1, "10m10l"));
            CHECK(tokenAfter(c1, "2e2d+", "2d") == "+PA" && !isMove(c1, "2e2d"));
        } else {
            CHECK(tokenAfter(c1, "2e2d", "2d") == "PA" && !isMove(c1, "2e2d+"));   // a Pawn does not promote there
        }
        CHECK(tokenAfter(c1, "13m13l+", "13l") == "+DV" && !isMove(c1, "13m13l"));
        CHECK(tokenAfter(c1, "7m7l+", "7l") == "+DS" && !isMove(c1, "7m7l"));
        CHECK(tokenAfter(c1, "4m4l+", "4l") == "+DE" && tokenAfter(c1, "20m20l", "20l") == "+DE" && !isMove(c1, "20m20l+"));
        CHECK(tokenAfter(c1, "24y24x", "24x") == "EM" && tokenAfter(c1, "17m17l", "17l") == "+DV" && !isMove(c1, "17m17l+"));
        CHECK(tokenAfter(c1, "22m21l+", "21l") == "+DS" && tokenAfter(c1, "16e16d", "16d") == "DK" && !isMove(c1, "16e16d+"));
        CHECK(tokenAfter(c1, "2m2l", "2l") == "+DS" && !isMove(c1, "2m2l+"));
        // 4, "Option": +OR is a Bat by default and a Wizard stork under the option
        Position o1 = make(R, SENTE, "13m +OR 5m OR 4l pa");
        CHECK(isMove(o1, "13m13a") && isMove(o1, "13m14n") && tokenAfter(o1, "5m4l+", "4l") == "+OR" && !isMove(o1, "5m4l"));
        CHECK(isMove(o1, "13m13n") == !def && isMove(o1, "13m12l") == !def && isMove(o1, "13m1a") == !def);
        // section 6: the move ends at the capture of the last royal; the piece still promotes
        Position r1 = make(R, SENTE, "13m LD 13l cp 13k pa 25y CP", false);
        CHECK(isMove(r1, "13m13l+") && !isMove(r1, "13m13l13k+") && !isMove(r1, "13m13l13m+") && isMove(r1, "13m13k13l+"));
        Position r2 = make(R, SENTE, "13m LD 13l cp 13k pa 25y CP 1a cp", false);
        CHECK(isMove(r2, "13m13l13k+") && isMove(r2, "13m13l13m+"));
    }
}

// ---------------------------------------------------------------- the end of the game

static std::string playAll(Game& g, const std::vector<std::string>& moves, int64_t limit = -1) {
    for (const std::string& s : moves) {
        if (g.status(limit).over) return "over before " + s;
        Move m = moveOf(g.pos, s);
        if (!m.nLand) return "not a move: " + s;
        g.play(m);
    }
    return g.status(limit).text();
}

static std::vector<std::string> times(std::vector<std::string> cycle, int n) {
    std::vector<std::string> out;
    for (int i = 0; i < n; ++i) out.insert(out.end(), cycle.begin(), cycle.end());
    return out;
}

static uint64_t badHash(const Position&) { return 42; }
static uint64_t sideHash(const Position& p) { return uint64_t(p.stm); }

static void testGameEnd() {
    for (PromotionTable t : kTables) {
        const Rules& R = rulesFor(t);
        for (Game::HashFn fn : {Game::HashFn(nullptr), Game::HashFn(badHash), Game::HashFn(sideHash)}) {
            {   // fourfold repetition without check: a draw, at the fourth occurrence and not before
                Game g(make(R, GOTE, "13y CP 1w ro"), fn);
                CHECK(playAll(g, times({"1w2w", "13y13x", "2w1w", "13x13y"}, 2)) == "ongoing");
                CHECK(playAll(g, {"1w2w", "13y13x", "2w1w"}) == "ongoing");
                CHECK(playAll(g, {"13x13y"}) == "draw repetition" && g.status().reason == EndReason::RepetitionDraw);
            }
            {   // one side checks with every move: it loses
                Game g(make(R, GOTE, "13y CP 1x ro"), fn);
                CHECK(playAll(g, times({"1x1y", "13y13x", "1y1x", "13x13y"}, 3)) == "sente_wins perpetual_check");
                Game h(make(R, SENTE, "13a cp 25b RO 1y CP"), fn);
                CHECK(playAll(h, times({"25b25a", "13a13b", "25a25b", "13b13a"}, 3)) == "gote_wins perpetual_check");
            }
            {   // check with only some of the moves: a draw
                Game g(make(R, GOTE, "13y CP 1x ro"), fn);
                CHECK(playAll(g, times({"1x1y", "13y13x", "1y1w", "13x13y", "1w1v", "13y13x", "1v1x", "13x13y"}, 3)) == "draw repetition");
            }
            {   // an Emperor that could capture the only royal: every move of its side gives check
                Game g(make(R, GOTE, "13y CP 1a em 5e go", false), fn);
                CHECK(playAll(g, times({"5e5f", "13y13x", "5f5e", "13x13y"}, 3)) == "sente_wins perpetual_check");
                Game h(make(R, GOTE, "13y EM 1a em", false), fn);
                CHECK(playAll(h, times({"1a2a", "13y13x", "2a1a", "13x13y"}, 3)) == "draw repetition");
                CHECK(h.status().reason == EndReason::MutualPerpetualDraw);
            }
            {   // the same pass written with different strings
                Game g(make(R, SENTE, "13m LD 5e ld"), fn);
                CHECK(playAll(g, {"13m13l13m", "5e5f5e", "13m14m13m", "5e4e5e", "13m12n13m", "5e6d5e"}) == "draw repetition");
            }
            {   // a capture between two occurrences: the positions before it cannot come back
                Game g(make(R, GOTE, "13y CP 1w ro 20m PA 20l pa"), fn);
                CHECK(playAll(g, times({"1w2w", "13y13x", "2w1w", "13x13y"}, 2)) == "ongoing");
                CHECK(playAll(g, {"20l20m" + std::string(t == PromotionTable::Default ? "+" : "")}) == "ongoing");
                CHECK(g.keptPositions() == 0);
                CHECK(playAll(g, {"13y13x", "1w2w", "13x13y", "2w1w"}) == "ongoing");
                CHECK(playAll(g, {"13y13x", "1w2w", "13x13y", "2w1w"}) == "ongoing");
                CHECK(playAll(g, {"13y13x", "1w2w", "13x13y"}) == "ongoing");
                CHECK(playAll(g, {"2w1w"}) == "draw repetition");   // the position after the capture, for the fourth time
            }
            if (fn) {
                // positions that differ in one piece's notation only (GO and +PA move alike) are different
                Game g(make(R, GOTE, "13y CP 1w ro"), fn);
                playAll(g, {"1w2w", "13y13x", "2w1w", "13x13y"});
                CHECK(g.comparisons() > 0);
            }
        }
        // royals: capture of the last one, one of two, two in one move
        Game a(make(R, SENTE, "5m LA 5c cp"));
        std::string plus = t == PromotionTable::Default ? "+" : "";
        CHECK(playAll(a, {"5m5c" + plus}) == "sente_wins royals_captured");
        CHECK(playAll(a, {"25y24y"}) == "over before 25y24y");
        Game b(make(R, SENTE, "13m LI 13l cp 1a em"));
        CHECK(playAll(b, {"13m13l+"}) == "ongoing" && playAll(b, {"1a13l"}) == "ongoing");
        Game c(make(R, SENTE, "13m LI 13l cp 12k em"));
        CHECK(playAll(c, {"13m13l12k+"}) == "sente_wins royals_captured");
        // no legal move
        Game d(make(R, GOTE, "25y cp 24y pa 25x pa 24x pa 1a CP", false));
        CHECK(d.status().text() == "sente_wins no_legal_move");
        // the move limit: plies of this game; the other end conditions come first
        Game e(make(R, GOTE, "13y CP 1w ro"));
        CHECK(playAll(e, {"1w2w", "13y13x", "2w1w", "13x13y"}, 5) == "ongoing");
        CHECK(playAll(e, {"1w2w"}, 5) == "draw move_limit" && e.status(5).reason == EndReason::MoveLimit && e.status(5).winner == -1);
        CHECK(playAll(e, {"13y13x"}, 5) == "over before 13y13x");
        Game f(make(R, GOTE, "13y CP 1x ro"));
        CHECK(playAll(f, times({"1x1y", "13y13x", "1y1x", "13x13y"}, 3), 12) == "sente_wins perpetual_check");
        Game g(make(R, SENTE, "5m LA 5c cp"));
        CHECK(playAll(g, {"5m5c" + plus}, 1) == "sente_wins royals_captured");
        Game h(make(R, GOTE, "13y CP 1w ro"));
        CHECK(h.status(0).text() == "draw move_limit");
    }
}

// ---------------------------------------------------------------- the mate checker

static std::string win1(const Position& pos) {
    MoveList legal;
    generateLegal(pos, legal);
    int i = findWinIn1(pos, legal);
    return i >= 0 ? moveString(legal[size_t(i)]) : "-";
}

// The win in 3 of the search, compared with brute force over full move lists.
static std::string win3(const Position& start) {
    Position pos = start;
    MoveList legal;
    generateLegal(pos, legal);
    int fast = findWinIn3(pos, legal);
    CHECK(sameBoard(pos, start) && pos.hash == start.hash);
    int slow = findWinIn3Slow(pos, legal);
    CHECK_MSG(fast == slow, toSfen(start, "1"));
    // every further win in 3 as well
    for (int a = fast, b = slow; a >= 0 && b >= 0 && a == b;) {
        a = findWinIn3(pos, legal, a + 1);
        b = findWinIn3Slow(pos, legal, b + 1);
        CHECK(a == b);
    }
    return fast >= 0 ? moveString(legal[size_t(fast)]) : "-";
}

static void testMate() {
    for (PromotionTable t : kTables) {
        const Rules& R = rulesFor(t);
        std::string plus = t == PromotionTable::Default ? "+" : "";
        // an Emperor captures an unprotected Emperor
        Position a = make(R, SENTE, "13y EM 13a em", false);
        CHECK(win1(a) == "13y13a");
        // a royal that is protected: the enemy Emperor may not capture it
        Position b = make(R, SENTE, "13y EM 13a cp 12a go", false);
        CHECK(win1(b) == "-" && !inCheck(b, GOTE));
        win3(b);
        // the protector is pinned to nothing: take it away and the Emperor captures
        Position b2 = make(R, SENTE, "13y EM 13a cp 12a go 12e RO", false);
        CHECK(win1(b2) == "-");
        win3(b2);
        // two royals in one move by a lion move; three by a line multi-step move
        Position c = make(R, SENTE, "13m LI 13l cp 12k em 25y CP", false);
        CHECK(win1(c) == "13m13l12k+");
        Position c2 = make(R, SENTE, "13m LI 13l cp 5e em 25y CP", false);
        CHECK(win1(c2) == "-" && !inCheck(c2, GOTE));
        win3(c2);
        Position d = make(R, SENTE, "13m LD 13l cp 13k +de 13j cp 25y CP", false);
        CHECK(win1(d) == "13m13l13k13j+");
        Position d2 = make(R, SENTE, "13m LD 13l cp 13j cp 25y CP", false);
        CHECK(win1(d2) == "13m13l13j+");
        Position d3 = make(R, SENTE, "13m SE 12l cp 11k cp 25y CP", false);
        CHECK(win1(d3) == "13m12l11k" + plus);
        // a win in 3: three Rooks (+GO moves as a Free gold: use real Rooks) against a lone Crown prince
        Position e = make(R, SENTE, "20b RO 15c RO 10e RO 25a cp 1y CP", false);
        CHECK(win1(e) == "-");
        std::string w = win3(e);
        CHECK(w != "-");
        // the same, but the opponent can capture all of our royals: no win in 3
        Position f = make(R, SENTE, "20b RO 15c RO 10e RO 25a cp 1y CP 1m la", false);
        CHECK(win1(f) == "-" && inCheck(f, SENTE) && win3(f) == "-");
        // the same defence by a Lion taking our two royals; and a Lion that can take only one of them
        Position f2 = make(R, SENTE, "20b RO 15c RO 10e RO 25a cp 1y CP 2y CP 2x li", false);
        CHECK(inCheck(f2, SENTE) && win3(f2) == "-");
        Position f3 = make(R, SENTE, "20b RO 15c RO 10e RO 25a cp 1y CP 4y CP 2x li", false);
        CHECK(!inCheck(f3, SENTE) && win3(f3) == w);
        // a win in 3 because the opponent has no legal reply: capture its only piece that can move
        Position g = make(R, SENTE, "25y cp 24y pa 25x pa 24x pa 13m go 13e RO 1a CP", false);
        CHECK(win1(g) == "-" && win3(g) == "13e13m+");
        Position g2 = make(R, GOTE, "25y cp 24y pa 25x pa 24x pa 1a CP 13e RO", false);
        MoveList none;
        generateLegal(g2, none);
        CHECK(none.empty());
        // a win in 3 that needs a capture of two royals at the end
        Position h = make(R, SENTE, "13m LD 13j cp 13i cp 12i pa 14i pa 12j pa 14j pa 12h pa 13h pa 14h pa 1y CP", false);
        win3(h);
    }
    // small random placements, under both tables, against brute force
    for (PromotionTable t : kTables) {
        const Rules& R = rulesFor(t);
        Rng rng(2026 + uint64_t(t));
        int n1 = 0, n3 = 0;
        for (int i = 0; i < 1600; ++i) {
            // Emperors make the brute force slow (600 moves each), so most placements have none
            int emperor = i % 40 == 0 ? 60 : 0;
            int area = 4 + int(rng.below(4));
            Position pos = randomPlacement(R, rng, 3 + int(rng.below(14)), area, emperor);
            if (emperor && pos.pieces[0] + pos.pieces[1] > 9) continue;
            std::string a = win1(pos);
            if (a != "-") {
                ++n1;
                CHECK(inCheck(pos, other(pos.stm)));
                continue;
            }
            CHECK(!inCheck(pos, other(pos.stm)));
            n3 += win3(pos) != "-";
        }
        CHECK_MSG(n1 > 100 && n3 > 10, std::to_string(n1) + " / " + std::to_string(n3));
    }
}

// ---------------------------------------------------------------- the random player

static void testPlayer() {
    for (PromotionTable t : kTables) {
        const Rules& R = rulesFor(t);
        for (int avoid = 0; avoid < 2; ++avoid) {
            GameOptions opt;
            opt.avoid = avoid;
            opt.limit = 3000;
            for (uint64_t k = 0; k < 2; ++k) {
                GameRecord a = playGame(R, gameSeed(7, k), opt, true);
                GameRecord b = playGame(R, gameSeed(7, k), opt, true);
                CHECK(a.plies == b.plies && a.moves == b.moves && a.finalSfen == b.finalSfen && a.reason == b.reason);
                CHECK(a.plies == a.moves.size() && a.plies <= 3000);
                CHECK((a.reason == EndReason::MoveLimit) == (a.winner == -1 && a.plies == 3000 && trainingValue(a) == 0) ||
                      a.reason != EndReason::MoveLimit);
                // the record replays to the same end through the game rules
                Game g(startPosition(R));
                CHECK(playAll(g, a.moves, opt.limit) != "" && g.plies() == a.plies);
                Status st = g.status(opt.limit);
                CHECK(st.over && st.reason == a.reason && st.winner == a.winner);
                if (a.reason == EndReason::RoyalsCaptured) CHECK(a.winIn1 == 1);
            }
        }
    }
    // The limit of the rules (section 6, v0.4): 10,000 plies under both tables, and the default of a
    // game the engine plays. Two games of the experiment that went on beyond it (decided after 14,483
    // and 11,515 plies there) now stop after 10,000 plies without a winner; one ply less and the game
    // is not over.
    CHECK(kMoveLimit == 10000 && kDefaultMoveLimit == kMoveLimit && GameOptions().limit == kMoveLimit);
    {
        const uint64_t seeds[2] = {15877557680026113759ULL, 13991493778801662421ULL};
        for (int i = 0; i < 2; ++i) {
            const Rules& Rt = rulesFor(kTables[i]);
            GameOptions opt;
            opt.avoid = true;
            GameRecord a = playGame(Rt, seeds[i], opt, true);
            CHECK(a.plies == 10000 && a.reason == EndReason::MoveLimit && a.winner == -1 && trainingValue(a) == 0);
            Game g(startPosition(Rt));
            std::vector<std::string> head(a.moves.begin(), a.moves.end() - 1);
            CHECK(playAll(g, head, kMoveLimit) == "ongoing" && g.plies() == 9999);
            CHECK(playAll(g, {a.moves.back()}, kMoveLimit) == "draw move_limit");
            CHECK(!g.status().over);   // without a limit the game goes on
        }
    }
    // the choice: a win in 1 first, then a win in 3, and with --avoid no move into check
    const Rules& R = rulesFor(PromotionTable::Default);
    Rng rng(1);
    GameOptions plain, avoid;
    avoid.avoid = true;
    {
        Game g(make(R, SENTE, "13y EM 13a em 5e RO", false));
        MoveList legal;
        generateLegal(g.pos, legal);
        Choice how;
        int i = chooseMove(g, legal, rng, plain, &how);
        CHECK(how == Choice::WinIn1 && moveString(legal[size_t(i)]) == "13y13a");
    }
    {
        Game g(make(R, SENTE, "25y cp 24y pa 25x pa 24x pa 13m go 13e RO 1a CP", false));
        MoveList legal;
        generateLegal(g.pos, legal);
        Choice how;
        int i = chooseMove(g, legal, rng, plain, &how);
        CHECK(how == Choice::WinIn3 && moveString(legal[size_t(i)]) == "13e13m+");
    }
    {
        // Sente's Crown prince next to a Gote Rook's file: with the flag it never steps into the file
        Position p = make(R, SENTE, "2y CP 1a ro 25a cp 13m GO", false);
        std::set<std::string> seenPlain, seenAvoid;
        for (int k = 0; k < 400; ++k) {
            Game g(p);
            MoveList legal;
            generateLegal(g.pos, legal);
            Choice how;
            seenPlain.insert(moveString(legal[size_t(chooseMove(g, legal, rng, plain, &how))]));
            int i = chooseMove(g, legal, rng, avoid, &how);
            CHECK(how == Choice::Random);
            seenAvoid.insert(moveString(legal[size_t(i)]));
        }
        CHECK(seenPlain.count("2y1y") && seenPlain.count("2y1x") && !seenAvoid.count("2y1y") && !seenAvoid.count("2y1x"));
        CHECK(seenAvoid.size() + 2 == seenPlain.size());
        // every move loses the royal: the flag falls back to all moves
        Position q = make(R, SENTE, "1y CP 1a ro 2a ro 25a cp", false);
        Game g(q);
        MoveList legal;
        generateLegal(g.pos, legal);
        std::set<int> picks;
        for (int k = 0; k < 200; ++k) picks.insert(chooseMove(g, legal, rng, avoid));
        CHECK(picks.size() == legal.size());
    }
    {
        // a win in 3 whose first move would bring the position to its fourth occurrence is not played
        Position p = make(R, SENTE, "25y cp 24y pa 25x pa 24x pa 13m go 13e RO 1a CP", false);
        Game g(p);
        MoveList legal;
        generateLegal(g.pos, legal);
        Choice how;
        chooseMove(g, legal, rng, plain, &how);
        CHECK(how == Choice::WinIn3);
        CHECK(g.occurrencesAfter(legal[0]) == 0);
        // quiet moves back and forth: the position after 1a1b has then occurred three times
        Game h(make(R, SENTE, "1a CP 25y cp 13m GO 13e go", false));
        for (int k = 0; k < 2; ++k)
            for (const char* s : {"1a1b", "25y25x", "1b1a", "25x25y"}) h.play(moveOf(h.pos, s));
        CHECK(h.occurrencesAfter(moveOf(h.pos, "1a1b")) == 2);
        for (const char* s : {"1a1b", "25y25x", "1b1a"}) h.play(moveOf(h.pos, s));
        CHECK(!h.status().over && h.occurrencesAfter(moveOf(h.pos, "25x25y")) == 3 &&
              h.occurrencesAfter(moveOf(h.pos, "25x24x")) == 0);
    }
}

// ---------------------------------------------------------------- both tables at once

static void testBothTablesInOneProcess() {
    // perft of the initial position under each table, in two threads at the same time, twice over
    uint64_t counts[4] = {};
    std::vector<std::thread> pool;
    for (int i = 0; i < 4; ++i)
        pool.emplace_back([i, &counts]() {
            Position pos = startPosition(rulesFor(kTables[i % 2]));
            counts[i] = perft(pos, 3);
        });
    for (auto& th : pool) th.join();
    CHECK(counts[0] == 28481873 && counts[2] == 28481873);
    CHECK(counts[1] == counts[3]);
    // games of both tables interleaved in threads give the games they give alone
    GameOptions opt;
    opt.limit = 2000;
    std::vector<GameRecord> alone, mixed(8);
    for (int i = 0; i < 8; ++i) alone.push_back(playGame(rulesFor(kTables[i % 2]), gameSeed(3, uint64_t(i / 2)), opt, false));
    pool.clear();
    for (int i = 0; i < 8; ++i)
        pool.emplace_back([i, &mixed, &opt]() { mixed[size_t(i)] = playGame(rulesFor(kTables[i % 2]), gameSeed(3, uint64_t(i / 2)), opt, false); });
    for (auto& th : pool) th.join();
    for (size_t i = 0; i < 8; ++i) CHECK(alone[i].finalSfen == mixed[i].finalSfen && alone[i].plies == mixed[i].plies);
    // the same seed gives different games under the two tables once a capture has promoted
    CHECK(alone[0].finalSfen != alone[1].finalSfen);
    // a position keeps the table it was created with
    Position a(PromotionTable::Default), b(PromotionTable::EnWiki);
    CHECK(a.rules().table == PromotionTable::Default && b.rules().table == PromotionTable::EnWiki);
    Position copy = b;
    CHECK(&copy.rules() == &b.rules());
}

// ---------------------------------------------------------------- the first three plies

// Spec 9.8: "No game is over within the first three plies under either table, so these counts
// [perft at depth 4] do not depend on how an ended game is counted."
static void walkPlies(Position& pos, int ply, int maxPly, long* sequences, long* over, long* royalCaptures) {
    ++sequences[ply];
    if (pos.gameOver()) {
        ++over[ply];
        return;
    }
    if (ply == maxPly) return;
    MoveList legal;
    generateLegal(pos, legal);
    Undo u;
    for (size_t i = 0; i < legal.size(); ++i) {
        if (royalsCaptured(pos, legal[i]) > 0) ++royalCaptures[ply + 1];
        makeMove(pos, legal[i], u);
        walkPlies(pos, ply + 1, maxPly, sequences, over, royalCaptures);
        unmakeMove(pos, u);
    }
}

static void testFirstThreePlies() {
    for (PromotionTable t : kTables) {
        long sequences[4] = {}, over[4] = {}, royalCaptures[4] = {};
        Position pos = startPosition(rulesFor(t));
        walkPlies(pos, 0, 3, sequences, over, royalCaptures);
        CHECK(sequences[1] == 304 && sequences[2] == 92675 && sequences[3] == 28481873);
        CHECK(over[0] == 0 && over[1] == 0 && over[2] == 0 && over[3] == 0);
        // a royal can be captured from ply 2 on: Sente's Emperor, on a square it moved to
        CHECK(royalCaptures[1] == 0 && royalCaptures[2] == 279 && royalCaptures[3] == 85988);
    }
}

int main() {
    struct Test {
        const char* name;
        void (*fn)();
    } tests[] = {
        {"tables", testTables},
        {"sfen", testSfen},
        {"make/unmake and 7.5", testMakeUnmakeAndCanonical},
        {"attacks and check", testAttacksAndCheck},
        {"examples", testExamples},
        {"end of the game", testGameEnd},
        {"mate checker", testMate},
        {"random player", testPlayer},
        {"both tables in one process", testBothTablesInOneProcess},
        {"the first three plies", testFirstThreePlies},
    };
    for (const Test& t : tests) {
        long before = g_checks, failed = g_failures;
        t.fn();
        std::cout << t.name << ": " << g_checks - before << " checks" << (g_failures > failed ? ", FAILURES" : "") << '\n';
    }
    std::cout << g_checks << " checks, " << g_failures << " failures\n";
    return g_failures ? 1 : 0;
}
