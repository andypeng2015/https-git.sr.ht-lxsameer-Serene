/* -*- C++ -*-
 * Serene programming language
 * Copyright (C) 2019-2025 Sameer Rahmani <lxsameer@lxsameer.com>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

#include <llvm/Support/CommandLine.h>
#include <llvm/Support/FormatVariadic.h>
#include <llvm/Support/raw_ostream.h>
#include <readline/history.h>
#include <readline/readline.h>
#include <string>

#include "config.h"
#include "logger.h"
#include "utils.h"

namespace cl = llvm::cl;

static std::string banner = llvm::formatv("\nSereneλ Bootstrap Compiler Version {0}"
                                          "\nCopyright (C) 2019-2025 "
                                          "Sameer Rahmani <lxsameer@gnu.org>\n"
                                          "Serene comes with ABSOLUTELY NO WARRANTY;\n"
                                          "This is free software, and you are welcome\n"
                                          "to redistribute it under certain conditions; \n"
                                          "for details take a look at the LICENSE file.\n",
                                          SERENE_VERSION);

static std::string art = "\n";

// TODO: Change the default value to be OS agnostic
static cl::opt<std::string> historyFile("h",
                                        cl::desc("The absolute path to the history file to use."),
                                        cl::value_desc("filename"), cl::init("~/.serene_history"));

int main(int argc, char *argv[]) {
  char *input;
  // initCompiler();
  // registerSereneCLOptions();

  cl::ParseCommandLineOptions(argc, argv, banner);

  llvm::outs() << banner << art;

  // serene::Options opts;
  // applySereneCLOptions(*ctx);

  // Initialize readline and history
  rl_initialize();
  using_history();

  // Set maximum history size
  stifle_history(MAX_HISTORY_SIZE);

  // Load history from file
  read_history(historyFile.c_str());

  while (1) {
    input = readline("λ> ");

    // Check for EOF (Ctrl+D)
    if (!input) {
      llvm::outs() << "\nByeee!\n";
      break;
    }

    // Skip empty lines
    if (strlen(input) == 0) {
      continue;
    }

    add_history(input);

    // Handle special commands
    if (strcmp(input, ":quit") == 0) {
      free(input); // NOLINT
      break;
    } else {
      llvm::outs() << "echooo ooooo ooo oo o\n";
    }
    // readline malloc's a new buffer every time.
    free(input); // NOLINT
  }

  // TODO: Respect XDG_CONFIG_HOME
  int res = write_history(historyFile.c_str());
  if (res != 0) {
    llvm::outs() << "W not save history file" << res;
  }

  clear_history();
  return 0;
}
