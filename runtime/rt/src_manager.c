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

#include "serene/rt/src_manager.h"

#include <stdio.h>

#include "serene/rt/engine.h"
#include "serene/rt/mm/interface.h"
#include "serene/utils.h"

#include <string.h>

// Initial capacity used the first time a buffer's storage has to grow
// past zero. Applies to buffers opened empty and then appended to.
#define SRN_SRC_MIN_CAP 64

// ---------------------------------------------------------------------------
// Internal helpers
// ---------------------------------------------------------------------------

// Read the whole file at `path` into a fresh buffer allocated through
// `mm`. Returns SRN_SRC_OK on success and writes the buffer and length
// through the out parameters. On success `*out_bytes` is non null and
// `*out_len` is positive. Returns one of SRN_SRC_ERR_OPEN,
// SRN_SRC_ERR_SEEK, SRN_SRC_ERR_EMPTY, SRN_SRC_ERR_ALLOC, or
// SRN_SRC_ERR_READ to distinguish the failure mode. The out parameters
// are left untouched on failure.
static int read_file_bytes(srn_mm_t *mm, const char *path, uint8_t **out_bytes,
                           size_t *out_len) {
  FILE *f = fopen(path, "rb");
  if (f == nullptr) {
    return SRN_SRC_ERR_OPEN;
  }

  if (fseek(f, 0, SEEK_END) != 0) {
    UNUSED(fclose(f));
    return SRN_SRC_ERR_SEEK;
  }

  long size = ftell(f);
  if (size < 0) {
    UNUSED(fclose(f));
    return SRN_SRC_ERR_SEEK;
  }
  if (size == 0) {
    UNUSED(fclose(f));
    return SRN_SRC_ERR_EMPTY;
  }

  if (fseek(f, 0, SEEK_SET) != 0) {
    UNUSED(fclose(f));
    return SRN_SRC_ERR_SEEK;
  }

  uint8_t *buf = srn_mm_allocate(mm, (size_t)size);
  if (buf == nullptr) {
    UNUSED(fclose(f));
    return SRN_SRC_ERR_ALLOC;
  }

  size_t got = fread(buf, 1, (size_t)size, f);
  if (got != (size_t)size) {
    srn_mm_free(mm, buf);
    UNUSED(fclose(f));
    return SRN_SRC_ERR_READ;
  }
  UNUSED(fclose(f));

  *out_bytes = buf;
  *out_len   = (size_t)size;
  return SRN_SRC_OK;
}

// Allocate a zero initialized buffer, fill in the common fields, and
// link it into `mgr`'s list. `path` may be nullptr. When not null it
// is duplicated and stored in `buf->path`. Returns nullptr on
// allocation failure. On failure `mgr` is left unchanged.
static srn_src_buffer_t *alloc_buffer(srn_src_manager_t *mgr,
                                      srn_namespace_t *ns, const char *path) {
  PANIC_IF_NULL(mgr);
  PANIC_IF_NULL(ns);

  srn_mm_t *mm          = mgr->engine->mm;
  srn_src_buffer_t *buf = srn_mm_allocate(mm, sizeof(srn_src_buffer_t));
  if (buf == nullptr) {
    return nullptr;
  }
  memset(buf, 0, sizeof(*buf));

  buf->mgr = mgr;
  buf->ns  = ns;
  if (path != nullptr) {
    buf->path = srn_dup_str(mm, path);
    if (buf->path == nullptr) {
      srn_mm_free(mm, buf);
      return nullptr;
    }
  }

  buf->line = 1;
  buf->col  = 1;

  buf->next = mgr->head;
  mgr->head = buf;
  mgr->count += 1;
  return buf;
}

static void free_buffer(srn_src_buffer_t *buf) {
  srn_mm_t *mm = buf->mgr->engine->mm;
  srn_mm_free(mm, buf->bytes);
  srn_mm_free(mm, buf->path);
  srn_mm_free(mm, buf);
}

// Grow `buf->bytes` so that it can hold at least `needed` total bytes.
// Returns SRN_SRC_OK on success or SRN_SRC_ERR_ALLOC if the
// reallocation fails. The capacity grows geometrically (doubles),
// starting from SRN_SRC_MIN_CAP.
static int grow_to(srn_src_buffer_t *buf, size_t needed) {
  if (needed <= buf->cap) {
    return SRN_SRC_OK;
  }

  // TODO(lxsameer): Find a better way to be smarter about the rate of growth
  size_t new_cap = buf->cap == 0 ? SRN_SRC_MIN_CAP : buf->cap;
  while (new_cap < needed) {
    new_cap *= 2;
  }

  uint8_t *new_bytes =
      srn_mm_reallocate(buf->mgr->engine->mm, buf->bytes, new_cap);
  if (new_bytes == nullptr) {
    return SRN_SRC_ERR_ALLOC;
  }
  buf->bytes = new_bytes;
  buf->cap   = new_cap;
  return SRN_SRC_OK;
}

// ---------------------------------------------------------------------------
// Lifecycle
// ---------------------------------------------------------------------------

void srn_src_manager_init(srn_src_manager_t *mgr, srn_engine_t *engine) {
  mgr->engine = engine;
  mgr->head   = nullptr;
  mgr->count  = 0;
}

void srn_src_manager_shutdown(srn_src_manager_t *mgr) {
  srn_src_buffer_t *cur = mgr->head;
  while (cur != nullptr) {
    srn_src_buffer_t *next = cur->next;
    free_buffer(cur);
    cur = next;
  }
  mgr->head  = nullptr;
  mgr->count = 0;
}

// ---------------------------------------------------------------------------
// Buffer creation
// ---------------------------------------------------------------------------

srn_src_buffer_t *srn_src_load_file(srn_src_manager_t *mgr, srn_namespace_t *ns,
                                    const char *path) {
  PANIC_IF_NULL(mgr);
  PANIC_IF_NULL(ns);
  srn_mm_t *mm   = mgr->engine->mm;
  uint8_t *bytes = nullptr;
  size_t len     = 0;
  if (read_file_bytes(mm, path, &bytes, &len) != SRN_SRC_OK) {
    // TODO(lxsameer): Maybe set the error somewhere in engine for debugging
    // purposes?
    return nullptr;
  }

  srn_src_buffer_t *buf = alloc_buffer(mgr, ns, path);
  if (buf == nullptr) {
    srn_mm_free(mm, bytes);
    return nullptr;
  }
  buf->bytes = bytes;
  buf->len   = len;
  buf->cap   = len;
  return buf;
}

srn_src_buffer_t *srn_src_open_repl(srn_src_manager_t *mgr,
                                    srn_namespace_t *ns) {
  return alloc_buffer(mgr, ns, nullptr);
}

// ---------------------------------------------------------------------------
// Buffer mutation
// ---------------------------------------------------------------------------

int srn_src_append(srn_src_buffer_t *buf, const char *bytes, size_t len) {
  if (len == 0) {
    return SRN_SRC_OK;
  }
  int rc = grow_to(buf, buf->len + len);
  if (rc != SRN_SRC_OK) {
    return rc;
  }
  memcpy(buf->bytes + buf->len, bytes, len);
  buf->len += len;
  return SRN_SRC_OK;
}

int srn_src_reload(srn_src_buffer_t *buf) {
  if (buf->path == nullptr) {
    return SRN_SRC_ERR_NO_PATH;
  }

  srn_mm_t *mm       = buf->mgr->engine->mm;
  uint8_t *new_bytes = nullptr;
  size_t new_len     = 0;
  int rc             = read_file_bytes(mm, buf->path, &new_bytes, &new_len);
  if (rc != SRN_SRC_OK) {
    return rc;
  }

  srn_mm_free(mm, buf->bytes);
  buf->bytes  = new_bytes;
  buf->len    = new_len;
  buf->cap    = new_len;
  buf->cursor = 0;
  buf->line   = 1;
  buf->col    = 1;
  return SRN_SRC_OK;
}

// ---------------------------------------------------------------------------
// Lookup
// ---------------------------------------------------------------------------

srn_src_buffer_t *srn_src_for_ns(srn_src_manager_t *mgr, srn_namespace_t *ns) {
  for (srn_src_buffer_t *cur = mgr->head; cur != nullptr; cur = cur->next) {
    if (cur->ns == ns) {
      return cur;
    }
  }
  return nullptr;
}
