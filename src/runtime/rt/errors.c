/* -*- C -*-
 * Serene programming language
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

#include "serene/rt/errors.h"

#include "serene/rt/context.h"
#include "serene/rt/core.h"
#include "serene/utils.h"

srn_error_t *srn_errors_make(const srn_context_t *ctx, srn_error_tag_t tag,
                             const char *msg) {
  srn_error_t *err = ALLOC(ctx, srn_error_t);
  PANIC_IF_NULL(err);
  err->tag = tag;
  err->msg = (char *)msg;
  return err;
}

srn_value_t srn_errors_make_error(const srn_context_t *ctx,
                                  srn_metadata_t *metadata, srn_error_tag_t tag,
                                  const char *msg) {
  PANIC_IF_NULL(metadata);
  srn_error_t *err = srn_errors_make(ctx, tag, msg);
  srn_value_t v    = {.type = VError, .metadata = metadata, .as.error = err};
  return v;
}

srn_value_t srn_errors_err_to_value(srn_context_t *ctx,
                                    srn_metadata_t *metadata,
                                    srn_error_t *err) {
  PANIC_IF_NULL(err);
  PANIC_IF_NULL(ctx);
  srn_value_t v = {.type = VError, .metadata = metadata, .as.error = err};
  return v;
}
