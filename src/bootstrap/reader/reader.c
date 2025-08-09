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

#include "reader/reader.h"

/*
 * UTF-8 HELPER FUNCTIONS
 *
 * These functions handle the complexities of UTF-8 encoding, allowing
 * the parser to correctly process international characters.
 *
 * UTF-8 Encoding Refresher:
 * - 1 byte:  0xxxxxxx (ASCII, 0-127)
 * - 2 bytes: 110xxxxx 10xxxxxx
 * - 3 bytes: 1110xxxx 10xxxxxx 10xxxxxx
 * - 4 bytes: 11110xxx 10xxxxxx 10xxxxxx 10xxxxxx
 **/

/**
 * @brief Determine the length of a UTF-8 character sequence
 *
 * Examines the first byte of a UTF-8 sequence to determine how many
 * bytes the complete character occupies.
 *
 * @param c First byte of the UTF-8 sequence
 * @return Number of bytes in the complete character (1-4)
 *
 * Algorithm:
 * - If high bit is 0: ASCII character, 1 byte
 * - If starts with 110: 2-byte sequence
 * - If starts with 1110: 3-byte sequence
 * - If starts with 11110: 4-byte sequence
 * - Otherwise: treat as single byte (error recovery)
 */
static int utf8_char_len(unsigned char c) {
  if (c < 0x80) {
    return 1; // 0xxxxxxx
  }
  if ((c & 0xE0) == 0xC0) {
    return 2; // 110xxxxx
  }
  if ((c & 0xF0) == 0xE0) {
    return 3; // 1110xxxx
  }
  if ((c & 0xF8) == 0xF0) {
    return 4; // 11110xxx
  }
  return 1; // Invalid UTF-8, treat as single byte for error recovery
}

/*
 * MEMORY MANAGEMENT FUNCTIONS
 *
 * These functions wrap Boehm GC allocation to provide a consistent
 * interface. All allocations go through the GC, eliminating the need
 * for manual memory management.
 **/

/**
 * @brief Allocate a new Syntax with the given type
 *
 * Creates a new AST node and initializes it with the specified type.
 * The data union is zeroed out for safety.
 *
 * @param type The type of Serene value to create
 * @return New Syntax instance, or nullptr on allocation failure
 */
[[nodiscard]] static syntax_t *alloc_syntax(syntax_type_t type) {
  syntax_t *val = GC_malloc(sizeof(syntax_t));
  if (!val) {
    return nullptr;
  }

  val->type = type;
  memset(&val->data, 0, sizeof(val->data)); // Zero out the union
  return val;
}

/**
 * @brief Allocate a new list node
 *
 * Creates a new node in a linked list structure used for Serene lists
 * and vectors. Each node contains a head (the value) and tail (rest of list).
 *
 * @param head The Syntax at this position
 * @param tail The rest of the list (or nullptr for end)
 * @return New list node, or nullptr on allocation failure
 */
[[nodiscard]] static ilist_t *alloc_ilist(syntax_t *head, ilist_t *tail) {
  ilist_t *list = GC_malloc(sizeof(ilist_t));
  if (!list) {
    return nullptr;
  }

  list->head = head;
  list->tail = tail;
  return list;
}

/**
 * @brief Safe string duplication using GC
 *
 * Creates a GC-managed copy of a string. Unlike standard strdup(),
 * the returned string will be automatically freed by the garbage collector.
 *
 * @param src Source string to duplicate
 * @return GC-allocated copy of the string, or nullptr if src is nullptr or
 * allocation fails
 */
[[nodiscard]] static char *strdup_gc(const char *src) {
  if (!src) {
    return nullptr;
  }

  size_t len = strlen(src);
  char *dst  = GC_malloc(len + 1);
  if (!dst) {
    return nullptr;
  }

  memcpy(dst, src, len + 1); // Copy including null terminator
  return dst;
}

/**
 * @brief Safe substring duplication using GC
 *
 * Creates a GC-managed copy of the first n characters of a string.
 *
 * @param src Source string
 * @param n Number of characters to copy
 * @return GC-allocated substring, or nullptr on allocation failure
 */
[[nodiscard]] static char *strndup_safe(const char *src, size_t n) {
  assert(src != nullptr);

  char *dst = GC_malloc(n + 1);
  if (!dst) {
    return nullptr;
  }

  memcpy(dst, src, n);
  dst[n] = '\0';
  return dst;
}

/*
 * CHARACTER CLASSIFICATION FUNCTIONS
 *
 * These functions determine what category a character belongs to,
 * which drives the tokenization process.
 **/

/**
 * @brief Check if a character can appear in a symbol
 *
 * Serene symbols can contain letters, digits, and various punctuation
 * characters. This function defines which ASCII characters are allowed.
 *
 * For UTF-8 characters (>= 0x80), we're permissive and allow them
 * in symbols, enabling international identifiers like λ, α, etc.
 *
 * @param c Character to test
 * @return true if character can appear in a symbol
 */
static bool is_symbol_char(char c) {
  if (c > 0) {
    // ASCII character - check specific rules
    return isalnum(c) || strchr("!@#$%^&*-_+=<>?/", c) != nullptr;
  }
  // UTF-8 sequences (negative when cast to char) are allowed in symbols
  return true;
}

/**
 * @brief Check if a character is whitespace
 *
 * Whitespace separates tokens and is ignored by the parser.
 * Includes space, tab, newline, and carriage return.
 *
 * @param c Character to test
 * @return true if character is whitespace
 */
static bool is_whitespace(char c) {
  return (c == ' ' || c == '\t' || c == '\n' || c == '\r') != 0;
}

/*
 * TOKENIZER FUNCTIONS
 *
 * The tokenizer (lexical analyzer) breaks the input stream into tokens.
 * It maintains position information and handles UTF-8 properly.
 *
 * Tokenization Process:
 * 1. Skip whitespace and comments
 * 2. Look at current character to determine token type
 * 3. Consume characters until token is complete
 * 4. Return token with position information
 **/

/**
 * @brief Advance to the next character in the input stream
 *
 * This function properly handles UTF-8 multi-byte sequences and
 * tracks line/column numbers for error reporting.
 *
 * @param t Tokenizer state to update
 * @note Columns are incremented for each character (not byte)
 */
static void advance_char(tokenizer *t) {
  if (t->pos < t->len) {
    // Handle newlines for line tracking
    if (t->input[t->pos] == '\n') {
      t->line++;
      t->column = 1;
    } else {
      t->column++;
    }

    // Advance by the full UTF-8 character length
    int char_len = utf8_char_len((unsigned char)t->input[t->pos]);
    t->pos += char_len;
  }
}

/**
 * @brief Look at the current character without consuming it
 *
 * Returns the current character or '\0' if at end of input.
 * This is used to make tokenization decisions without committing
 * to consuming the character.
 *
 * @param t Tokenizer state
 * @return Current character, or '\0' if at end of input
 */
static char peek_char(tokenizer *t) {
  return (t->pos < t->len) ? t->input[t->pos] : '\0';
}

/**
 * @brief Skip whitespace characters
 *
 * Advances the tokenizer position past any whitespace characters.
 * This is called before attempting to read each token.
 *
 * @param t Tokenizer state to update
 */
static void skip_whitespace(tokenizer *t) {
  while (t->pos < t->len && is_whitespace(peek_char(t))) {
    advance_char(t);
  }
}

/**
 * @brief Skip a comment line
 *
 * Serene comments start with ';' and continue to the end of the line.
 * This function skips from the ';' to (but not including) the '\n'.
 *
 * @param t Tokenizer state to update
 */
static void skip_comment(tokenizer *t) {
  if (peek_char(t) == ';') {
    // Skip everything until newline (but don't consume the newline)
    while (t->pos < t->len && peek_char(t) != '\n') {
      advance_char(t);
    }
  }
}

/**
 * @brief Create a token with the given properties
 *
 * Helper function to construct a Token struct with all fields filled in.
 * If len > 0, the value is copied from the input; otherwise value is nullptr.
 *
 * @param type Token type
 * @param start Pointer to start of token text in input
 * @param len Length of token text
 * @param line Line number where token starts
 * @param col Column number where token starts
 * @return Constructed token
 */
[[nodiscard]] static token make_token(token_type_t type, const char *start,
                                      size_t len, int line, int col) {
  token token = {0};

  token.type   = type;
  token.len    = len;
  token.line   = line;
  token.column = col;
  token.value  = len > 0 ? strndup_safe(start, len) : nullptr;

  return token;
}

/**
 * @brief Tokenize a numeric literal
 *
 * Reads a number from the input stream. Handles integers and floating
 * point numbers. May start with + or - sign.
 *
 * Grammar: [+-]?[0-9]+(\.[0-9]+)?
 *
 * Examples: 42, -17, 3.14159, +0.5
 *
 * @param t Tokenizer state
 * @return Number token
 */
[[nodiscard]] static token tokenize_number(tokenizer *t) {
  const char *start = t->input + t->pos;
  int line          = t->line;
  int col           = t->column;

  // Handle optional sign
  if (peek_char(t) == '-' || peek_char(t) == '+') {
    advance_char(t);
  }

  // Read digits, optionally including one decimal point
  bool has_dot = false;
  while (t->pos < t->len) {
    char c = peek_char(t);
    if (isdigit(c)) {
      advance_char(t);
    } else if (c == '.' && !has_dot) {
      has_dot = true;
      advance_char(t);
    } else {
      break; // End of number
    }
  }

  return make_token(TOKEN_NUMBER, start, (t->input + t->pos) - start, line,
                    col);
}

/**
 * @brief Tokenize a symbol (identifier)
 *
 * Reads a symbol from the input stream. Symbols can contain letters,
 * digits, certain punctuation, and UTF-8 characters.
 *
 * Examples: hello, +, *, λ, αβγ, some-function
 *
 * UTF-8 Handling:
 * - ASCII characters are checked against is_symbol_char()
 * - UTF-8 sequences (>= 0x80) are allowed in symbols
 * - advance_char() properly handles multi-byte sequences
 *
 * @param t Tokenizer state
 * @return Symbol token
 */
[[nodiscard]] static token tokenize_symbol(tokenizer *t) {
  const char *start = t->input + t->pos;
  int line          = t->line;
  int col           = t->column;

  while (t->pos < t->len) {
    char c = peek_char(t);
    if (c > 0 && (int)is_symbol_char(c)) {
      // ASCII symbol character
      advance_char(t);
    } else if ((unsigned char)c >= 0x80) {
      // UTF-8 multibyte character - advance_char handles the full sequence
      advance_char(t);
    } else {
      // Not a symbol character, stop tokenizing
      break;
    }
  }

  return make_token(TOKEN_SYMBOL, start, (t->input + t->pos) - start, line,
                    col);
}

/**
 * @brief Process string interpolation markers
 *
 * Scans through a string and processes #{...} interpolation sequences.
 * For now, these are preserved as-is in the output string. A full
 * implementation would parse and evaluate the expressions.
 *
 * String Interpolation:
 * - Syntax: "Hello #{name}, you are #{age} years old"
 * - Nested braces are handled: "Result: #{compute(a, {b: c})}"
 * - Currently preserved as literal text for later evaluation
 *
 * @param str Input string to process
 * @param len Length of input string
 * @return Processed string with interpolation markers, or nullptr on allocation
 * failure
 */
[[nodiscard]] static char *process_string_interpolation(const char *str,
                                                        size_t len) {
  size_t result_cap = len * 2; // Start with 2x capacity for expansion
  char *result      = GC_malloc(result_cap);
  if (!result)
    return nullptr;

  size_t result_len = 0;
  size_t i          = 0;

  while (i < len) {
    if (i < len - 1 && str[i] == '#' && str[i + 1] == '{') {
      // Found interpolation start - find the matching closing brace
      size_t j        = i + 2;
      int brace_count = 1; // Track nested braces

      while (j < len && brace_count > 0) {
        if (str[j] == '{')
          brace_count++;
        else if (str[j] == '}')
          brace_count--;
        j++;
      }

      if (brace_count == 0) {
        // Successfully found matching brace
        size_t expr_len = j - i - 3; // Length of expression inside braces

        // Ensure we have enough space
        if (result_len + expr_len + 20 >= result_cap) {
          result_cap       = (result_len + expr_len + 20) * 2;
          char *new_result = GC_realloc(result, result_cap);
          if (!new_result) {
            return nullptr;
          }
          result = new_result;
        }

        // Copy the interpolation expression as-is (including #{})
        memcpy(result + result_len, "#{", 2);
        result_len += 2;
        memcpy(result + result_len, str + i + 2, expr_len);
        result_len += expr_len;
        result[result_len++] = '}';

        i = j; // Skip past the entire interpolation
      } else {
        // Unmatched braces - treat as regular character
        if (result_len >= result_cap - 1) {
          result_cap *= 2;
          char *new_result = GC_realloc(result, result_cap);
          if (!new_result) {
            return nullptr;
          }
          result = new_result;
        }
        result[result_len++] = str[i++];
      }
    } else {
      // Regular character - copy as-is
      if (result_len >= result_cap - 1) {
        result_cap *= 2;
        char *new_result = GC_realloc(result, result_cap);
        if (!new_result) {
          return nullptr;
        }
        result = new_result;
      }
      result[result_len++] = str[i++];
    }
  }

  result[result_len] = '\0';
  return result;
}

/**
 * @brief Tokenize a string literal
 *
 * Reads a string literal from the input, handling escape sequences
 * and UTF-8 characters. String literals are enclosed in double quotes.
 *
 * Escape Sequences Supported:
 * - \n: newline
 * - \t: tab
 * - \r: carriage return
 * - \\: backslash
 * - \": double quote
 * - \uXXXX: Unicode escape (stored as-is for now)
 *
 * UTF-8 Support:
 * - Multi-byte UTF-8 sequences are correctly copied
 * - String interpolation #{...} is processed
 *
 * @param t Tokenizer state
 * @return String token, or error token on failure
 */
[[nodiscard]] static token tokenize_string(tokenizer *t) {
  int line = t->line, col = t->column;
  advance_char(t); // Skip opening quote

  size_t cap = 256; // Initial capacity
  char *str  = GC_malloc(cap);
  if (!str)
    return make_token(TOKEN_ERROR, nullptr, 0, line, col);

  size_t len = 0;

  // Read characters until closing quote
  while (t->pos < t->len && peek_char(t) != '"') {
    char c = peek_char(t);

    if (c == '\\') {
      // Escape sequence
      advance_char(t); // Skip backslash
      if (t->pos >= t->len)
        break; // Unexpected end of input

      char escaped = peek_char(t);
      switch (escaped) {
      case 'n':
        c = '\n';
        break;
      case 't':
        c = '\t';
        break;
      case 'r':
        c = '\r';
        break;
      case '\\':
        c = '\\';
        break;
      case '"':
        c = '"';
        break;
      case 'u': {
        // Unicode escape sequence \uXXXX
        advance_char(t); // Skip 'u'

        // Ensure we have space for "\uXXXX"
        if (len + 6 >= cap) {
          cap *= 2;
          char *new_str = GC_realloc(str, cap);
          if (!new_str) {
            return make_token(TOKEN_ERROR, nullptr, 0, line, col);
          }
          str = new_str;
        }

        // Store the escape sequence as-is
        str[len++] = '\\';
        str[len++] = 'u';

        // Read 4 hex digits
        for (int i = 0; i < 4 && t->pos < t->len; i++) {
          str[len++] = peek_char(t);
          advance_char(t);
        }
        continue; // Skip the normal character handling below
      }
      default:
        c = escaped; // Unknown escape - use character as-is
        break;
      }
    } else if ((unsigned char)c >= 0x80) {
      // UTF-8 multibyte character
      int char_len = utf8_char_len((unsigned char)c);

      // Ensure we have space for the full UTF-8 sequence
      if (len + char_len >= cap) {
        cap           = (len + char_len + 1) * 2;
        char *new_str = GC_realloc(str, cap);
        if (!new_str) {
          return make_token(TOKEN_ERROR, nullptr, 0, line, col);
        }
        str = new_str;
      }

      // Copy the entire UTF-8 sequence before advancing
      for (int i = 0; i < char_len && t->pos + i < t->len; i++) {
        str[len++] = t->input[t->pos + i];
      }
      advance_char(t); // This advances by the full char_len
      continue;        // Skip the normal character handling below
    }

    // Ensure we have space for one more character
    if (len >= cap - 1) {
      cap *= 2;
      char *new_str = GC_realloc(str, cap);
      if (!new_str) {
        return make_token(TOKEN_ERROR, nullptr, 0, line, col);
      }
      str = new_str;
    }

    str[len++] = c;
    advance_char(t);
  }

  // Consume closing quote if present
  if (t->pos < t->len && peek_char(t) == '"') {
    advance_char(t);
  }

  str[len] = '\0';

  // Process interpolation
  char *processed = process_string_interpolation(str, len);
  if (!processed) {
    return make_token(TOKEN_ERROR, nullptr, 0, line, col);
  }

  token token = make_token(TOKEN_STRING, nullptr, 0, line, col);
  token.value = processed;
  return token;
}

/**
 * @brief Get the next token from the input stream
 *
 * This is the main tokenizer function. It skips whitespace and comments,
 * then examines the current character to determine what type of token to read.
 *
 * Tokenization Logic:
 * 1. Skip whitespace and comments
 * 2. Check for end of input -> TOKEN_EOF
 * 3. Check for punctuation -> corresponding token
 * 4. Check for string literal -> tokenize_string()
 * 5. Check for number -> tokenize_number()
 * 6. Default to symbol -> tokenize_symbol()
 * 7. Unknown character -> TOKEN_ERROR
 *
 * @param t Tokenizer state
 * @return Next token from the input stream
 */
[[nodiscard]] static token next_token(tokenizer *t) {
  // Skip whitespace and comments
  skip_whitespace(t);

  while (t->pos < t->len && peek_char(t) == ';') {
    skip_comment(t);
    skip_whitespace(t);
  }

  // Check for end of input
  if (t->pos >= t->len) {
    return make_token(TOKEN_EOF, nullptr, 0, t->line, t->column);
  }

  char c   = peek_char(t);
  int line = t->line, col = t->column;

  // Dispatch based on current character
  switch (c) {
  case '(':
    advance_char(t);
    return make_token(TOKEN_LPAREN, "(", 1, line, col);
  case ')':
    advance_char(t);
    return make_token(TOKEN_RPAREN, ")", 1, line, col);
  case '[':
    advance_char(t);
    return make_token(TOKEN_LBRACKET, "[", 1, line, col);
  case ']':
    advance_char(t);
    return make_token(TOKEN_RBRACKET, "]", 1, line, col);
  case '\'':
    advance_char(t);
    return make_token(TOKEN_QUOTE, "'", 1, line, col);
  case '`':
    advance_char(t);
    return make_token(TOKEN_QUASIQUOTE, "`", 1, line, col);
  case ',':
    advance_char(t);
    // Check for ,@ (unquote-splicing)
    if (peek_char(t) == '@') {
      advance_char(t);
      return make_token(TOKEN_UNQUOTE_SPLICING, ",@", 2, line, col);
    }
    return make_token(TOKEN_UNQUOTE, ",", 1, line, col);
  case '"':
    return tokenize_string(t);
  default:
    // Check for numbers: digit or sign followed by digit
    if (isdigit(c) ||
        (c == '-' && t->pos + 1 < t->len && isdigit(t->input[t->pos + 1]))) {
      return tokenize_number(t);
    } else if (is_symbol_char(c) || (unsigned char)c >= 0x80) {
      return tokenize_symbol(t);
    } else {
      // Unknown character - report error
      advance_char(t);
      return make_token(TOKEN_ERROR, &c, 1, line, col);
    }
  }
}

/* ========================================================================
 * PARSER FUNCTIONS
 *
 * The parser (syntactic analyzer) uses recursive descent to build an
 * Abstract Syntax Tree from the token stream. Each grammar rule becomes
 * a function that calls other functions for nested structures.
 *
 * Grammar (simplified BNF):
 * expression := atom | list | vector | quoted
 * atom       := NUMBER | SYMBOL | STRING
 * list       := '(' expression* ')'
 * vector     := '[' expression* ']'
 * quoted     := ("'" | "`" | "," | ",@") expression
 * ======================================================================== */

/**
 * @brief Set parser error state
 *
 * Records that an error occurred and stores the error message.
 * Once an error is set, parsing should stop and the error should
 * be reported to the user.
 *
 * @param p Parser state to update
 * @param message Human-readable error description
 */
static void parser_error(parser *p, const char *message) {
  assert(p != nullptr);
  assert(message != nullptr);

  p->has_error = true;
  // GC handles memory, so no need to free old error message
  p->error_message = strdup_gc(message);
}

/**
 * @brief Consume the current token and advance to the next
 *
 * Moves the parser to the next token in the stream. This is called
 * after successfully processing a token.
 *
 * @param p Parser state to update
 */
static void consume_token(parser *p) {
  assert(p != nullptr);

  // GC handles memory, so no need to free current token value
  p->tokenizer->current_token = next_token(p->tokenizer);
}

// Forward declaration for mutual recursion
static syntax_t *parse_expression(parser *p);

/**
 * @brief Parse an atomic value (number, symbol, or string)
 *
 * Converts a token into a Syntax. This handles the leaf nodes
 * of the AST - values that don't contain other expressions.
 *
 * @param p Parser state
 * @return New Syntax representing the atom, or nullptr on error
 */
[[nodiscard]] static syntax_t *parse_atom(parser *p) {
  assert(p != nullptr);

  token *token  = &p->tokenizer->current_token;
  syntax_t *val = nullptr;

  switch (token->type) {
  case TOKEN_NUMBER: {
    val = alloc_syntax(SERENE_NUMBER);
    if (val) {
      // Convert string to double using standard library
      val->data.number = strtod(token->value, nullptr);
    }
    break;
  }
  case TOKEN_SYMBOL: {
    val = alloc_syntax(SERENE_SYMBOL);
    if (val) {
      val->data.symbol = strdup_gc(token->value);
    }
    break;
  }
  case TOKEN_STRING: {
    val = alloc_syntax(SERENE_STRING);
    if (val) {
      val->data.string = strdup_gc(token->value);
    }
    break;
  }
  default:
    parser_error(p, "Expected atom");
    return nullptr;
  }

  consume_token(p); // Move past the atom
  return val;
}

/**
 * @brief Parse a list or vector
 *
 * Parses a sequence of expressions enclosed in brackets. The type
 * of bracket determines whether this becomes a Serene_LIST or Serene_VECTOR.
 *
 * Algorithm:
 * 1. Consume opening bracket
 * 2. Parse expressions until closing bracket or EOF
 * 3. Build linked list of expressions
 * 4. Consume closing bracket
 * 5. Create Syntax containing the list
 *
 * @param p Parser state
 * @param end_token Token type that closes this list (TOKEN_RPAREN or
 * TOKEN_RBRACKET)
 * @param list_type Type of Syntax to create (Serene_LIST or Serene_VECTOR)
 * @return New Syntax containing the list/vector, or nullptr on error
 */
[[nodiscard]] static syntax_t *parse_list(parser *p, token_type_t end_token,
                                          syntax_type_t list_type) {
  assert(p != nullptr);

  consume_token(p); // consume opening bracket

  ilist_t *list     = nullptr;
  ilist_t **current = &list; // Pointer to where next node should be added

  // Parse expressions until we hit the closing bracket
  while (p->tokenizer->current_token.type != end_token &&
         p->tokenizer->current_token.type != TOKEN_EOF && !p->has_error) {

    // Parse one expression
    syntax_t *expr = parse_expression(p);
    if (!expr) {
      break; // Error occurred
    }

    // Add expression to the list
    *current = alloc_ilist(expr, nullptr);
    if (!*current) {
      parser_error(p, "Memory allocation failed");
      break;
    }
    current = &(*current)->tail; // Move to next position
  }

  // Consume closing bracket
  if (p->tokenizer->current_token.type == end_token) {
    consume_token(p);
  } else {
    parser_error(p, "Missing closing bracket");
  }

  // Create the final Syntax
  syntax_t *val = alloc_syntax(list_type);
  if (val) {
    val->data.list = list;
  }
  return val;
}

/**
 * @brief Parse a quoted expression
 *
 * Handles quote ('), quasiquote (`), unquote (,), and unquote-splicing (,@).
 * These are syntactic sugar that get converted to explicit quote forms.
 *
 * For example: 'x becomes (quote x)
 *              `(a ,b) becomes (quasiquote (a (unquote b)))
 *
 * @param p Parser state
 * @param quote_type Type of quote (Serene_QUOTE, Serene_QUASIQUOTE, etc.)
 * @return New Syntax representing the quoted expression, or nullptr on error
 */
[[nodiscard]] static syntax_t *parse_quoted(parser *p,
                                            syntax_type_t quote_type) {
  assert(p != nullptr);

  consume_token(p); // consume quote character

  // Parse the expression being quoted
  syntax_t *expr = parse_expression(p);
  if (!expr)
    return nullptr;

  // Wrap in quote node
  syntax_t *quoted = alloc_syntax(quote_type);
  if (quoted) {
    quoted->data.quoted = expr;
  }
  return quoted;
}

/**
 * @brief Parse one complete expression
 *
 * This is the main parsing function. It examines the current token
 * and dispatches to the appropriate parsing function.
 *
 * Dispatch Logic:
 * - ( -> parse_list (Serene_LIST)
 * - [ -> parse_list (Serene_VECTOR)
 * - ' -> parse_quoted (Serene_QUOTE)
 * - ` -> parse_quoted (Serene_QUASIQUOTE)
 * - , -> parse_quoted (Serene_UNQUOTE)
 * - ,@ -> parse_quoted (Serene_UNQUOTE_SPLICING)
 * - atoms -> parse_atom
 * - EOF -> nullptr (end of input)
 * - other -> error
 *
 * @param p Parser state
 * @return New Syntax representing the expression, or nullptr on error/EOF
 */
[[nodiscard]] static syntax_t *parse_expression(parser *p) {
  if (p->has_error)
    return nullptr; // Don't continue if already in error state

  token *token = &p->tokenizer->current_token;

  switch (token->type) {
  case TOKEN_LPAREN:
    return parse_list(p, TOKEN_RPAREN, SERENE_LIST);
  case TOKEN_LBRACKET:
    return parse_list(p, TOKEN_RBRACKET, SERENE_VECTOR);
  case TOKEN_QUOTE:
    return parse_quoted(p, SERENE_QUOTE);
  case TOKEN_QUASIQUOTE:
    return parse_quoted(p, SERENE_QUASIQUOTE);
  case TOKEN_UNQUOTE:
    return parse_quoted(p, SERENE_UNQUOTE);
  case TOKEN_UNQUOTE_SPLICING:
    return parse_quoted(p, SERENE_UNQUOTE_SPLICING);
  case TOKEN_NUMBER:
  case TOKEN_SYMBOL:
  case TOKEN_STRING:
    return parse_atom(p);
  case TOKEN_EOF:
    return nullptr; // End of input
  default:
    parser_error(p, "Unexpected token");
    return nullptr;
  }
}

/* ========================================================================
 * PUBLIC API IMPLEMENTATION
 *
 * These functions provide the external interface to the parser.
 * They handle initialization, cleanup, and the main parsing operation.
 * ======================================================================== */

[[nodiscard]] tokenizer *create_tokenizer(const char *input) {
  assert(input != nullptr);

  tokenizer *t = GC_malloc(sizeof(tokenizer));
  if (!t)
    return nullptr;

  t->input         = input;
  t->pos           = 0;
  t->len           = strlen(input);
  t->line          = 1;
  t->column        = 1;
  t->current_token = next_token(t); // Pre-load first token

  return t;
}

[[nodiscard]] parser *create_parser(const char *input) {
  assert(input != nullptr);

  parser *p = GC_malloc(sizeof(parser));
  if (!p) {
    return nullptr;
  }

  p->tokenizer = create_tokenizer(input);
  if (!p->tokenizer) {
    return nullptr; // GC will clean up partial allocation
  }

  p->has_error     = false;
  p->error_message = nullptr;

  return p;
}

[[nodiscard]] syntax_t *parse(parser *p) {
  assert(p != nullptr);
  return parse_expression(p);
}

bool parser_has_error(parser *p) { return p ? p->has_error : true; }

const char *parser_error_message(parser *p) {
  return p ? p->error_message : "Invalid parser";
}

/**
 * @brief Print a Serene value in standard notation
 *
 * Recursively prints the AST using standard Serene syntax. This is useful
 * for debugging and displaying parsed results.
 *
 * @param val Syntax to print (may be nullptr)
 * @param indent Indentation level (used internally, start with 0)
 */
void print_syntax(syntax_t *val, int indent) {
  if (!val) {
    printf("nil");
    return;
  }

  switch (val->type) {
  case SERENE_NIL:
    printf("nil");
    break;
  case SERENE_NUMBER:
    printf("%.6g",
           val->data.number); // Use %g to avoid unnecessary decimal places
    break;
  case SERENE_SYMBOL:
    printf("%s", val->data.symbol);
    break;
  case SERENE_STRING:
    printf("\"");
    printf("%s", val->data.string);
    printf("\"");
    break;
  case SERENE_LIST:
    printf("(");
    {
      ilist_t *current = val->data.list;
      bool first       = true;
      while (current) {
        if (!first) {
          printf(" ");
        }
        print_syntax(current->head, indent + 1);
        current = current->tail;
        first   = false;
      }
    }
    printf(")");
    break;
  case SERENE_VECTOR:
    printf("[");
    {
      ilist_t *current = val->data.list;
      bool first       = true;
      while (current) {
        if (!first) {
          printf(" ");
        }
        print_syntax(current->head, indent + 1);
        current = current->tail;
        first   = false;
      }
    }
    printf("]");
    break;
  case SERENE_QUOTE:
    printf("'");
    print_syntax(val->data.quoted, indent);
    break;
  case SERENE_QUASIQUOTE:
    printf("`");
    print_syntax(val->data.quoted, indent);
    break;
  case SERENE_UNQUOTE:
    printf(",");
    print_syntax(val->data.quoted, indent);
    break;
  case SERENE_UNQUOTE_SPLICING:
    printf(",@");
    print_syntax(val->data.quoted, indent);
    break;
  }
}
