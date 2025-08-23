/*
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

#include "readline.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static char *history[MAX_HISTORY];
static int history_len = 0;
static int history_pos = -1;

static void add_history(const char *line) {
  if (history_len == MAX_HISTORY) {
    free(history[0]);
    memmove(&history[0], &history[1], sizeof(char *) * (MAX_HISTORY - 1));
    history_len--;
  }
  history[history_len++] = strdup(line);
}

// --- Minimal line reader with ↑/↓ history ---
char *readline(const char *prompt) {
  static char buffer[MAX_LINE];
  int len = 0;
  int c;

  fputs(prompt, stdout);
  fflush(stdout);

  history_pos = history_len; // reset position

  while ((c = getchar()) != EOF) {
    if (c == '\n' || c == '\r') {
      buffer[len] = '\0';
      putchar('\n');
      if (len > 0)
        add_history(buffer);
      return strdup(buffer);
    } else if (c == 127 || c == '\b') { // backspace
      if (len > 0) {
        len--;
        fputs("\b \b", stdout);
        fflush(stdout);
      }
    } else if (c == 27) { // escape sequence
      int c1 = getchar();
      int c2 = getchar();
      if (c1 == '[') {
        if (c2 == 'A') { // Up arrow
          if (history_pos > 0) {
            history_pos--;
            // clear line
            printf("\33[2K\r%s%s", prompt, history[history_pos]);
            fflush(stdout);
            strncpy(buffer, history[history_pos], MAX_LINE);
            len = strlen(buffer);
          }
        } else if (c2 == 'B') { // Down arrow
          if (history_pos < history_len - 1) {
            history_pos++;
            printf("\33[2K\r%s%s", prompt, history[history_pos]);
            fflush(stdout);
            strncpy(buffer, history[history_pos], MAX_LINE);
            len = strlen(buffer);
          } else {
            history_pos = history_len;
            // clear line
            printf("\33[2K\r%s", prompt);
            fflush(stdout);
            len = 0;
          }
        }
      }
    } else if (len < MAX_LINE - 1 && c >= 32 && c <= 126) { // printable
      buffer[len++] = (char)c;
      putchar(c);
      fflush(stdout);
    }
  }
  return NULL;
}
