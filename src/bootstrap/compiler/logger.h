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

#ifndef SRN_COMPILER_LOGGER_H
#define SRN_COMPILER_LOGGER_H

#include "compiler/config.h"
#include "utils.h"
#include <gc.h>
#include <stdarg.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h> // For isatty
#include <uv.h>

// Plan:
// 1) use uv_fs_* and fd 2 3 if the target file was not provided
// 2) open the file in srn_init
// 3) wrap uv_write to log.
// 4) add notes about the logger being for debugging and not for diagnostics of the compiler

typedef struct compiler compiler_t;

static const char *const SRN_LEVEL_NAMES[] = {
    [SRN_LEVEL_TRACE] = "TRACE", [SRN_LEVEL_DEBUG] = "DEBUG", [SRN_LEVEL_INFO] = "INFO ",
    [SRN_LEVEL_ERROR] = "ERROR", [SRN_LEVEL_FATAL] = "FATAL",
};

// Source location information
typedef struct {
  const char *file;
  const char *func;
  int line;
} srn_location_t;

// Log entry structure
typedef struct srn_entry {
  srn_level_t level;
  srn_location_t location;
  // size_t thread_id;
  char *message;
} srn_entry_t;

typedef struct {
  typeof(stdout) file;
  atomic_bool colorize;
  // atomic_bool include_thread_id;
  atomic_int min_level; // srn_level_t as atomic int
} srn_output_config_t;

// Color codes for terminal output
static const char *const SRN_COLORS[] = {
    [SRN_LEVEL_TRACE] = "\033[37m", // White
    [SRN_LEVEL_DEBUG] = "\033[36m", // Cyan
    [SRN_LEVEL_INFO] = "\033[32m",  // Green
    [SRN_LEVEL_ERROR] = "\033[31m", // Red
    [SRN_LEVEL_FATAL] = "\033[35m"  // Magenta
};

static const char *const SRN_RESET_COLOR = "\033[0m";

compiler_config_t *compiler_get_config(compiler_t *compiler);

static inline void srn_output_entry(const srn_entry_t *entry, const compiler_config_t *config) {
  if (entry->level < config->log_level) {
    return;
  }

  typeof(stdout) output = config->log_file;

  if (!output) {
    output = stdout;
  }

  bool colorize = atomic_load(&config->colorize);
  // bool include_thread_id = atomic_load(&config->include_thread

  // Start with color if enabled
  if ((int)colorize && isatty(fileno(output))) {
    fprintf(output, "%s", SRN_COLORS[entry->level]);
  }

  // Thread ID
  /* if (include_thread_id) { */
  /*   fprintf(output, "[T:%zu] ", entry->thread_id); */
  /* } */

  fprintf(output, "[%s] ", SRN_LEVEL_NAMES[entry->level]);

  // Source location
  const char *filename = strrchr(entry->location.file, '/');
  filename = filename ? filename + 1 : entry->location.file;
  fprintf(output, "[%s:%d:%s] ", filename, entry->location.line, entry->location.func);

  fprintf(output, "%s", entry->message);

  // Reset color if enabled
  if ((int)colorize && isatty(fileno(output))) {
    fprintf(output, "%s", SRN_RESET_COLOR);
  }

  fprintf(output, "\n");
  fflush(output);
}

int srn_logger_init(compiler_t *compiler);

void srn_logger_shutdown(compiler_t *compiler);
// Core logging function
static inline void srn_log_impl(compiler_t *compiler, srn_level_t level,
                                const srn_location_t *location, const char *format, va_list args) {

  compiler_config_t *config = compiler_get_config(compiler);
  srn_level_t min_level = config->log_level;

  if (level < min_level) {
    return;
  }

  // Calculate message length
  va_list args_copy;
  va_copy(args_copy, args);
  int msg_len = vsnprintf(NULL, 0, format, args_copy);
  va_end(args_copy);

  assert(msg_len > 0);
  if (msg_len < 0) {
    return;
  }

  srn_entry_t *entry = (srn_entry_t *)GC_malloc(sizeof(srn_entry_t));
  CHECK_PTR(entry);
  entry->message = (char *)GC_malloc_atomic((size_t)msg_len + 1);
  CHECK_PTR(entry->message);

  vsnprintf(entry->message, (size_t)msg_len + 1, format, args);

  entry->level = level;
  entry->location = *location;
  // entry->thread_id = srn_get_thread_id();

  // TODO: Move this to async handler later
  srn_output_entry(entry, config);
}

// Wrapper function for variadic arguments
static inline void srn_log(compiler_t *compiler, srn_level_t level, const char *file,
                           const char *func, int line, const char *format, ...) {
  srn_location_t location = {.file = file, .func = func, .line = line};
  va_list args;
  va_start(args, format);
  srn_log_impl(compiler, level, &location, format, args);
  va_end(args);
}

// Convenience macros that use global compiler instance
#define SRN_TRACE(g_compiler, ...)                                                                 \
  srn_log(g_compiler, SRN_LEVEL_TRACE, __FILE__, __func__, __LINE__, __VA_ARGS__)

#define SRN_DEBUG(g_compiler, ...)                                                                 \
  srn_log(g_compiler, SRN_LEVEL_DEBUG, __FILE__, __func__, __LINE__, __VA_ARGS__)

#define SRN_INFO(g_compiler, ...)                                                                  \
  srn_log(g_compiler, SRN_LEVEL_INFO, __FILE__, __func__, __LINE__, __VA_ARGS__)

#define SRN_WARN(g_compiler, ...)                                                                  \
  srn_log(g_compiler, SRN_LEVEL_WARN, __FILE__, __func__, __LINE__, __VA_ARGS__)

#define SRN_ERROR(g_compiler, ...)                                                                 \
  srn_log(g_compiler, SRN_LEVEL_ERROR, __FILE__, __func__, __LINE__, __VA_ARGS__)

#define SRN_FATAL(g_compiler, ...)                                                                 \
  srn_log(g_compiler, SRN_LEVEL_FATAL, __FILE__, __func__, __LINE__, __VA_ARGS__)

// General logging macros (using GENERAL topic)
#define LOG_TRACE(c, ...) SRN_TRACE(c, __VA_ARGS__)
#define LOG_DEBUG(c, ...) SRN_DEBUG(c, __VA_ARGS__)
#define LOG_INFO(c, ...) SRN_INFO(c, __VA_ARGS__)
#define LOG_WARN(c, ...) SRN_WARN(c, __VA_ARGS__)
#define LOG_ERROR(c, ...) SRN_ERROR(c, __VA_ARGS__)
#define LOG_FATAL(c, ...) SRN_FATAL(c, __VA_ARGS__)

#endif
