/*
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

#include "compiler/config.h"
#define STB_SPRINTF_IMPLEMENTATION

#include <gc/gc.h>

#include <readline/history.h>
#include <readline/readline.h>

#include <pthread.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <uv.h>

#include "compiler/core.h"
#include "compiler/logger.h"
#include "config.h"
#include "reader/reader.h"
#include "utils/stb_sprintf.h"

static constexpr int banner_len = 400;

int main() {
  // Initialize Boehm GC
  GC_INIT();

  compiler_t *compiler      = (compiler_t *)GC_MALLOC(sizeof(compiler_t));
  compiler_config_t *config = make_default_config();

  // With Boehm GC, we don't need to manually free anything.
  // The GC will automatically reclaim memory when it's no longer referenced.

  printf("\n");

  // TODO: parse the cli args and populate config
  compiler->config = config;

  // Initialize the compiler
  compiler_init(compiler);

  // Initialize readline and history
  rl_initialize();
  using_history();

  // Set maximum history size
  stifle_history(MAX_HISTORY_SIZE);

  // Load history from file
  read_history(compiler->config->history_file);

  char formatted_banner[banner_len];
  snprintf(formatted_banner, sizeof(formatted_banner),
           "\nSereneλ Bootstrap Compiler Version %s"
           "\nCopyright (C) 2019-2025 "
           "Sameer Rahmani <lxsameer@gnu.org>\n"
           "Serene comes with ABSOLUTELY NO WARRANTY;\n"
           "This is free software, and you are welcome\n"
           "to redistribute it under certain conditions; \n"
           "for details take a look at the LICENSE file.\n",
           SERENE_VERSION);

  printf("%s", formatted_banner);
  printf("\nType :quit or Ctrl+D to exit\n\n");

  char *input = {0};

  while ((input = readline("λ> ")) != nullptr) {
    if (!input) {
      printf("\nByeee!\n");
      break;
    }

    // Skip empty lines
    if (strlen(input) == 0) {
      continue;
    }

    add_history(input);

    if (strcmp(input, ":quit") == 0) {
      free(input); // NOLINT
      break;
    }

    // Create parser for this input
    parser *parser = create_parser(input);
    if (!parser) {
      printf("         ERROR: Failed to create parser (out of memory?)\n");
      printf("\n");
      return 1;
    }

    // Parse one complete expression
    syntax_t *result = parse(parser);

    // Check for parse errors
    if (parser_has_error(parser)) {
      printf("         ERROR: %s\n", parser_error_message(parser));
    } else if (result == NULL) {
      printf("         RESULT: (no expression - empty input or EOF)\n");
    } else {
      printf("         RESULT: ");
      print_syntax(result, 0);
      printf("\n");
    }

    LOG_ERROR(compiler, "hnthnthnt\n");
    printf("echooo ooooo ooo oo o\n");

    // readline malloc's a new buffer every time.
    free(input); // NOLINT
  }
  write_history(config->history_file);

  compiler_shutdown(compiler);

  return 0;
}
