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

#include "compiler/config.h"

#include "cwalk/cwalk.h"
#include "utils.h"

compiler_config_t *make_default_config() {
  compiler_config_t *config =
      (compiler_config_t *)GC_MALLOC(sizeof(compiler_config_t));
  CHECK_PTR(config);

  config->log_level = SRN_LEVEL_INFO;
  config->log_file  = stdout;

  atomic_store(&config->colorize, true);

  const char *xdg_config =
      getenv("XDG_CONFIG_HOME"); // NOLINT(concurrency-mt-unsafe)

  if (xdg_config) {
    cwk_path_join(xdg_config, DEFAULT_HISTORY_FILE, &config->history_file[0],
                  FILENAME_MAX);
  } else {
    const char *home = getenv("HOME"); // NOLINT(concurrency-mt-unsafe)
    cwk_path_join(home, DEFAULT_HISTORY_FILE, &config->history_file[0],
                  FILENAME_MAX);
  }

  return config;
}
