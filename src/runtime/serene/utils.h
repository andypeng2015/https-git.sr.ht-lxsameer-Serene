/* -*- C -*-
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

// Global master switch for local debugging (default off).
// Read more on this further down
#ifndef SERENE_DEBUG
#  define SERENE_DEBUG 0
#endif

#include <stdarg.h>
#include <stddef.h>
#include <stdio.h>

#define UNUSED(x) (void)(x)

[[noreturn]] void srn_panic(const char *msg, const char *file, size_t line,
                            const char *fn);

#define PANIC(msg) srn_panic(msg, __FILE__, __LINE__, __func__)
#define PANIC_WITH_CTX(ctx, msg) \
  srn_shutdown_context(ctx);     \
  PANIC(msg)

#define PANIC_IF(cond, msg) \
  do {                      \
    if (cond) {             \
      PANIC(msg);           \
    }                       \
  } while (0)

#define PANIC_IF_NULL(ptr) PANIC_IF((ptr) == nullptr, "Null pointer")

#define SNPRINTF(buf, s, f, ...)                                \
  do {                                                          \
    int i = snprintf(buf, (s) + 1, f, __VA_ARGS__);             \
    if (i < 0) {                                                \
      PANIC("[snprintf] A negative return value");              \
    }                                                           \
    if (i >= (int)(s)) {                                        \
      PANIC("[snprintf] Written bytes are more than expected"); \
    }                                                           \
  } while (0)

#define SHOULD_NOT_HAPPEN PANIC("This should not happen")
#define PANIC_ON_ERR(interr) \
  if ((interr) < 0) {        \
    SHOULD_NOT_HAPPEN;       \
  }

// -----------------------------------------------------------------------------
// Development Debugging helpers
// These helpers are for local development only and can be turned on by setting
// the `SERENE_DEBUG` flag to `1`.
//
// These helpers are pretty much manual, meaning that developers should edit
// the values if they want different behaviour.
//
// Each module should define their own debug wrapper macro for example, in gc.h:
//
// #define GC_LOG(FMT, ...) DBG("GC", FMT __VA_OPT__(, ) __VA_ARGS__)
//
// IMPORTANT NOTES:
//  - DO NOT USE THE FUNCTIONS DIRECTLY, instead use the debugging macros.
//  - These functions are NOT thread safe, just because we don't need them to.
// -----------------------------------------------------------------------------

#if defined(__clang__) || defined(__GNUC__)
#  define SRN_ATTR_COLD      [[gnu::cold]]
#  define SRN_ATTR_FMT(a, b) [[gnu::format(__printf__, a, b)]]
#else
#  define SRN_ATTR_COLD
#  define SRN_ATTR_FMT(a, b)
#endif

// These helpers are available only in debug mode
#if SERENE_DEBUG

// default output
#  define SRN_DBG_OUT stdout

SRN_ATTR_COLD static inline void srn_dbg_prefix(FILE *out, const char *prefix,
                                                const char *file, int line,
                                                const char *func) {

  int res = fprintf(out, "[%s]%s:%d:(%s): ", prefix == nullptr ? "SRN" : prefix,
                    file, line, func);
  if (res < 0) {
    SHOULD_NOT_HAPPEN;
  }
}

SRN_ATTR_COLD static inline void srn_dbg_vlog(FILE *out, const char *prefix,
                                              const char *file, int line,
                                              const char *func, const char *fmt,
                                              va_list ap) {
  // atomic line writes
  srn_dbg_prefix(out, prefix, file, line, func);
  PANIC_ON_ERR(vfprintf(out, fmt, ap));
  PANIC_ON_ERR(fputc('\n', out));
}

SRN_ATTR_COLD SRN_ATTR_FMT(6, 7) static inline void srn_dbg_log(
    FILE *out, const char *prefix, const char *file, int line, const char *func,
    const char *fmt, ...) {

  va_list ap;
  va_start(ap, fmt);
  srn_dbg_vlog(out, prefix, file, line, func, fmt, ap);
  va_end(ap);
}

SRN_ATTR_COLD static inline void
srn_dbg_hexdump_here(FILE *out, const char *file, int line, const char *func,
                     const void *data, size_t len) {
  const unsigned char *p = (const unsigned char *)data;
  srn_dbg_prefix(out, "Hexdump", file, line, func);
  UNUSED(fprintf(out, "hexdump %zu bytes\n", len));
  for (size_t i = 0; i < len; i += 16) {
    UNUSED(fprintf(out, "  %08zx  ", i));
    for (size_t j = 0; j < 16; ++j) {
      if (i + j < len) {
        UNUSED(fprintf(out, "%02x ", p[i + j]));
      } else {
        UNUSED(fputs("   ", out));
      }
    }

    UNUSED(fputs(" ", out));
    for (size_t j = 0; j < 16 && i + j < len; ++j) {
      unsigned char c = p[i + j];
      UNUSED(fputc((c >= 32 && c < 127) ? c : '.', out));
    }
    UNUSED(fputc('\n', out));
  }
}

#  define DBG(PREFIX, FMT, ...)                                    \
    srn_dbg_log(SRN_DBG_OUT, PREFIX, __FILE__, __LINE__, __func__, \
                FMT __VA_OPT__(, ) __VA_ARGS__)
#  define DBG_HEX(PTR, LEN)                                                \
    srn_dbg_hexdump_here(SRN_DBG_OUT, __FILE__, __LINE__, __func__, (PTR), \
                         (LEN))

#else // if SERENE_DEBUG
#  define DBG(...) \
    do {           \
    } while (0)
#  define DBG_HEX(...) \
    do {               \
    } while (0)
#  define DBG_ASSERT(x) \
    do {                \
      (void)sizeof(x);  \
    } while (0)
#endif // if SERENE_DEBUG
