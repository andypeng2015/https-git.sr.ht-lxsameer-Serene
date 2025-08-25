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

#include "common.h"
#include "compiler.h"
#include "readline.h"

#define OPTPARSE_IMPLEMENTATION
#include "optparse.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int cmd_repl(CompilerConfig *c, char **argv) {
  UNUSED(argv);
  UNUSED(c);
  Compiler *compiler = compiler_init(*c);

  UNUSED(compiler);
  char *line;
  while ((line = readline("λ> ")) != NULL) {
    printf("You typed: %s\n", line);
    free(line);
  }
  return 0;
}

static int cmd_compile(CompilerConfig *c, char **argv) {
  UNUSED(argv);
  UNUSED(c);
  fprintf(stderr, "Not implemented yet.");
  return 1;
}

static void usage(FILE *f) {
  fprintf(f, "usage: lscz [-h] <repl|compile> [OPTION]...\n");
}

int main(int argc, char *argv[]) {
  UNUSED(argc);
  int i, option;
  char **subargv;
  struct optparse options;

  size_t number_of_load_paths = 0;
  CompilerConfig config       = {0};

  static const struct {
    char name[8];
    int (*cmd)(CompilerConfig *, char **);
  } cmds[] = {
      {"repl", cmd_repl},
      {"compile", cmd_compile},
  };

  int ncmds = sizeof(cmds) / sizeof(*cmds);

  optparse_init(&options, argv);
  options.permute = 0;
  while ((option = optparse(&options, "l:h")) != -1) {
    switch (option) {
      case 'h':
        usage(stdout);
        return 0;
      case 'l':
        config.load_paths[number_of_load_paths++] = options.optarg;
    }
  }
  subargv = argv + options.optind;
  if (!subargv[0]) {
    fprintf(stderr, "%s: missing subcommand\n", argv[0]);
    usage(stderr);
    return 1;
  }

  for (i = 0; i < ncmds; i++) {
    if (!strcmp(cmds[i].name, subargv[0])) {
      return cmds[i].cmd(&config, subargv);
    }
  }
  fprintf(stderr, "%s: invalid subcommand: %s\n", argv[0], subargv[0]);
  return 1;
}
