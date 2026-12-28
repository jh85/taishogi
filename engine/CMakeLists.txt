cmake_minimum_required(VERSION 3.16)
project(tai_engine LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
  set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Threads REQUIRED)

if(MSVC)
  add_compile_options(/W4)
else()
  add_compile_options(-Wall -Wextra -Wpedantic)
endif()

# Only for the measurement of REPORT.md section 2: -DTAI_FIXED_TABLE=ON fixes the default promotion
# table at compile time. Such a build cannot play under the English Wikipedia option.
option(TAI_FIXED_TABLE "Fix the default promotion table at compile time (measurement only)" OFF)
if(TAI_FIXED_TABLE)
  add_compile_definitions(TAI_FIXED_TABLE)
endif()

# The piece tables (src/piece_data.inc) are generated from ../tai_pieces.json and ../tai_startpos.sfen
# by scripts/gen_tables.py and kept in the source tree. `cmake --build build --target tables`
# regenerates them; the test `tables_up_to_date` fails if they are stale.
find_package(Python3 COMPONENTS Interpreter)
if(Python3_FOUND)
  add_custom_target(tables
    COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/scripts/gen_tables.py
    COMMENT "Generating src/piece_data.inc from tai_pieces.json and tai_startpos.sfen")
endif()

add_library(tai STATIC
  src/tables.cpp
  src/position.cpp
  src/movegen.cpp
  src/game.cpp
  src/mate.cpp
  src/blocks.cpp
  src/player.cpp
  src/selfplay.cpp)
target_include_directories(tai PUBLIC src)
target_link_libraries(tai PUBLIC Threads::Threads)

add_executable(tai-engine src/main.cpp)
target_link_libraries(tai-engine PRIVATE tai)

add_executable(tai-tests tests/test_engine.cpp)
target_link_libraries(tai-tests PRIVATE tai)

enable_testing()
set(GOLDEN ${CMAKE_CURRENT_SOURCE_DIR}/../golden)
set(ENGINE $<TARGET_FILE:tai-engine>)
if(NOT TAI_FIXED_TABLE)
  add_test(NAME unit COMMAND tai-tests)
endif()
# The default promotion table (golden/README.md says which files belong to which table).
add_test(NAME golden_special COMMAND tai-engine verify ${GOLDEN}/special.txt)
add_test(NAME golden_games COMMAND tai-engine verify ${GOLDEN}/games.txt)
add_test(NAME golden_sfen COMMAND tai-engine verify ${GOLDEN}/sfen.txt)
add_test(NAME golden_games_limit COMMAND tai-engine verify ${GOLDEN}/games-limit.txt)
add_test(NAME golden_perft COMMAND tai-engine verify ${GOLDEN}/perft.txt 3)
# Depth 4 (8.7 billion nodes): about 2 minutes of processor time; verify uses all threads.
add_test(NAME golden_perft4 COMMAND tai-engine verify ${GOLDEN}/perft.txt 4)
add_test(NAME golden_positions
  COMMAND sh -c "gzip -dc ${GOLDEN}/positions-games-*.txt.gz ${GOLDEN}/positions-random-*.txt.gz | ${ENGINE} verify -")
# The English Wikipedia option.
if(NOT TAI_FIXED_TABLE)
  add_test(NAME golden_enwiki_special COMMAND tai-engine --promotion enwiki verify ${GOLDEN}/special-enwiki.txt)
  add_test(NAME golden_enwiki_games COMMAND tai-engine --promotion enwiki verify ${GOLDEN}/games-enwiki.txt)
  add_test(NAME golden_enwiki_sfen COMMAND tai-engine --promotion enwiki verify ${GOLDEN}/sfen-enwiki.txt)
  add_test(NAME golden_enwiki_games_limit COMMAND tai-engine --promotion enwiki verify ${GOLDEN}/games-limit-enwiki.txt)
  add_test(NAME golden_enwiki_perft COMMAND tai-engine --promotion enwiki verify ${GOLDEN}/perft-enwiki.txt 3)
  add_test(NAME golden_enwiki_perft4
    COMMAND tai-engine --promotion enwiki verify ${GOLDEN}/perft-enwiki.txt 4)
  add_test(NAME golden_enwiki_positions
    COMMAND sh -c "gzip -dc ${GOLDEN}/positions-enwiki-*.txt.gz | ${ENGINE} --promotion enwiki verify -")
endif()
if(Python3_FOUND)
  add_test(NAME tables_up_to_date
    COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/scripts/gen_tables.py --check)
endif()
