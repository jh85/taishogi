// Text output in the formats of golden/ (what `lake exe tai` prints), and the checker for golden/.
#include <algorithm>
#include <atomic>
#include <istream>
#include <ostream>
#include <sstream>
#include <thread>

#include "tools.h"

namespace tai {

std::vector<std::string> readLines(std::istream& in) {
    std::vector<std::string> lines;
    std::string line;
    while (std::getline(in, line)) {
        if (!line.empty() && line.back() == '\r') line.pop_back();
        lines.push_back(line);
    }
    return lines;
}

bool isBlank(const std::string& line) {
    for (char c : line)
        if (c != ' ' && c != '\t' && c != '\n' && c != '\r') return false;
    return true;
}

namespace {

const char* b01(bool b) { return b ? "1" : "0"; }

// The lines of `tai golden` for one input line.
void goldenBlock(const Rules& R, const std::string& ln, std::vector<std::string>& out) {
    Position pos(R);
    std::string number;
    std::string err = loadSfen(ln, pos, &number);
    out.push_back("sfen " + ln);
    if (!err.empty()) {
        out.push_back("error " + err);
        return;
    }
    MoveList legal;
    generateLegal(pos, legal);
    std::string next = addToNumber(number, 1);
    std::vector<std::string> lines;
    Undo u;
    for (const Move& m : legal) {
        std::string line = moveString(m);
        line += ' ';
        line += b01(m.promote);
        line += ' ';
        line += capturesString(m);
        makeMove(pos, m, u);
        line += ' ';
        line += b01(pos.royals[pos.stm] == 0);
        line += ' ';
        line += toSfen(pos, next);
        unmakeMove(pos, u);
        lines.push_back(std::move(line));
    }
    // sorted by move string; the strings are different, and none is a prefix of another followed by a space
    std::sort(lines.begin(), lines.end(), [](const std::string& a, const std::string& b) {
        return a.compare(0, a.find(' '), b, 0, b.find(' ')) < 0;
    });
    out.push_back(std::string("check ") + b01(inCheck(pos, SENTE)) + " " + b01(inCheck(pos, GOTE)));
    out.push_back("moves " + std::to_string(legal.size()));
    for (std::string& l : lines) out.push_back(std::move(l));
}

// The lines of `tai strings` for one input line.
void stringsBlock(const Rules& R, const std::string& ln, std::vector<std::string>& out) {
    Position pos(R);
    std::string err = loadSfen(ln, pos);
    out.push_back("sfen " + ln);
    if (!err.empty()) {
        out.push_back("error " + err);
        return;
    }
    MoveList legal;
    std::vector<Alias> aliases;
    generateLegal(pos, legal, &aliases);
    std::vector<std::string> lines;
    for (const Alias& a : aliases) lines.push_back("alias " + moveString(a.move) + " " + moveString(legal[a.canonical]));
    std::sort(lines.begin(), lines.end());
    lines.erase(std::unique(lines.begin(), lines.end()), lines.end());
    out.push_back("aliases " + std::to_string(lines.size()));
    for (std::string& l : lines) out.push_back(std::move(l));
}

// The lines of `tai game` for one block: an SFEN line, then one move string per line.
void gameBlock(const Rules& R, const std::vector<std::string>& block, int64_t limit, std::vector<std::string>& out) {
    if (block.empty()) return;
    const std::string& sfen = block[0];
    Position pos(R);
    std::string number;
    std::string err = loadSfen(sfen, pos, &number);
    out.push_back("start " + sfen);
    if (!err.empty()) {
        out.push_back("error " + err);
        return;
    }
    Game game(pos);
    out.push_back("status " + game.status(limit).text());
    MoveList legal;
    std::vector<Alias> aliases;
    for (size_t k = 1; k < block.size(); ++k) {
        const std::string& s = block[k];
        std::string head = "ply " + std::to_string(k) + " " + s;
        generateLegal(game.pos, legal, &aliases);
        if (game.status(limit, legal.empty() ? 0 : 1).over) {
            out.push_back(head + " game_over");
            break;
        }
        int idx = findMove(legal, aliases, s);
        if (idx < 0) {
            out.push_back(head + " illegal");
            break;
        }
        Move m = legal[size_t(idx)];
        game.play(m);
        out.push_back(head + " " + moveString(m) + " " + b01(game.lastGaveCheck()) + " " + game.status(limit).text());
    }
    out.push_back("final " + toSfen(game.pos, addToNumber(number, game.plies())));
}

std::vector<std::vector<std::string>> splitBlocks(const std::vector<std::string>& lines) {
    std::vector<std::vector<std::string>> blocks;
    std::vector<std::string> cur;
    for (const std::string& ln : lines) {
        if (isBlank(ln)) {
            if (!cur.empty()) blocks.push_back(std::move(cur));
            cur.clear();
        } else {
            cur.push_back(ln);
        }
    }
    if (!cur.empty()) blocks.push_back(std::move(cur));
    return blocks;
}

}  // namespace

void printGolden(const Rules& R, std::istream& in, std::ostream& out) {
    std::vector<std::string> block;
    for (const std::string& ln : readLines(in)) {
        if (isBlank(ln)) continue;
        block.clear();
        goldenBlock(R, ln, block);
        for (const std::string& l : block) out << l << '\n';
    }
}

void printStrings(const Rules& R, std::istream& in, std::ostream& out) {
    std::vector<std::string> block;
    for (const std::string& ln : readLines(in)) {
        if (isBlank(ln)) continue;
        block.clear();
        stringsBlock(R, ln, block);
        for (const std::string& l : block) out << l << '\n';
    }
}

void printGames(const Rules& R, std::istream& in, std::ostream& out, int64_t limit) {
    std::vector<std::string> lines;
    for (const auto& block : splitBlocks(readLines(in))) {
        lines.clear();
        gameBlock(R, block, limit, lines);
        for (const std::string& l : lines) out << l << '\n';
        out << '\n';
    }
}

uint64_t perftDivide(const Position& start, int depth, int threads,
                     std::vector<std::pair<std::string, uint64_t>>* divide) {
    if (divide) divide->clear();
    if (depth <= 0) return 1;
    if (start.gameOver()) return 0;
    MoveList legal;
    generateLegal(start, legal);
    std::vector<uint64_t> counts(legal.size(), 0);
    std::atomic<size_t> next{0};
    auto work = [&]() {
        Position pos = start;
        Undo u;
        for (size_t i = next++; i < legal.size(); i = next++) {
            makeMove(pos, legal[i], u);
            counts[i] = perft(pos, depth - 1);
            unmakeMove(pos, u);
        }
    };
    int n = std::max(1, std::min<int>(threads, int(legal.size())));
    std::vector<std::thread> pool;
    for (int t = 1; t < n; ++t) pool.emplace_back(work);
    work();
    for (auto& t : pool) t.join();
    uint64_t total = 0;
    for (uint64_t c : counts) total += c;
    if (divide) {
        for (size_t i = 0; i < legal.size(); ++i) divide->push_back({moveString(legal[i]), counts[i]});
        std::sort(divide->begin(), divide->end());
    }
    return total;
}

bool printPerft(const Rules& R, std::istream& in, std::ostream& out, int depth, int threads) {
    std::vector<std::string> lines = readLines(in);
    if (lines.empty()) return false;
    Position pos(R);
    std::string err = loadSfen(lines[0], pos);
    if (!err.empty()) return false;
    out << "sfen " << lines[0] << '\n';
    for (int d = 1; d < depth; ++d) out << "perft " << d << ' ' << perftDivide(pos, d, threads, nullptr) << '\n' << std::flush;
    if (depth >= 1) {
        std::vector<std::pair<std::string, uint64_t>> divide;
        uint64_t total = perftDivide(pos, depth, threads, &divide);
        out << "perft " << depth << ' ' << total << '\n';
        for (const auto& [move, count] : divide) out << "divide " << depth << ' ' << move << ' ' << count << '\n';
    }
    return true;
}

void printCount(const Rules& R, std::istream& in, std::ostream& out, int depth) {
    for (const std::string& ln : readLines(in)) {
        if (isBlank(ln)) continue;
        Position pos(R);
        std::string err = loadSfen(ln, pos);
        if (!err.empty())
            out << "error " << err << '\n';
        else
            out << "count " << depth << ' ' << perft(pos, depth) << '\n';
    }
}

// ---------------------------------------------------------------- the checker for golden/

namespace {

std::string after(const std::string& line, size_t fields) {   // the rest of the line after `fields` fields
    size_t i = 0;
    for (size_t f = 0; f < fields; ++f) {
        i = line.find(' ', i);
        if (i == std::string::npos) return "";
        ++i;
    }
    return line.substr(i);
}

std::string field(const std::string& line, size_t k) {
    std::istringstream ss(line);
    std::string f;
    for (size_t i = 0; i <= k; ++i)
        if (!(ss >> f)) return "";
    return f;
}

bool startsWith(const std::string& s, const char* prefix) { return s.rfind(prefix, 0) == 0; }

struct Verifier {
    const Rules& R;
    std::ostream& out;
    long mismatches = 0;
    long positions = 0, moves = 0, aliases = 0, rejects = 0, games = 0, plies = 0, sfens = 0, perfts = 0;

    void fail(const std::string& where, const std::string& expected, const std::string& got) {
        ++mismatches;
        if (mismatches <= 20) out << "MISMATCH " << where << "\n  expected: " << expected << "\n  engine:   " << got << '\n';
    }

    void compare(const std::string& where, const std::vector<std::string>& expected, const std::vector<std::string>& got) {
        size_t n = std::max(expected.size(), got.size());
        for (size_t i = 0; i < n; ++i) {
            const std::string e = i < expected.size() ? expected[i] : "(nothing)";
            const std::string g = i < got.size() ? got[i] : "(nothing)";
            if (e != g) {
                fail(where, e, g);
                return;   // one report per block
            }
        }
    }

    void position(const std::string& id, const std::vector<std::string>& body) {
        // body: sfen, check, moves, move lines, then optionally aliases and rejects
        ++positions;
        std::vector<std::string> expected, expAliases, rejectList;
        bool haveAliases = false;
        std::string sfen;
        for (const std::string& ln : body) {
            if (startsWith(ln, "title ")) continue;
            if (startsWith(ln, "sfen ")) sfen = ln.substr(5);
            if (startsWith(ln, "aliases ")) {
                haveAliases = true;
                expAliases.push_back(ln);
            } else if (startsWith(ln, "alias ")) {
                expAliases.push_back(ln);
            } else if (startsWith(ln, "rejects ")) {
                continue;
            } else if (startsWith(ln, "reject ")) {
                rejectList.push_back(ln.substr(7));
            } else {
                expected.push_back(ln);
            }
        }
        std::vector<std::string> got;
        goldenBlock(R, sfen, got);
        moves += long(got.size()) - 3;
        compare("position " + id, expected, got);
        if (haveAliases) {
            got.clear();
            stringsBlock(R, sfen, got);
            got.erase(got.begin());   // the sfen line
            aliases += long(got.size()) - 1;
            compare("position " + id + " (aliases)", expAliases, got);
        }
        if (!rejectList.empty()) {
            Position pos(R);
            loadSfen(sfen, pos);
            MoveList legal;
            std::vector<Alias> al;
            generateLegal(pos, legal, &al);
            for (const std::string& s : rejectList) {
                ++rejects;
                int idx = findMove(legal, al, s);
                if (idx >= 0) fail("position " + id + " reject " + s, "not a move", moveString(legal[size_t(idx)]));
            }
        }
    }

    void game(const std::string& id, const std::vector<std::string>& body) {
        ++games;
        int64_t limit = -1;
        std::vector<std::string> expected, input;
        for (const std::string& ln : body) {
            if (startsWith(ln, "title ")) continue;
            if (startsWith(ln, "limit ")) {
                limit = std::stoll(ln.substr(6));
                continue;
            }
            expected.push_back(ln);
            if (startsWith(ln, "start ")) input.push_back(ln.substr(6));
            if (startsWith(ln, "ply ")) {
                input.push_back(field(ln, 2));
                ++plies;
            }
        }
        std::vector<std::string> got;
        gameBlock(R, input, limit, got);
        compare("game " + id, expected, got);
    }

    void sfen(const std::string& ln) {
        ++sfens;
        bool accept = startsWith(ln, "accept ");
        Position pos(R);
        std::string err = loadSfen(after(ln, 1), pos);
        if (err.empty() != accept) fail(ln.substr(0, 70), accept ? "accepted" : "refused", err.empty() ? "accepted" : "refused: " + err);
    }
};

}  // namespace

long verifyGolden(const Rules& R, std::istream& in, std::ostream& out, int maxDepth, int threads) {
    Verifier v{R, out};
    std::vector<std::string> lines = readLines(in);
    std::string perftSfen;
    Position perftPos(R);
    std::vector<std::pair<int, uint64_t>> perftLines;
    std::vector<std::tuple<int, std::string, uint64_t>> divideLines;
    for (size_t i = 0; i < lines.size(); ++i) {
        const std::string& ln = lines[i];
        if (ln.empty() || ln[0] == '#') continue;
        if (startsWith(ln, "position ") || startsWith(ln, "game ")) {
            std::vector<std::string> body;
            size_t j = i + 1;
            while (j < lines.size() && lines[j] != "end") body.push_back(lines[j++]);
            if (startsWith(ln, "position "))
                v.position(ln.substr(9), body);
            else
                v.game(ln.substr(5), body);
            i = j;
        } else if (startsWith(ln, "accept ") || startsWith(ln, "reject ")) {
            v.sfen(ln);
        } else if (startsWith(ln, "sfen ")) {
            perftSfen = ln.substr(5);
        } else if (startsWith(ln, "perft ")) {
            perftLines.push_back({std::stoi(field(ln, 1)), std::stoull(field(ln, 2))});
        } else if (startsWith(ln, "divide ")) {
            divideLines.push_back({std::stoi(field(ln, 1)), field(ln, 2), std::stoull(field(ln, 3))});
        }
    }
    if (!perftSfen.empty()) {
        std::string err = loadSfen(perftSfen, perftPos);
        if (!err.empty()) {
            v.fail("perft", "a position", err);
        } else {
            for (const auto& [depth, count] : perftLines) {
                if (depth > maxDepth) continue;
                ++v.perfts;
                std::vector<std::pair<std::string, uint64_t>> divide;
                uint64_t got = perftDivide(perftPos, depth, threads, &divide);
                if (got != count) v.fail("perft " + std::to_string(depth), std::to_string(count), std::to_string(got));
                std::vector<std::string> expected, mine;
                for (const auto& [d, move, c] : divideLines)
                    if (d == depth) expected.push_back(move + " " + std::to_string(c));
                if (expected.empty()) continue;
                v.perfts += long(expected.size());
                std::sort(expected.begin(), expected.end());
                for (const auto& [move, c] : divide) mine.push_back(move + " " + std::to_string(c));
                std::sort(mine.begin(), mine.end());
                v.compare("divide " + std::to_string(depth), expected, mine);
            }
        }
    }
    long checked = v.positions + v.games + v.sfens + v.perfts;
    out << "rules: " << R.name << " promotion table\n";
    if (v.positions)
        out << "positions: " << v.positions << ", moves: " << v.moves << ", other valid strings: " << v.aliases
            << ", strings to refuse: " << v.rejects << '\n';
    if (v.games) out << "games: " << v.games << ", plies: " << v.plies << '\n';
    if (v.sfens) out << "SFEN strings: " << v.sfens << '\n';
    if (v.perfts) out << "perft and divide lines: " << v.perfts << '\n';
    out << "mismatches: " << v.mismatches << '\n';
    return checked ? v.mismatches : -1;
}

}  // namespace tai
