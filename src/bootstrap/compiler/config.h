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

#ifndef SRN_COMPILER_CONFIG_H
#define SRN_COMPILER_CONFIG_H

#include <gc/gc.h>
#include <stdatomic.h>
#include <stdio.h> // For stdout

#define DEFAULT_HISTORY_FILE ".serene_history"

typedef enum {
  SRN_LEVEL_TRACE = 0,
  SRN_LEVEL_DEBUG = 1,
  SRN_LEVEL_INFO = 2,
  SRN_LEVEL_ERROR = 4,
  SRN_LEVEL_FATAL = 5,
} srn_level_t;

typedef struct compiler_config {
  srn_level_t log_level;
  FILE *log_file;
  atomic_bool colorize;

  char history_file[FILENAME_MAX];
} compiler_config_t;

// THIS FUNCTION IS NOT THREAD SAFE
compiler_config_t *make_default_config();

#endif
