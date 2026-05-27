/* -*- C -*-
 * Serene programming language
 * Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>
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

// Source manager. Owns the byte buffers backing parsed source code.
// Indexes them by the namespace they belong to. Supports loading from a
// file with the option to reload from disk later, plus REPL style
// accumulation. Tracks a persistent read cursor on each buffer so the
// reader can pick up exactly where it stopped between successive
// `chaos_read` calls.

#pragma once

#include <stddef.h>
#include <stdint.h>

typedef struct srn_namespace_t srn_namespace_t;
typedef struct srn_engine_t srn_engine_t;
typedef struct srn_src_manager_t srn_src_manager_t;

// ---------------------------------------------------------------------------
// Error codes
//
// Distinct non zero values returned by the internal file reading helper.
// Public functions in this header collapse them to nullptr or to the
// presence of an error. The macros are exposed so callers that want to
// surface specific failure modes later can switch on them.
// ---------------------------------------------------------------------------

// Successful operation.
#define SRN_SRC_OK 0
// fopen failed. The path could not be opened for reading.
#define SRN_SRC_ERR_OPEN (-1)
// fseek or ftell failed. The stream could not be positioned.
#define SRN_SRC_ERR_SEEK (-2)
// Memory allocation failed.
#define SRN_SRC_ERR_ALLOC (-3)
// fread returned fewer bytes than requested.
#define SRN_SRC_ERR_READ (-4)
// The file exists and could be read but contains zero bytes.
#define SRN_SRC_ERR_EMPTY (-5)
// Operation requires a buffer with a backing file path, but the buffer
// has none.
#define SRN_SRC_ERR_NO_PATH (-6)

typedef struct srn_src_buffer_t {
  // Path on disk this buffer is associated with. When not null,
  // srn_src_reload re-reads from here. A null value means the buffer
  // has no associated file, for example a fresh REPL session that has
  // not loaded one. A buffer can acquire a path later by being assigned
  // one, or lose its connection by being passed to a future detach
  // helper. Owned by the buffer and freed on shutdown.
  char *path;

  // The namespace this buffer corresponds to. The manager does
  // not own the namespace's lifetime.
  srn_namespace_t *ns;

  // Byte storage. `bytes[0..len]` is the live content. `bytes[len..cap]`
  // is unused capacity. Allocated through the engine's memory manager
  // and freed on shutdown.
  uint8_t *bytes;
  size_t len;
  size_t cap;

  // Persistent read cursor. Marks where the next chaos_read should
  // start. Moves forward only on successful reads. Survives appends.
  // Reload resets it to (0, 1, 1).
  size_t cursor;
  uint16_t line;
  uint16_t col;

  // The source manager that owns this buffer. Used to reach the engine
  // (and through it the memory manager) and any future source manager
  // level state the buffer needs.
  srn_src_manager_t *mgr;

  // Intrusive list link for the manager's "all owned buffers" chain.
  // Not used for lookup. Only for orderly cleanup on shutdown.
  struct srn_src_buffer_t *next;
} srn_src_buffer_t;

typedef struct srn_src_manager_t {
  // Engine that owns this source manager. Provides the memory manager
  // for allocations and the channel for any other resources the source
  // manager needs to reach.
  srn_engine_t *engine;

  // Head of the intrusive list of all buffers owned by this manager.
  // Lookup by namespace walks this list. Buffers are inserted at the
  // head. Iteration order is "most recently opened first."
  srn_src_buffer_t *head;
  size_t count;
} srn_src_manager_t;

// ---------------------------------------------------------------------------
// Lifecycle
// ---------------------------------------------------------------------------

// Initialize an empty source manager that hangs off the given engine.
[[gnu::nonnull(1, 2)]] void srn_src_manager_init(srn_src_manager_t *mgr,
                                                 srn_engine_t *engine);

// Free every buffer, byte array, and path string owned by the manager.
// After this returns, `mgr` is empty and may be reused with another
// init.
[[gnu::nonnull(1)]] void srn_src_manager_shutdown(srn_src_manager_t *mgr);

// ---------------------------------------------------------------------------
// Buffer creation
// ---------------------------------------------------------------------------

// Read the file at `path` into a fresh buffer associated with `ns`.
// The resulting buffer has its `path` set. Subsequent srn_src_reload
// calls re-read from this path. The path string is copied into the
// buffer. The caller may free its own copy after this returns. Returns
// nullptr if the file cannot be opened or read, or if memory
// allocation fails.
[[gnu::nonnull(1, 2, 3)]] srn_src_buffer_t *
srn_src_load_file(srn_src_manager_t *mgr, srn_namespace_t *ns,
                  const char *path);

// Create an empty buffer associated with `ns`, with no path set.
// Suitable for a REPL session that has not been associated with a file
// yet. A path can be assigned later when, for example, a file is
// loaded into the session.
[[gnu::nonnull(1, 2)]] srn_src_buffer_t *
srn_src_open_repl(srn_src_manager_t *mgr, srn_namespace_t *ns);

// ---------------------------------------------------------------------------
// Buffer mutation
// ---------------------------------------------------------------------------

// Append `len` bytes from `bytes` to the buffer. The cursor is NOT
// rewound. Any reader holding `buf` continues from its current
// position and naturally sees the freshly appended bytes once it
// reaches them. Returns SRN_SRC_OK on success or SRN_SRC_ERR_ALLOC if
// the buffer's storage cannot be grown to fit the new bytes.
// `len == 0` is a successful no-op.
[[gnu::nonnull(1, 2)]] int srn_src_append(srn_src_buffer_t *buf,
                                          const char *bytes, size_t len);

// Re-read the buffer's bytes from `buf->path`. Resets the cursor to
// position 0, line 1, column 1. Returns SRN_SRC_OK on success.
// Returns SRN_SRC_ERR_NO_PATH if the buffer has no associated path, or
// one of the SRN_SRC_ERR_* file reading codes (SRN_SRC_ERR_OPEN,
// SRN_SRC_ERR_SEEK, SRN_SRC_ERR_EMPTY, SRN_SRC_ERR_ALLOC,
// SRN_SRC_ERR_READ) when the file load fails. Any bytes appended after
// the original load are discarded.
[[gnu::nonnull(1)]] int srn_src_reload(srn_src_buffer_t *buf);

// ---------------------------------------------------------------------------
// Lookup
// ---------------------------------------------------------------------------

// Return the buffer currently registered for `ns`, or nullptr if none.
// Linear in the number of buffers. Expected to be a small constant.
[[gnu::nonnull(1, 2)]] srn_src_buffer_t *srn_src_for_ns(srn_src_manager_t *mgr,
                                                        srn_namespace_t *ns);
