/* -*- C -*-
 * Serene programming language
 * Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>
 *
 * This library is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This library is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU Lesser General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public License
 * along with this library.  If not, see <https://www.gnu.org/licenses/>.
 */

#pragma once

/** @file
 The fiber-facing IO API: blocking-looking calls a fiber uses to do IO.

 Each call builds a request, suspends the calling fiber, and hands the request
 to the reactor; the fiber resumes with the result once the operation completes.
 The calling worker is never blocked -- it runs other fibers while this one is
 parked. These are the fiber-world replacements for the raw `read`/`write` and
 other similar IO related syscalls.

 Constraints: a call must run on a fiber that is on a worker (it suspends the
 fiber, so there must be one), and `fd` must be a pollable, non-blocking
 descriptor (socket, pipe, ...). Regular files will be offloaded to a threadpool
 by the reactor.
*/

#include <stddef.h>
#include <stdint.h>

/**
 * Read up to `len` bytes from `fd` into `buf`, suspending the calling fiber
 * until the operation completes rather than blocking its worker. `offset` is
 * the file offset, or -1 to read at the descriptor's current position. Returns
 * the number of bytes read, or a negative errno on failure.
 */
int64_t srn_fiber_read(int fd, void *buf, size_t len, int64_t offset);

/**
 * Write `len` bytes from `buf` to `fd`, suspending the calling fiber until the
 * operation completes rather than blocking its worker. `offset` is the file
 * offset, or -1 to write at the descriptor's current position. Returns the
 * number of bytes written, or a negative errno on failure.
 */
int64_t srn_fiber_write(int fd, const void *buf, size_t len, int64_t offset);

/**
 * Suspend the calling fiber for at least `duration_ns` nanoseconds, letting its
 * worker run other fibers meanwhile. Returns 0 on a normal wake (and, once
 * cancellation exists, a negative errno such as -ECANCELED if cut short).
 */
int srn_fiber_sleep(uint64_t duration_ns);
