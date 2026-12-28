// Command line of the Tai shogi engine. See README.md.
#include <cstring>
#include <fstream>
#include <iostream>
#include <string>
#include <thread>
#include <vector>

#include "tools.h"

using namespace tai;

static const char* kUsage =
    "usage: tai-engine [--promotion default|enwiki] [--limit N|rule] COMMAND ...\n"
    "  golden FILE              legal moves of every SFEN line (format: ../golden/README.md)\n"
    "  strings FILE             every other valid move string with its canonical string\n"
    "  game FILE                replay games: an SFEN line, one move per line, blank line between games\n"
    "  perft FILE DEPTH [T]     perft of the first SFEN line, with the count below every first move; T threads\n"
    "  count FILE DEPTH         perft at DEPTH of every SFEN line\n"
    "  verify FILE|- [DEPTH [T]]  compare a file of ../golden/ with the engine (perft lines up to DEPTH, default 3)\n"
    "  mate FILE [--slow]       win in 1 / win in 3 of every SFEN line (--slow: also by brute force)\n"
    "  bench [FILE]             speed on the initial position and on FILE's positions\n"
    "  genpos [options]         SFENs sampled from games\n"
    "  selfplay [options]       the game-length experiment, CSV output\n"
    "  replay GAME_SEED [--avoid] [--no-mate] [--at N,...]   one game of the experiment with all its moves\n"
    "FILE may be - for standard input. --promotion (default: default) is the promotion table of spec\n"
    "section 4; --enwiki is short for --promotion enwiki. --limit is a move limit in plies; `rule` is the\n"
    "limit of spec section 6 (10,000). selfplay and replay use the limit of the rules when none is given;\n"
    "game replays a record without a limit when none is given.\n";

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    PromotionTable table = PromotionTable::Default;
    int64_t limit = -1;
    bool haveLimit = false;
    std::vector<std::string> args;
    for (int i = 1; i < argc; ++i) {
        std::string a = argv[i];
        if (a == "--promotion" && i + 1 < argc) {
            if (!parsePromotionTable(argv[++i], table)) {
                std::cerr << "unknown promotion table '" << argv[i] << "': default or enwiki\n";
                return 2;
            }
        } else if (a == "--enwiki") {
            table = PromotionTable::EnWiki;
        } else if (a == "--limit" && i + 1 < argc) {
            std::string v = argv[++i];
            limit = v == "rule" ? kMoveLimit : std::stoll(v);
            haveLimit = true;
        } else {
            args.push_back(a);
        }
    }
    if (args.empty()) {
        std::cerr << kUsage;
        return 2;
    }
    const Rules& R = rulesFor(table);
    std::string cmd = args[0];
    std::vector<std::string> rest(args.begin() + 1, args.end());
    if (haveLimit) {
        rest.push_back("--limit");
        rest.push_back(std::to_string(limit));
    }
    if (cmd == "selfplay") return runSelfplay(R, rest);
    if (cmd == "replay") return runReplay(R, rest);
    if (cmd == "genpos") return runGenpos(R, rest);
    if (cmd == "bench") return runBench(R, rest);
    if (cmd == "mate") return runMate(R, rest);

    if (args.size() < 2) {
        std::cerr << kUsage;
        return 2;
    }
    std::ifstream file;
    if (args[1] != "-") {
        file.open(args[1], std::ios::binary);
        if (!file) {
            std::cerr << "cannot open " << args[1] << '\n';
            return 2;
        }
    }
    std::istream& in = args[1] == "-" ? std::cin : file;
    unsigned hw = std::thread::hardware_concurrency();
    if (cmd == "golden") {
        printGolden(R, in, std::cout);
    } else if (cmd == "strings") {
        printStrings(R, in, std::cout);
    } else if (cmd == "game") {
        printGames(R, in, std::cout, limit);
    } else if (cmd == "perft" && args.size() >= 3) {
        int threads = args.size() >= 4 ? std::stoi(args[3]) : 1;
        if (!printPerft(R, in, std::cout, std::stoi(args[2]), threads)) {
            std::cerr << "perft: the first line is not a position\n";
            return 1;
        }
    } else if (cmd == "count" && args.size() >= 3) {
        printCount(R, in, std::cout, std::stoi(args[2]));
    } else if (cmd == "verify") {
        int depth = args.size() >= 3 ? std::stoi(args[2]) : 3;
        int threads = args.size() >= 4 ? std::stoi(args[3]) : int(hw ? hw : 1);
        long bad = verifyGolden(R, in, std::cout, depth, threads);
        if (bad < 0) std::cout << "nothing to check in this file\n";
        return bad == 0 ? 0 : 1;
    } else {
        std::cerr << kUsage;
        return 2;
    }
    std::cout.flush();
    return 0;
}
