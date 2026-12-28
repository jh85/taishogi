// The commands selfplay, replay, genpos, bench and mate.
#include <atomic>
#include <chrono>
#include <cstdio>
#include <fstream>
#include <iostream>
#include <mutex>
#include <sstream>
#include <thread>

#include "tools.h"

namespace tai {

namespace {

struct Args {
    std::vector<std::string> positional;
    std::vector<std::pair<std::string, std::string>> named;
    bool has(const std::string& k) const {
        for (const auto& kv : named)
            if (kv.first == k) return true;
        return false;
    }
    std::string get(const std::string& k, const std::string& dflt) const {
        for (const auto& kv : named)
            if (kv.first == k) return kv.second;
        return dflt;
    }
    uint64_t num(const std::string& k, uint64_t dflt) const { return has(k) ? std::stoull(get(k, "")) : dflt; }
};

// Options that take no value.
bool isFlag(const std::string& k) { return k == "--avoid" || k == "--no-mate" || k == "--slow" || k == "--moves"; }

Args parseArgs(const std::vector<std::string>& args) {
    Args a;
    for (size_t i = 0; i < args.size(); ++i) {
        if (args[i].rfind("--", 0) == 0) {
            if (isFlag(args[i]) || i + 1 >= args.size())
                a.named.push_back({args[i], "1"});
            else {
                a.named.push_back({args[i], args[i + 1]});
                ++i;
            }
        } else {
            a.positional.push_back(args[i]);
        }
    }
    return a;
}

GameOptions gameOptions(const Args& a) {
    GameOptions opt;
    opt.avoid = a.has("--avoid");
    opt.noMate = a.has("--no-mate");
    opt.limit = int64_t(a.num("--limit", uint64_t(kDefaultMoveLimit)));
    return opt;
}

const char* winnerName(int w) { return w == SENTE ? "sente" : w == GOTE ? "gote" : nullptr; }

std::string csvLine(const Rules& R, uint64_t index, const GameRecord& g, const GameOptions& opt) {
    const char* winner = winnerName(g.winner);
    if (!winner) winner = g.reason == EndReason::MoveLimit ? "none" : "draw";
    char buf[512];
    std::snprintf(buf, sizeof buf, "%llu,%llu,%s,%d,%d,%lld,%llu,%s,%s,%u,%u,%.2f,%u,%u,%d,%d,%d,%d,%d,%d,%d,%d,%.3f",
                  static_cast<unsigned long long>(index), static_cast<unsigned long long>(g.seed), R.name,
                  opt.avoid ? 1 : 0, opt.noMate ? 1 : 0, static_cast<long long>(opt.limit),
                  static_cast<unsigned long long>(g.plies), endReasonName(g.reason), winner, g.winIn1, g.winIn3,
                  g.meanLegal, g.captures, g.promotions, g.pieces[0], g.pieces[1], g.promoted[0], g.promoted[1], g.royals[0],
                  g.royals[1], g.mobility[0], g.mobility[1], g.seconds);
    return buf;
}

const char* kCsvHeader =
    "game,seed,promotion,avoid,no_mate,limit,plies,end_reason,winner,win_in_1,win_in_3,mean_legal_moves,captures,"
    "promotions,"
    "pieces_sente,pieces_gote,promoted_sente,promoted_gote,royals_sente,royals_gote,mobility_sente,mobility_gote,"
    "seconds";

}  // namespace

// selfplay [--games N] [--first K] [--seed S] [--threads T] [--limit L] [--avoid] [--no-mate]
//          [--csv FILE] [--finals FILE]
int runSelfplay(const Rules& R, const std::vector<std::string>& argv) {
    Args a = parseArgs(argv);
    GameOptions opt = gameOptions(a);
    uint64_t games = a.num("--games", 100), first = a.num("--first", 0), base = a.num("--seed", 20261228);
    unsigned hw = std::thread::hardware_concurrency();
    int threads = int(a.num("--threads", hw ? hw : 1));
    std::string csvPath = a.get("--csv", ""), finalsPath = a.get("--finals", "");
    std::vector<GameRecord> records(games);
    std::atomic<uint64_t> next{0};
    auto t0 = std::chrono::steady_clock::now();
    auto work = [&]() {
        for (uint64_t i = next++; i < games; i = next++)
            records[i] = playGame(R, gameSeed(base, first + i), opt, false);
    };
    std::vector<std::thread> pool;
    for (int t = 1; t < threads; ++t) pool.emplace_back(work);
    work();
    for (auto& t : pool) t.join();
    double wall = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();

    std::ofstream csvFile;
    if (!csvPath.empty()) csvFile.open(csvPath);
    std::ostream& csv = csvPath.empty() ? std::cout : csvFile;
    csv << kCsvHeader << '\n';
    uint64_t plies = 0;
    for (uint64_t i = 0; i < games; ++i) {
        csv << csvLine(R, first + i, records[i], opt) << '\n';
        plies += records[i].plies;
    }
    if (!finalsPath.empty()) {
        // the final position of every game that did not end by capture
        std::ofstream f(finalsPath);
        for (uint64_t i = 0; i < games; ++i)
            if (records[i].reason != EndReason::RoyalsCaptured)
                f << first + i << '\t' << records[i].seed << '\t' << endReasonName(records[i].reason) << '\t'
                  << records[i].finalSfen << '\n';
    }
    std::fprintf(stderr, "%llu games, %llu plies, %.1f s on %d threads: %.2f games/s, %.3f ms per ply and thread\n",
                 static_cast<unsigned long long>(games), static_cast<unsigned long long>(plies), wall, threads,
                 double(games) / wall, plies ? wall * threads * 1000.0 / double(plies) : 0.0);
    return 0;
}

// replay GAME_SEED [--avoid] [--no-mate] [--limit L]: the game of that seed in the format `game` reads.
// With --at N[,N...]: only the positions after N plies.
int runReplay(const Rules& R, const std::vector<std::string>& argv) {
    Args a = parseArgs(argv);
    if (a.positional.empty()) {
        std::cerr << "replay: a game seed is needed (the `seed` column of the CSV)\n";
        return 2;
    }
    GameOptions opt = gameOptions(a);
    GameRecord g = playGame(R, std::stoull(a.positional[0]), opt, true);
    if (a.has("--at")) {
        // only the positions after the given numbers of plies (comma separated), one SFEN per line;
        // a number beyond the end of the game gives the final position
        std::vector<uint64_t> at;
        std::stringstream ss(a.get("--at", ""));
        for (std::string item; std::getline(ss, item, ',');) at.push_back(std::stoull(item));
        Position pos(R);
        loadSfen(kStartSfen, pos);
        MoveList legal;
        Undo u;
        for (uint64_t k = 0; k <= g.plies; ++k) {
            for (uint64_t want : at)
                if (want == k || (k == g.plies && want > k)) std::cout << toSfen(pos, addToNumber("1", k)) << '\n';
            if (k == g.plies) break;
            generateLegal(pos, legal);
            const Move* found = nullptr;
            for (const Move& m : legal)
                if (moveString(m) == g.moves[k]) found = &m;
            if (!found) return 1;
            makeMove(pos, *found, u);
        }
        return 0;
    }
    std::cout << kStartSfen << '\n';
    for (const std::string& m : g.moves) std::cout << m << '\n';
    const char* winner = winnerName(g.winner);
    std::fprintf(stderr, "seed %llu (%s): %llu plies, %s, winner %s\n", static_cast<unsigned long long>(g.seed),
                 R.name, static_cast<unsigned long long>(g.plies), endReasonName(g.reason),
                 winner ? winner : g.reason == EndReason::MoveLimit ? "none" : "draw");
    return 0;
}

// genpos [--games G] [--every K] [--max-plies M] [--seed S] [--mode random|capture|player|avoid]
// Positions sampled from games from the initial position: every K-th position of each game.
//   random   uniformly random moves
//   capture  a capturing move with probability 0.3 when there is one, otherwise uniformly random
//   player   the random player (mate checker); avoid: the same with --avoid
int runGenpos(const Rules& R, const std::vector<std::string>& argv) {
    Args a = parseArgs(argv);
    uint64_t games = a.num("--games", 10), every = a.num("--every", 20), maxPlies = a.num("--max-plies", 2000);
    uint64_t base = a.num("--seed", 1);
    std::string mode = a.get("--mode", "random");
    if (mode == "placement") {
        // --games G random placements: --pieces K, --area A (squares with x < A and y < A), --emperor P (percent)
        Rng rng(gameSeed(base, 0));
        for (uint64_t g = 0; g < games; ++g) {
            int k = int(a.num("--pieces", 12));
            Position p = randomPlacement(R, rng, int(rng.below(uint64_t(k))) + 1, int(a.num("--area", 7)),
                                         int(a.num("--emperor", 10)));
            std::cout << toSfen(p, "1") << '\n';
        }
        return 0;
    }
    GameOptions opt;
    opt.avoid = mode == "avoid";
    opt.limit = -1;
    for (uint64_t g = 0; g < games; ++g) {
        Position start(R);
        loadSfen(kStartSfen, start);
        Game game(start);
        Rng rng(gameSeed(base, g));
        MoveList legal;
        std::vector<uint32_t> caps;
        for (uint64_t ply = 0; ply < maxPlies; ++ply) {
            generateLegal(game.pos, legal);
            if (game.status(-1, legal.empty() ? 0 : 1).over) break;
            if (ply % every == 0) std::cout << toSfen(game.pos, addToNumber("1", ply)) << '\n';
            int idx;
            if (mode == "player" || mode == "avoid") {
                idx = chooseMove(game, legal, rng, opt);
            } else {
                idx = int(rng.below(legal.size()));
                if (mode == "capture" && rng.below(10) < 3) {
                    caps.clear();
                    for (size_t i = 0; i < legal.size(); ++i)
                        if (legal[i].ncap) caps.push_back(uint32_t(i));
                    if (!caps.empty()) idx = int(caps[rng.below(caps.size())]);
                }
            }
            game.play(legal[size_t(idx)]);
        }
    }
    return 0;
}

// bench [FILE]: speed on the initial position and on the positions of FILE ("name<TAB>SFEN" or SFEN lines).
int runBench(const Rules& R, const std::vector<std::string>& argv) {
    Args a = parseArgs(argv);
    std::vector<std::pair<std::string, std::string>> items = {{"initial", kStartSfen}};
    if (!a.positional.empty()) {
        std::ifstream f(a.positional[0]);
        for (const std::string& ln : readLines(f)) {
            if (isBlank(ln)) continue;
            size_t tab = ln.find('\t');
            if (tab == std::string::npos)
                items.push_back({"position " + std::to_string(items.size()), ln});
            else
                items.push_back({ln.substr(0, tab), ln.substr(tab + 1)});
        }
    }
    double seconds = double(a.num("--ms", 500)) / 1000.0;
    std::printf("rules: %s promotion table\n", R.name);
    std::printf("| position | pieces | legal moves | move lists per second | legal moves per second | perft depth | "
                "perft nodes | perft nodes per second | win-in-3 search, ms |\n");
    std::printf("| --- | --- | --- | --- | --- | --- | --- | --- | --- |\n");
    for (const auto& [name, sfen] : items) {
        Position pos(R);
        std::string err = loadSfen(sfen, pos);
        if (!err.empty()) {
            std::fprintf(stderr, "bench: %s: %s\n", name.c_str(), err.c_str());
            continue;
        }
        MoveList legal;
        generateLegal(pos, legal);
        auto t0 = std::chrono::steady_clock::now();
        uint64_t lists = 0;
        double dt = 0;
        do {
            for (int i = 0; i < 200; ++i) generateLegal(pos, legal);
            lists += 200;
            dt = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
        } while (dt < seconds);
        double listsPerSec = double(lists) / dt;
        int depth = name == "initial" ? 3 : 2;
        t0 = std::chrono::steady_clock::now();
        uint64_t nodes = perft(pos, depth);
        double pt = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
        t0 = std::chrono::steady_clock::now();
        int reps = 0;
        double mt = 0;
        do {
            findWinIn3(pos, legal);
            ++reps;
            mt = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
        } while (mt < seconds / 2);
        std::printf("| %s | %d | %zu | %.0f | %.1f M | %d | %llu | %.1f M | %.3f |\n", name.c_str(),
                    pos.pieces[0] + pos.pieces[1], legal.size(), listsPerSec, listsPerSec * double(legal.size()) / 1e6,
                    depth, static_cast<unsigned long long>(nodes), double(nodes) / pt / 1e6, mt * 1000.0 / reps);
        if (name == "initial") std::printf("| | | | | | | perft %d in %.3f s | | |\n", depth, pt);
    }
    return 0;
}

// mate FILE [--slow]: win in 1 and win in 3 of every SFEN line; --slow: also by brute force.
int runMate(const Rules& R, const std::vector<std::string>& argv) {
    Args a = parseArgs(argv);
    if (a.positional.empty()) {
        std::cerr << "mate: a file of SFEN lines is needed\n";
        return 2;
    }
    bool slow = a.has("--slow");
    std::ifstream f(a.positional[0]);
    long n = 0, w1 = 0, w3 = 0, bad = 0;
    for (const std::string& ln : readLines(f)) {
        if (isBlank(ln)) continue;
        size_t tab = ln.find('\t');
        std::string sfen = tab == std::string::npos ? ln : ln.substr(tab + 1);
        Position pos(R);
        std::string err = loadSfen(sfen, pos);
        if (!err.empty()) {
            std::cout << "error " << err << '\n';
            continue;
        }
        MoveList legal;
        generateLegal(pos, legal);
        int i1 = findWinIn1(pos, legal);
        int i3 = i1 >= 0 ? -1 : findWinIn3(pos, legal);
        ++n;
        w1 += i1 >= 0;
        w3 += i3 >= 0;
        std::cout << "win1 " << (i1 >= 0 ? moveString(legal[size_t(i1)]) : "-") << " win3 "
                  << (i3 >= 0 ? moveString(legal[size_t(i3)]) : "-");
        if (slow) {
            int s3 = i1 >= 0 ? -1 : findWinIn3Slow(pos, legal);
            bool same = s3 == i3;
            bad += !same;
            std::cout << (same ? " brute-force: same" : " brute-force: DIFFERENT");
        }
        std::cout << '\n';
    }
    std::cerr << n << " positions, " << w1 << " with a win in 1, " << w3 << " with a win in 3";
    if (slow) std::cerr << ", " << bad << " differences from brute force";
    std::cerr << '\n';
    return bad ? 1 : 0;
}

}  // namespace tai
