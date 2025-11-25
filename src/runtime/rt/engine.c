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

#include "serene/rt/engine.h"

#include "serene/jit/jit.h"
#include "serene/rt/mm/interface.h"
#include "serene/utils.h"

#define XXH_INLINE_ALL
#define XXH_STATIC_LINKING_ONLY
#define XXH_ENABLE_AUTOVECTORIZE
// Disable invocation of <stdlib.h> functions, notably malloc() and free()
#define XXH_NO_STDLIB
// We use xxhash 32bit only, so no need for these
#define XXH_NO_XXH3
#define XXH_NO_LONG_LONG
#define XXH_NO_STREAM
#define XXH_IMPLEMENTATION
#include "third_party/xxhash.h"

#if defined(__linux__) || defined(__GLIBC__)
#  include <sys/random.h>
#elif defined(__APPLE__)
#  include <stdlib.h>
#elif defined(_WIN32)
#  define NOMINMAX
#  include <bcrypt.h>
#  include <windows.h>
#  pragma comment(lib, "bcrypt.lib")
#endif

// Allocate a random Seed. This function has to be run every
// time we allocate a new context
static inline srn_seed_t srn_generate_seed() {
  srn_seed_t s = 0;

#if defined(__linux__)
  auto res = getrandom(&s, sizeof(s), 0);
  if (res < 0) {
    PANIC("Can't get a random number");
  }
#elif defined(__APPLE__)
  arc4random_buf(&s, sizeof(s));
#elif defined(_WIN32)
  NTSTATUS st = BCryptGenRandom(nullptr, (PUCHAR)&s, sizeof(s),
                                BCRYPT_USE_SYSTEM_PREFERRED_RNG);
  if (st != 0) {
    PANIC("Couldn't allocate a seed");
  }
#else
  // fallback: /dev/urandom
  FILE *f = fopen("/dev/urandom", "rb");
  fread(&s, sizeof(s), 1, f);
  fclose(f);
#endif

  // Avoiding zero seed
  if (s == 0) {
    PANIC("Couldn't allocate a seed");
  }
  return s;
}

srn_engine_t *srn_engine_make(srn_mm_t *mm) {
  PANIC_IF_NULL(mm);
  srn_engine_t *engine = srn_mm_immortal_allocate(mm, srn_engine_t);

  if (engine == nullptr) {
    return nullptr;
  }

  engine->seed = srn_generate_seed();
  // Just reserving 0..100 for any unpredicted needs
  atomic_store(&engine->id_counter, 100);
  engine->mm = mm;

  engine->jit        = srn_jit_make(mm);
  engine->event_loop = srn_mm_immortal_allocate(mm, uv_loop_t);
  PANIC_IF_NULL(engine->event_loop);
  uv_loop_init(engine->event_loop);

  return engine;
}

void srn_engine_shutdown(srn_engine_t *engine) {
  PANIC_IF_NULL(engine);
  srn_jit_shutdown(engine->jit);
  uv_loop_close(engine->event_loop);
}

int srn_engine_start_event_loop(srn_engine_t *engine) {
  UNUSED(engine);
  TODO("Implement the even loop start function");
}

srn_hash_t srn_hash(const srn_engine_t *engine, const void *data, size_t len) {
  // NULL pointers are only valid if the length is zero
  size_t length = (data == nullptr) ? 0 : len;
  return XXH32(data, length, engine->seed);
}
