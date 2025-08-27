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

#pragma once

#include "config.h"

#include <assert.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stddef.h> // max_align_t
#include <stdio.h>
#include <stdlib.h>

#define UNUSED(x) (void)(x)
#define EXPORT_AS(x) __attribute__((export_name(x)))

#if defined(__GNUC__) || defined(__clang__)
#define likely(x) __builtin_expect(!!(x), 1)
#define unlikely(x) __builtin_expect(!!(x), 0)
#else
#define likely(x) (x)
#define unlikely(x) (x)
#endif

typedef struct Compiler Compiler;
void compiler_shutdown(Compiler *c);

static inline void lscz_log(log_level_t level, const char *file, int line, const char *fmt, ...) {
  if (level >= DEFAULT_LOG_LEVEL) {
    va_list args;
    va_start(args, fmt);
    printf("[%s][%s:%d] ", log_level_to_string(level), file, line);
    vprintf(fmt, args);
    printf("\n");
    va_end(args);
  }
}

// TODO: Make these macros noop depending on the DEFAULT_LOG_LEVEL at compile time
void lscz_print_memory(const char *desc, void *addr, int len);
#if DEFAULT_LOG_LEVEL == TRACE
#define LOG_TRACE(...) lscz_log(TRACE, __FILE__, __LINE__, __VA_ARGS__)
#else
#define LOG_TRACE(...)
#endif

#if DEFAULT_LOG_LEVEL <= DEBUG
#define LOG_DEBUG(...) lscz_log(DEBUG, __FILE__, __LINE__, __VA_ARGS__)
#else
#define LOG_DEBUG(...)
#endif

#if DEFAULT_LOG_LEVEL <= INFO
#define LOG_INFO(...) lscz_log(INFO, __FILE__, __LINE__, __VA_ARGS__)
#else
#define LOG_INFO(...)
#endif
#if DEFAULT_LOG_LEVEL <= WARN
#define LOG_WARN(...) lscz_log(WARN, __FILE__, __LINE__, __VA_ARGS__)
#else
#define LOG_WARN(...)
#endif

#if DEFAULT_LOG_LEVEL <= ERR
#define LOG_ERROR(...) lscz_log(ERR, __FILE__, __LINE__, __VA_ARGS__)
#else
#define LOG_ERROR(...)
#endif

#define LOG_FATAL(...) lscz_log(FATAL, __FILE__, __LINE__, __VA_ARGS__)
// /TODO

static inline void panic(Compiler *c, const char *msg, const char *file, int line) {

  lscz_log(FATAL, file, line, msg);
  compiler_shutdown(c);
  abort();
}

static inline void ensure_nonnull(const void *p, const char *name, const char *msg,
                                  const char *file, int line) {

  assert(p && "nonnull guarantee violated");
  if (!p) {

    lscz_log(ERR, file, line, msg);
    lscz_log(ERR, file, line, name);
    abort();
  }
}

#define PANIC(c, msg) panic(c, msg, __FILE__, __LINE__)

#define CHECK_PTR(ptr) CHECK_PTR_MSG(ptr, "Panic: Null pointer")
#define CHECK_PTR_MSG(ptr, msg) ensure_nonnull((ptr), #ptr, msg, __FILE__, __LINE__)
