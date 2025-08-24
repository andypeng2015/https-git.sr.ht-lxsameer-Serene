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
#include <assert.h>
#include <stdbool.h>
#include <stddef.h> // max_align_t

#define UNUSED(x) (void)(x)
#define EXPORT_AS(x) __attribute__((export_name(x)))

/* static inline void ensure_nonnull(const void *p, const char *name, const char *msg, */
/*                                   const char *file, int line); */

/* #define CHECK_PTR(ptr) CHECK_PTR_MSG(ptr, "Panic: Null pointer") */
/* #define CHECK_PTR_MSG(ptr, msg) ensure_nonnull((ptr), #ptr, msg, __FILE__, __LINE__) */

#if defined(__GNUC__) || defined(__clang__)
#define likely(x) __builtin_expect(!!(x), 1)
#define unlikely(x) __builtin_expect(!!(x), 0)
#else
#define likely(x) (x)
#define unlikely(x) (x)
#endif
