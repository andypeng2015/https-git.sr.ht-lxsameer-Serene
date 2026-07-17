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

// Example 12 -- A http server
//
// In this example we create a very dumb and basic http server that responses
// to each reaquest with a random delay. it spawns a new fiber for each respones.
//
// IMPORTANT NOTE: This is a very crappy webserver, don't even think about use it
// as a skeleton.

#include <arpa/inet.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/socket.h>
#include <unistd.h>

#include <serene/rt/fiber/io.h>
#include <serene/rt/trace.h>
#include <serene/runtime.h>

#include "serene/utils.h"

static atomic_uint counter;

typedef struct server_args_t {
  int listener;
} server_args_t;

typedef struct worker_args_t {
  int fd;
  uint64_t id;
} worker_args_t;

static srn_fiber_result_t srn_fiber_web_worker(srn_context_t *ctx, void *arg) {

  worker_args_t *wargs = arg;
  int client_fd        = wargs->fd;

  int rd_num        = (rand() % (5 - 1 + 1)) + 1;
  srn_fiber_t *self = srn_fiber_current();
  auto worker_id    = srn_sched_current_worker_id();

  SRN_TRACEPOINT(http_worker_start, worker_id, wargs->id, self->name, rd_num);

  // Drain the request first. Closing a socket with unread bytes makes the
  // kernel answer with RST instead of FIN and the client reports a reset.
  char req[1024];

  (void)srn_fiber_read(client_fd, req, sizeof(req), -1);

  worker_id = srn_sched_current_worker_id();
  SRN_TRACEPOINT(http_worker_switch, worker_id, wargs->id, self->name, rd_num);

  char body[256];
  int body_len = snprintf(
    body, sizeof(body),
    "<!DOCTYPE html><html><head><title>12-http-server-example</title>"
    "<body><h1>%d</h1></body></html>",
    rd_num
  );

  // Content-Length tells the client where the body ends, so it does not
  // depend on how the connection is torn down to finish the read.
  char response[1024];
  int len = snprintf(
    response, sizeof(response),
    "HTTP/1.1 200 OK\r\n"
    "Content-Type: text/html; charset=UTF-8\r\n"
    "Content-Length: %d\r\n"
    "Connection: close\r\n\r\n"
    "%s",
    body_len, body
  );

  printf("[%s] sleeping\n", self->name);
  srn_fiber_sleep(rd_num);

  worker_id = srn_sched_current_worker_id();
  SRN_TRACEPOINT(http_worker_switch, worker_id, wargs->id, self->name, rd_num);

  auto result = srn_fiber_write(client_fd, response, (size_t)len, -1);
  if (HAS_ERROR(result)) {
    printf("Failed to write: %s\n", result.maybe_error->msg);
  }

  worker_id = srn_sched_current_worker_id();
  SRN_TRACEPOINT(http_worker_end, worker_id, wargs->id, self->name, rd_num);

  printf("[%s] Replied back to the client\n", self->name);
  close(client_fd);

  return nullptr;
}

static srn_fiber_result_t server(srn_context_t *ctx, void *arg) {
  (void)ctx;
  server_args_t *s = arg;

  for (;;) {
    srn_io_accept_result_t conn = srn_fiber_accept(s->listener, nullptr, 0);

    if (HAS_ERROR(conn)) {
      printf("server: accept failed: %s\n", conn.maybe_error->msg);
      return nullptr;
    }

    worker_args_t *wargs = ALLOC(ctx, worker_args_t);
    PANIC_IF_NULL(wargs);
    wargs->fd = conn.fd;
    wargs->id = atomic_fetch_add(&counter, 1);
    (void)srn_fiber_spawn(ctx, srn_fiber_web_worker, (void *)wargs);
  }

  return nullptr;
}

static void set_nonblock(int fd) {
  int fl = fcntl(fd, F_GETFL, 0);
  (void)fcntl(fd, F_SETFL, fl | O_NONBLOCK);
}

int main(void) {
  SERENE_RUNTIME_INIT_WITH_SCHED(engine, sched, nullptr);
  srn_context_t *ctx = srn_context_make(engine);

  atomic_init(&counter, 0);

  int one  = 1;
  int sock = socket(AF_INET, SOCK_STREAM, 0);
  setsockopt(sock, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(int));

  int port             = 8080;
  struct sockaddr_in a = {
    .sin_family = AF_INET,
    .sin_addr   = {INADDR_ANY},
    .sin_port   = htons(port),
  };

  if (sock < 0 || bind(sock, (struct sockaddr *)&a, sizeof(a)) != 0 || listen(sock, 128) != 0) {
    perror("listener setup");
    return 1;
  }

  set_nonblock(sock);
  socklen_t al = sizeof(a);
  if (getsockname(sock, (struct sockaddr *)&a, &al) != 0) {
    perror("getsockname");
    return 1;
  }

  printf("Running the webserver on 0.0.0.0:%d\n", port);
  server_args_t s = {sock};
  SRN_TRACEPOINT(http_main_start);
  (void)srn_fiber_spawn(ctx, server, &s);

  srn_sched_run(sched, 0);
  close(sock);

  srn_context_release(ctx);
  SERENE_RUNTIME_SHUTDOWN(engine);
  return 0;
}
