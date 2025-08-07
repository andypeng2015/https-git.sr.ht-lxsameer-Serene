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

#include "compiler/logger.h"

#include "compiler/core.h"
#include "utils.h"

compiler_config_t *compiler_get_config(compiler_t *compiler) {
  CHECK_PTR(compiler);
  CHECK_PTR(compiler->config);
  return compiler->config;
}

int srn_logger_init(compiler_t *compiler) {
  UNUSED(compiler);
  // TODO: initialize libuv log handler here
  // Nothing for now.
  return 0;
}

void srn_logger_shutdown(compiler_t *compiler) {
  // TODO: destroy libuv log handler here
  // Nothing for now.
}
