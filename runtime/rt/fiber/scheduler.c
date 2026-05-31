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

#include "serene/rt/fiber.h"
#include "serene/utils.h"

srn_scheduler_t *srn_sched_make(srn_engine_t *engine) {
  TODO("srn_sched_make: not implemented yet");
}

void srn_sched_run(srn_scheduler_t *sched) { TODO("srn_sched_run: not implemented yet"); }

void srn_fiber_yield(srn_scheduler_t *sched) { TODO("srn_fiber_yield: not implemented yet"); }

void srn_fiber_suspend(srn_scheduler_t *sched) { TODO("srn_fiber_suspend: not implemented yet"); }

void srn_fiber_ready(srn_fiber_t *fiber) { TODO("srn_fiber_ready: not implemented yet"); }

srn_value_t *srn_fiber_join(srn_scheduler_t *sched, srn_fiber_t *fiber) {
  TODO("srn_fiber_join: not implemented yet");
}

srn_fiber_t *srn_fiber_current(void) { TODO("srn_fiber_current: not implemented yet"); }
