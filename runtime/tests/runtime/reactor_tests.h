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

#pragma once

#include "base.h"

// io_uring is Linux-only (liburing.h does not exist elsewhere), so the whole
// smoke test is guarded to Linux. The consumer (main.c) only references
// REACTOR_TESTS under the same guard.
#if defined(__linux__)

// liburing.h references AT_FDCWD and id_t/idtype_t in its inline helpers but
// does not include the headers that define them, so pull those in first.
#  include <fcntl.h>
#  include <liburing.h>
#  include <sys/types.h>
#  include <sys/wait.h>

#  define REACTOR_TESTS(X) X("io_uring::smoke", test_io_uring_smoke)

// Smoke test: liburing links, a ring initialises, and a no-op round-trips with
// its user_data intact. This validates the io_uring dependency before the
// reactor is built on it. It does not touch the fiber subsystem -- the reactor
// does not exist yet.
//
// io_uring may be unavailable at runtime even when the kernel supports it: a
// sandbox seccomp filter can return ENOSYS for io_uring_setup. In that case the
// test skips -- the dependency still builds and links, it just cannot run here.
static void test_io_uring_smoke() {
  struct io_uring ring;
  int rc = io_uring_queue_init(8, &ring, 0);
  if (rc != 0) {
    TEST_SKIP("io_uring unavailable (io_uring_queue_init rc=%d)", rc);
    return;
  }

  // user_data carries a pointer, mirroring how the reactor will tag an op with
  // the address of its on-stack request.
  int token                = 0;
  struct io_uring_sqe *sqe = io_uring_get_sqe(&ring);
  TEST_ASSERT(sqe != nullptr);
  io_uring_prep_nop(sqe);
  io_uring_sqe_set_data(sqe, &token);

  TEST_CHECK(io_uring_submit(&ring) == 1);

  struct io_uring_cqe *cqe = nullptr;
  rc                       = io_uring_wait_cqe(&ring, &cqe);
  TEST_ASSERT(rc == 0);
  TEST_CHECK(io_uring_cqe_get_data(cqe) == &token);
  TEST_CHECK(cqe->res == 0);
  io_uring_cqe_seen(&ring, cqe);

  io_uring_queue_exit(&ring);
}
#else
#  define REACTOR_TESTS(X)
#endif // defined(__linux__)
