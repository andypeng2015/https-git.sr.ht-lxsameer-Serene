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
#include "serene/rt/impl/hashmap.h"
#include "serene/rt/mm/interface.h"
#include "serene/utils.h"

#include <assert.h>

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
  engine->mm = mm;

  engine->jit = srn_jit_make(mm);
  // Since we have no context yet, we set it to null and later on with the first
  // insert we will populate it.
  engine->namespaces = nullptr;
  srn_spinlock_init(&engine->ns_lock);
  atomic_init(&engine->object_id_counter, ENGINE_FIRST_OBJECT_ID);

  return engine;
}

void srn_engine_shutdown(srn_engine_t *engine) {
  PANIC_IF_NULL(engine);
  srn_jit_shutdown(engine->jit);
}

srn_hash_t srn_hash(const srn_engine_t *engine, const void *data, size_t len) {
  // NULL pointers are only valid if the length is zero
  size_t length = (data == nullptr) ? 0 : len;
  return XXH32(data, length, engine->seed);
}

srn_object_id_t srn_allocate_object_id(srn_engine_t *engine) {
  PANIC_IF_NULL(engine);
  return atomic_fetch_add_explicit(&engine->object_id_counter, 1U,
                                   memory_order_relaxed);
}
