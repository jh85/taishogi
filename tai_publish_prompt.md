# Task: publish the repository as jh85/taishogi (public)

## Part 1: prepare the repository for publication

The repository will be public on GitHub as `jh85/taishogi`. The model is https://github.com/jh85/taikyokushogi2.

1. **Root `README.md`**, in the form of the Taikyoku one, shorter:
   - what Tai shogi is (25×25 board, 177 pieces a side, 93 kinds, no drops, promotion by capture);
   - what the repository holds: the specification with its piece data and initial position, the Lean 4 model, the golden test data, the C++ engine core (move generator, game state, mate checker, random player, game-length experiment);
   - the two promotion tables and how to choose one;
   - that the rules are a reconstruction: no authoritative rule set of Tai shogi exists, the sources disagree, and sections 1, 8 and 9 of the specification say what was adopted and why;
   - how to build and check each part, with pointers to `engine/README.md` and `golden/README.md`;
   - the main results in a few lines: perft 1 to 4 under both tables, the move limit and the experiment behind it;
   - the list of reports (`REPORT.md`, `REPORT-v0.1.md` to `REPORT-v0.4.md`, `engine/REPORT.md`) with one line each.
2. **`LICENSE`**: MIT, "Copyright (c) 2026 jh85", as in `taikyokushogi2`.
3. **`.gitignore`**: build output, caches, editor files, the CSV files of the experiment, Lean's saved perft outputs. `tai-shogi-step2-build.zip` stays out of the repository: add it to `.gitignore`.
4. **Checks before anything is pushed.** Report the result of each one.
   - Every commit has author and committer `jh85 <1856754+jh85@users.noreply.github.com>`, and no commit message has a `Co-authored-by` trailer. If a commit fails this, stop and report. Do not rewrite history on your own.
   - No secret, token or key in any file or in the history.
   - No file above 5 MB in the history. List the ten largest.
   - No absolute path of this machine, user name or host name in a committed file, other than in the reports where a path is part of what is reported. Fix the working tree where a script depends on one.
   - No third-party material: no code or data file of Shogitter's engine (`haitaka-variants`), no Ludii file, no copy of Wikipedia text beyond the short quotations of the specification. The specification names its sources and that is enough.
   - The scripts that need Shogitter's engine take its path as an argument and say in their help text where to get it.
5. **Fresh clone test.** Clone the repository into a temporary directory and, there, build the Lean project, build the engine with CMake and with `build.sh`, run `ctest`, and verify `golden/` under both tables. The README's commands must work as written.

## Part 2: publish

1. If `gh repo view jh85/taishogi` finds a repository, stop and report. Do not push to an existing one.
2. Otherwise `gh repo create jh85/taishogi --public --source . --remote origin` with a one-line description, and push the current branch. Push nothing else.
3. Clone from GitHub once more and compare the head commit with the local one.

## Rules

- Do not edit the three input files.
- Commit as `jh85 <1856754+jh85@users.noreply.github.com>`, with no `Co-authored-by` trailers.
- This task does push, once, in Part 2, and only after every check of Part 1 has passed. If a check fails and you cannot fix it without rewriting history or removing content, stop before Part 2 and report.
- At the end, print the URL, the head commit, the results of the checks, and anything I must decide.
