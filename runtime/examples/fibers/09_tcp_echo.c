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

// Example 09 -- a one-shot TCP echo over loopback.
//
// Puts the socket surface together: srn_fiber_accept and srn_fiber_connect
// suspend until the connection is established, then srn_fiber_read /
// srn_fiber_write move the bytes. The listening and client sockets are created
// non-blocking so the reactor can drive them; the socket that srn_fiber_accept
// returns is already non-blocking and close-on-exec, ready for further fiber IO.
//
// The server fiber accepts one connection, reads a request, and writes it back.
// The client fiber connects, sends a line, and reads the echo. On a single
// worker they hand off to each other through the reactor at every step.

#include <arpa/inet.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

#include <serene/rt/fiber/io.h>
#include <serene/runtime.h>

typedef struct {
  int listener;
} server_args_t;

typedef struct {
  uint16_t port; // network byte order
} client_args_t;

static void set_nonblock(int fd) {
  int fl = fcntl(fd, F_GETFL, 0);
  (void)fcntl(fd, F_SETFL, fl | O_NONBLOCK);
}

static srn_fiber_result_t server(srn_context_t *ctx, void *arg) {
  (void)ctx;
  server_args_t *s         = arg;
  srn_io_accept_result_t a = srn_fiber_accept(s->listener, nullptr, 0);
  if (HAS_ERROR(a)) {
    printf("server: accept failed: %s\n", a.maybe_error->msg);
    return nullptr;
  }
  int conn               = a.fd;
  char buf[64]           = {0};
  srn_io_size_result_t r = srn_fiber_read(conn, buf, sizeof(buf), -1);
  if (HAS_ERROR(r)) {
    printf("server: read failed: %s\n", r.maybe_error->msg);
  } else {
    printf("server: got %zu bytes, echoing them back\n", r.count);
    (void)srn_fiber_write(conn, buf, r.count, -1);
  }
  close(conn);
  return nullptr;
}

static srn_fiber_result_t client(srn_context_t *ctx, void *arg) {
  (void)ctx;
  client_args_t *c = arg;
  int fd           = socket(AF_INET, SOCK_STREAM, 0);
  if (fd < 0) {
    perror("socket");
    return nullptr;
  }
  set_nonblock(fd);

  struct sockaddr_in to = {.sin_family = AF_INET, .sin_port = c->port};
  to.sin_addr.s_addr    = htonl(INADDR_LOOPBACK);

  srn_error_t *err = srn_fiber_connect(fd, (struct sockaddr *)&to, sizeof(to));
  if (err != nullptr) {
    printf("client: connect failed: %s\n", err->msg);
    close(fd);
    return nullptr;
  }

  const char *msg = "ping";
  (void)srn_fiber_write(fd, msg, strlen(msg), -1);

  char buf[64]           = {0};
  srn_io_size_result_t r = srn_fiber_read(fd, buf, sizeof(buf) - 1, -1);
  if (!HAS_ERROR(r)) {
    buf[r.count] = '\0';
  }
  printf("client: sent \"%s\", got back \"%s\"\n", msg, buf);
  close(fd);
  return nullptr;
}

int main(void) {
  SERENE_RUNTIME_INIT_WITH_SCHED(engine, sched, nullptr);
  srn_context_t *ctx = srn_context_make(engine);

  int lst              = socket(AF_INET, SOCK_STREAM, 0);
  struct sockaddr_in a = {.sin_family = AF_INET};
  a.sin_addr.s_addr    = htonl(INADDR_LOOPBACK);
  if (lst < 0 || bind(lst, (struct sockaddr *)&a, sizeof(a)) != 0 || listen(lst, 4) != 0) {
    perror("listener setup");
    return 1;
  }
  set_nonblock(lst);
  socklen_t al = sizeof(a);
  if (getsockname(lst, (struct sockaddr *)&a, &al) != 0) {
    perror("getsockname");
    return 1;
  }

  server_args_t s = {lst};
  client_args_t c = {a.sin_port};
  (void)srn_fiber_make(ctx, sched, server, &s, 0);
  (void)srn_fiber_make(ctx, sched, client, &c, 0);

  srn_sched_run(sched, 1);
  close(lst);

  srn_context_release(ctx);
  SERENE_RUNTIME_SHUTDOWN(engine);
  return 0;
}
