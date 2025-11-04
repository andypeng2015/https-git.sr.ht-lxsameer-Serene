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

// IMPORTANT NOTE:
// By Convention, all the data structures that in anyway may, interacting with
// them may result in an error, must use the ERROR_HEADER macro as the first
// member. For example:
//
// typedef struct foo {
//   ERROR_HEADER
//   bar other;
//   ...
// } foo;
//
// Following this convention let you use the error handling helpers from this
// header uniformly across the runtime library.

#pragma once
#define ERROR_HEADER srn_error_t *maybe_error;

typedef struct srn_context_t srn_context_t;

typedef enum srn_error_tag_t {
  ABSURD,
  SEQ_LIMIT_REACHED,
  INDEX_OUT_OF_BOUND,
  CORRUPTED_SEQ, // When the memory layout of a seq is incorrect
} srn_error_tag_t;

typedef struct srn_error_t {
  srn_error_tag_t tag;
  char *msg;
} srn_error_t;

srn_error_t *srn_make_error(const srn_context_t *ctx, srn_error_tag_t tag,
                            const char *msg);

#define ERR(ctx, err, msg) srn_make_error(ctx, err, msg)
#define IF_FAILED(data, block)                           \
  if (((srn_error_t *)(data))->maybe_error != nullptr) { \
    block                                                \
  }
