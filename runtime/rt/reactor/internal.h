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

#include "serene/rt/fiber/thread.h"
#include "serene/rt/reactor.h"

struct srn_reactor_t {
  srn_engine_t *engine;

  /// The chosen kernel mechanism and its private state, set at activation.
  const srn_reactor_backend_t *backend;
  void *backend_state;

  /// The reactor thread and its run flag. The thread loops until `running` is
  /// cleared and it is roused.
  srn_thread_t thread;
  _Atomic bool running;

  /// Operations submitted but not yet completed. Quiescence needs this to reach
  /// zero. Bumped on submit, dropped when a completion is posted.
  _Atomic size_t inflight;
};
