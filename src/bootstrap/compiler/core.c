/* Serene programming language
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

#include "compiler/core.h"

#include "compiler/logger.h"
#include "utils.h"

void compiler_init(compiler_t *compiler) {
  int errcode;
  CHECK_PTR(compiler);

  // Initialize the libuv event loop (for future async operations)
  compiler->loop = uv_default_loop();

  if (compiler->loop == NULL) {
    PANIC(compiler, "Failed to initialize the event loop");
  }

  errcode = uv_run(compiler->loop, UV_RUN_DEFAULT);
  if (errcode < 0) {
    PANIC(compiler, "Faild to run the compiler loop");
  }

  errcode = srn_logger_init(compiler);
  if (errcode < 0) {
    PANIC(compiler, "Faild initialize the logger");
  }
}

void compiler_shutdown(compiler_t *compiler) {
  CHECK_PTR(compiler);
  uv_loop_close(compiler->loop);
  srn_logger_shutdown(compiler);
}
