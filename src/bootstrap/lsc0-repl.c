/* Serene programming language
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

#include <locale.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <readline/history.h>
#include <readline/readline.h>

#include "config.h"
#include "utils.h"
#include "logger.h"
#include "cwalk/cwalk.h"
#include "compiler/state.h"

int main(int argc, char **argv) {

  UNUSED(argc);
  UNUSED(argv);

  State state = {
      .log_level = DEBUG,
      .ns        = (char *)"serene.core",
  };

  char *input;
  char history_path[2048];
  char *home_dir   = getenv("HOME");
  char *config_dir = getenv("XDG_CONFIG_HOME");

  // Set locale for UTF-8 support
  setlocale(LC_ALL, "");

  if (config_dir) {
    cwk_path_join(config_dir, HISTORY_FILE, history_path, sizeof(history_path));
  } else {
    if (home_dir) {
      cwk_path_join(home_dir, HISTORY_FILE, history_path, sizeof(history_path));
    } else {
      cwk_path_join(".", HISTORY_FILE, history_path, sizeof(history_path));
    }
  }

  // Initialize readline and history
  rl_initialize();
  using_history();

  // Set maximum history size
  stifle_history(MAX_HISTORY_SIZE);

  // Load history from file
  if (read_history(history_path) != 0) {
    lsc_debug(
        &state,
        u8"No existing history file found (this is normal for first run)\n");
  }

  lsc_info(&state, u8"Sereneλ bootstrap REPL.\n");
  lsc_info(&state, u8"Use ':help' for more info.\n");

  while (1) {
    // Read input with readline (supports UTF-8 and command history)
    input = readline("λ> ");

    // Check for EOF (Ctrl+D)
    if (!input) {
      printf("\nByeee!\n");
      break;
    }

    // Skip empty lines
    if (strlen(input) == 0) {
      free(input);
      continue;
    }

    add_history(input);

    // Handle special commands
    if (strcmp(input, ":quit") == 0) {
      free(input);
      break;
    } else {
      printf("You entered: %s\n", input);
    }

    free(input);
  }

  // Save history to file
  if (write_history(history_path) != 0) {
    lsc_warn(&state, u8"Warning: Could not save history file");
  }

  // Clean up
  clear_history();

  return 0;
}
