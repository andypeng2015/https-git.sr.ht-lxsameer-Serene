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
 */

#pragma once

#include <stdint.h>
#include <stdio.h>
#include <string.h>

#include <serene/rt/src_manager.h>

#include "base.h"

#define SRC_MGR_TESTS(X)                                                       \
  X("src_manager::init_empty", test_src_init_empty),                           \
      X("src_manager::open_repl_basic", test_src_open_repl_basic),             \
      X("src_manager::load_file_basic", test_src_load_file_basic),             \
      X("src_manager::load_file_missing", test_src_load_file_missing),         \
      X("src_manager::load_file_empty", test_src_load_file_empty),             \
      X("src_manager::append_grows", test_src_append_grows),                   \
      X("src_manager::append_zero_len", test_src_append_zero_len),             \
      X("src_manager::reload_no_path", test_src_reload_no_path),               \
      X("src_manager::reload_refreshes", test_src_reload_refreshes),           \
      X("src_manager::reload_discards_appends",                                \
        test_src_reload_discards_appends),                                     \
      X("src_manager::for_ns_finds", test_src_for_ns_finds),                   \
      X("src_manager::for_ns_missing", test_src_for_ns_missing),               \
      X("src_manager::shutdown_clears_list", test_src_shutdown_clears_list)

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

// Source manager only uses the namespace pointer for identity. Tests pass
// these sentinel values to avoid bringing the full namespace machinery
// into the test surface.
#define FAKE_NS_A ((srn_namespace_t *)(uintptr_t)0xA1A1A1A1u)
#define FAKE_NS_B ((srn_namespace_t *)(uintptr_t)0xB2B2B2B2u)

#define MAKE_SRC_MGR(engine_var, mgr_var) \
  srn_src_manager_t mgr_var;              \
  srn_src_manager_init(&mgr_var, engine_var)

#define SHUTDOWN_SRC_MGR(mgr_var) srn_src_manager_shutdown(&mgr_var)

static void write_temp_file(const char *path, const char *content,
                            size_t len) {
  FILE *f = fopen(path, "wb");
  TEST_ASSERT(f != nullptr);
  if (len > 0) {
    size_t n = fwrite(content, 1, len, f);
    TEST_ASSERT(n == len);
  }
  TEST_CHECK(fclose(f) == 0);
}

static void remove_temp_file(const char *path) {
  // remove may fail if the file is already gone. Ignore the result to
  // keep test teardown idempotent.
  (void)remove(path);
}

// ---------------------------------------------------------------------------
// Lifecycle
// ---------------------------------------------------------------------------

static void test_src_init_empty() {
  MAKE_ENGINE(mm, engine);
  MAKE_SRC_MGR(engine, mgr);

  TEST_CHECK(mgr.engine == engine);
  TEST_CHECK(mgr.head == nullptr);
  TEST_CHECK(mgr.count == 0);

  SHUTDOWN_SRC_MGR(mgr);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_src_shutdown_clears_list() {
  MAKE_ENGINE(mm, engine);
  MAKE_SRC_MGR(engine, mgr);

  TEST_ASSERT(srn_src_open_repl(&mgr, FAKE_NS_A) != nullptr);
  TEST_ASSERT(srn_src_open_repl(&mgr, FAKE_NS_B) != nullptr);
  TEST_CHECK(mgr.count == 2);

  SHUTDOWN_SRC_MGR(mgr);

  TEST_CHECK(mgr.head == nullptr);
  TEST_CHECK(mgr.count == 0);

  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// open_repl
// ---------------------------------------------------------------------------

static void test_src_open_repl_basic() {
  MAKE_ENGINE(mm, engine);
  MAKE_SRC_MGR(engine, mgr);

  srn_src_buffer_t *buf = srn_src_open_repl(&mgr, FAKE_NS_A);
  TEST_ASSERT(buf != nullptr);

  TEST_CHECK(buf->path == nullptr);
  TEST_CHECK(buf->ns == FAKE_NS_A);
  TEST_CHECK(buf->bytes == nullptr);
  TEST_CHECK(buf->len == 0);
  TEST_CHECK(buf->cap == 0);
  TEST_CHECK(buf->cursor == 0);
  TEST_CHECK(buf->line == 1);
  TEST_CHECK(buf->col == 1);
  TEST_CHECK(buf->mgr == &mgr);
  TEST_CHECK(mgr.head == buf);
  TEST_CHECK(mgr.count == 1);

  SHUTDOWN_SRC_MGR(mgr);
  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// load_file
// ---------------------------------------------------------------------------

static void test_src_load_file_basic() {
  const char *path    = "/tmp/serene_src_test_basic.txt";
  const char *content = "hello\nworld";
  write_temp_file(path, content, strlen(content));

  MAKE_ENGINE(mm, engine);
  MAKE_SRC_MGR(engine, mgr);

  srn_src_buffer_t *buf = srn_src_load_file(&mgr, FAKE_NS_A, path);
  TEST_ASSERT(buf != nullptr);

  TEST_CHECK(buf->path != nullptr);
  TEST_CHECK(strcmp(buf->path, path) == 0);
  TEST_CHECK(buf->ns == FAKE_NS_A);
  TEST_CHECK(buf->len == strlen(content));
  TEST_CHECK(buf->cap == buf->len);
  TEST_CHECK(memcmp(buf->bytes, content, buf->len) == 0);
  TEST_CHECK(buf->cursor == 0);
  TEST_CHECK(buf->line == 1);
  TEST_CHECK(buf->col == 1);
  TEST_CHECK(mgr.count == 1);

  SHUTDOWN_SRC_MGR(mgr);
  SHUTDOWN_ENGINE(mm, engine);
  remove_temp_file(path);
}

static void test_src_load_file_missing() {
  MAKE_ENGINE(mm, engine);
  MAKE_SRC_MGR(engine, mgr);

  srn_src_buffer_t *buf =
      srn_src_load_file(&mgr, FAKE_NS_A,
                        "/tmp/serene_src_test_nonexistent_path_xyz.txt");
  TEST_CHECK(buf == nullptr);
  TEST_CHECK(mgr.count == 0);
  TEST_CHECK(mgr.head == nullptr);

  SHUTDOWN_SRC_MGR(mgr);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_src_load_file_empty() {
  const char *path = "/tmp/serene_src_test_empty.txt";
  write_temp_file(path, nullptr, 0);

  MAKE_ENGINE(mm, engine);
  MAKE_SRC_MGR(engine, mgr);

  srn_src_buffer_t *buf = srn_src_load_file(&mgr, FAKE_NS_A, path);
  TEST_CHECK(buf == nullptr);
  TEST_CHECK(mgr.count == 0);

  SHUTDOWN_SRC_MGR(mgr);
  SHUTDOWN_ENGINE(mm, engine);
  remove_temp_file(path);
}

// ---------------------------------------------------------------------------
// append
// ---------------------------------------------------------------------------

static void test_src_append_grows() {
  MAKE_ENGINE(mm, engine);
  MAKE_SRC_MGR(engine, mgr);

  srn_src_buffer_t *buf = srn_src_open_repl(&mgr, FAKE_NS_A);
  TEST_ASSERT(buf != nullptr);

  TEST_CHECK(srn_src_append(buf, "abc", 3) == SRN_SRC_OK);
  TEST_CHECK(buf->len == 3);
  TEST_CHECK(buf->cap >= 3);
  TEST_CHECK(memcmp(buf->bytes, "abc", 3) == 0);

  TEST_CHECK(srn_src_append(buf, "def", 3) == SRN_SRC_OK);
  TEST_CHECK(buf->len == 6);
  TEST_CHECK(memcmp(buf->bytes, "abcdef", 6) == 0);

  // Force a capacity grow beyond the initial min size.
  char big[200];
  memset(big, 'x', sizeof(big));
  TEST_CHECK(srn_src_append(buf, big, sizeof(big)) == SRN_SRC_OK);
  TEST_CHECK(buf->len == 6 + sizeof(big));
  TEST_CHECK(buf->cap >= buf->len);
  TEST_CHECK(memcmp(buf->bytes, "abcdef", 6) == 0);

  SHUTDOWN_SRC_MGR(mgr);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_src_append_zero_len() {
  MAKE_ENGINE(mm, engine);
  MAKE_SRC_MGR(engine, mgr);

  srn_src_buffer_t *buf = srn_src_open_repl(&mgr, FAKE_NS_A);
  TEST_ASSERT(buf != nullptr);

  TEST_CHECK(srn_src_append(buf, "ignored", 0) == SRN_SRC_OK);
  TEST_CHECK(buf->len == 0);
  TEST_CHECK(buf->bytes == nullptr);

  SHUTDOWN_SRC_MGR(mgr);
  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// reload
// ---------------------------------------------------------------------------

static void test_src_reload_no_path() {
  MAKE_ENGINE(mm, engine);
  MAKE_SRC_MGR(engine, mgr);

  srn_src_buffer_t *buf = srn_src_open_repl(&mgr, FAKE_NS_A);
  TEST_ASSERT(buf != nullptr);

  int rc = srn_src_reload(buf);
  TEST_CHECK(rc == SRN_SRC_ERR_NO_PATH);

  SHUTDOWN_SRC_MGR(mgr);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_src_reload_refreshes() {
  const char *path = "/tmp/serene_src_test_reload.txt";
  write_temp_file(path, "first", 5);

  MAKE_ENGINE(mm, engine);
  MAKE_SRC_MGR(engine, mgr);

  srn_src_buffer_t *buf = srn_src_load_file(&mgr, FAKE_NS_A, path);
  TEST_ASSERT(buf != nullptr);
  TEST_CHECK(buf->len == 5);
  TEST_CHECK(memcmp(buf->bytes, "first", 5) == 0);

  // Replace the file's content on disk.
  write_temp_file(path, "second-bigger", 13);

  TEST_CHECK(srn_src_reload(buf) == SRN_SRC_OK);
  TEST_CHECK(buf->len == 13);
  TEST_CHECK(memcmp(buf->bytes, "second-bigger", 13) == 0);
  TEST_CHECK(buf->cursor == 0);
  TEST_CHECK(buf->line == 1);
  TEST_CHECK(buf->col == 1);

  SHUTDOWN_SRC_MGR(mgr);
  SHUTDOWN_ENGINE(mm, engine);
  remove_temp_file(path);
}

static void test_src_reload_discards_appends() {
  const char *path = "/tmp/serene_src_test_reload_discards.txt";
  write_temp_file(path, "abc", 3);

  MAKE_ENGINE(mm, engine);
  MAKE_SRC_MGR(engine, mgr);

  srn_src_buffer_t *buf = srn_src_load_file(&mgr, FAKE_NS_A, path);
  TEST_ASSERT(buf != nullptr);
  TEST_CHECK(srn_src_append(buf, "DEF", 3) == SRN_SRC_OK);
  TEST_CHECK(buf->len == 6);

  TEST_CHECK(srn_src_reload(buf) == SRN_SRC_OK);
  // Reload re-reads only what is on disk. The appended tail is gone.
  TEST_CHECK(buf->len == 3);
  TEST_CHECK(memcmp(buf->bytes, "abc", 3) == 0);

  SHUTDOWN_SRC_MGR(mgr);
  SHUTDOWN_ENGINE(mm, engine);
  remove_temp_file(path);
}

// ---------------------------------------------------------------------------
// Lookup
// ---------------------------------------------------------------------------

static void test_src_for_ns_finds() {
  MAKE_ENGINE(mm, engine);
  MAKE_SRC_MGR(engine, mgr);

  srn_src_buffer_t *a = srn_src_open_repl(&mgr, FAKE_NS_A);
  srn_src_buffer_t *b = srn_src_open_repl(&mgr, FAKE_NS_B);
  TEST_ASSERT(a != nullptr);
  TEST_ASSERT(b != nullptr);

  TEST_CHECK(srn_src_for_ns(&mgr, FAKE_NS_A) == a);
  TEST_CHECK(srn_src_for_ns(&mgr, FAKE_NS_B) == b);

  SHUTDOWN_SRC_MGR(mgr);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_src_for_ns_missing() {
  MAKE_ENGINE(mm, engine);
  MAKE_SRC_MGR(engine, mgr);

  srn_src_buffer_t *a = srn_src_open_repl(&mgr, FAKE_NS_A);
  TEST_ASSERT(a != nullptr);

  TEST_CHECK(srn_src_for_ns(&mgr, FAKE_NS_B) == nullptr);

  SHUTDOWN_SRC_MGR(mgr);
  SHUTDOWN_ENGINE(mm, engine);
}
