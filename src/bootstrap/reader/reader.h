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

#ifndef SRN_READER_READER_H
#define SRN_READER_READER_H

/**
 * This library provides a complete Serene parser implementation that supports:
 * - Atoms: numbers, symbols, strings
 * - Collections: lists (), vectors []
 * - Quotation: ', `, ,, ,@
 * - String interpolation: #{expression}
 * - UTF-8 encoding throughout
 *
 * The parser follows a standard recursive descent approach and produces
 * an AST representation of the parsed Serene code.
 *
 * UTF-8 Support:
 * - All strings (symbols, string literals) are stored as UTF-8
 * - The tokenizer correctly handles multi-byte UTF-8 sequences
 * - Symbols can contain UTF-8 characters (e.g., λ, Π)
 * - String interpolation works with UTF-8 content
 *
 * String Interpolation:
 * - Syntax: "Hello #{expression} world"
 * - The #{...} sequences are preserved in the parsed string
 * - Actual evaluation would need to be implemented separately
 *
 * Error Handling:
 * - Lexical errors: invalid characters, unterminated strings
 * - Syntax errors: mismatched brackets, unexpected tokens
 * - Memory errors: allocation failures (rare with GC)
 *
 * Performance Notes:
 * - Single-pass tokenizer and parser
 * - Recursive descent parsing (stack usage proportional to nesting depth)
 * - No optimization passes - produces naive AST
 *
 * Thread Safety:
 * - Parser and tokenizer instances are NOT thread-safe
 * - Multiple parsers can be used concurrently from different threads
 */

#include <assert.h>
#include <ctype.h>
#include <gc/gc.h>
#include <locale.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>

#include "compiler/logger.h"

#define R_INFO(c, ...) LOG_INFO(c, "READER: %s", __VA_ARGS__);

/**
 * @brief Types of Serene values in the Abstract Syntax Tree
 *
 * Each node in the AST has one of these types, determining how
 * the data union should be interpreted. Basically a tagged union
 */
typedef enum {
  SERENE_NIL,             ///< Represents nil/null value
  SERENE_NUMBER,          ///< Numeric value (double precision)
  SERENE_SYMBOL,          ///< Symbol/identifier (string)
  SERENE_STRING,          ///< String literal with possible interpolation
  SERENE_LIST,            ///< List enclosed in parentheses ()
  SERENE_VECTOR,          ///< Vector enclosed in brackets []
  SERENE_QUOTE,           ///< Quoted expression '
  SERENE_QUASIQUOTE,      ///< Quasiquoted expression `
  SERENE_UNQUOTE,         ///< Unquoted expression ,
  SERENE_UNQUOTE_SPLICING ///< Unquote-splicing expression ,@
} syntax_type_t;

// Forward declarations for recursive data structures
typedef struct syntax syntax_t;
typedef struct ilist ilist_t;

struct ilist {
  syntax_t *head; ///< The value at this position in the list
  ilist_t *tail;  ///< The rest of the list (NULL if this is the last element)
};

/**
 * @brief Main AST node representing any Serene expression
 *
 * This is the core data structure. Every parsed Serene expression
 * becomes a tree of these nodes. The 'type' field determines
 * which member of the 'data' union is valid.
 */
struct syntax {
  syntax_type_t type; ///< Determines which union member is valid

  union {
    double number;
    char *string;
    char *symbol;
    ilist_t *list;
    syntax_t *quoted;
  } data;
};

/**
 * @brief Token types produced by the lexical analyzer
 *
 * The tokenizer breaks the input stream into these token types.
 * Each token represents a meaningful unit in Serene syntax.
 */
typedef enum {
  TOKEN_EOF,
  TOKEN_LPAREN,
  TOKEN_RPAREN,
  TOKEN_LBRACKET,
  TOKEN_RBRACKET,
  TOKEN_QUOTE,
  TOKEN_QUASIQUOTE,
  TOKEN_UNQUOTE,
  TOKEN_UNQUOTE_SPLICING,
  TOKEN_NUMBER,
  TOKEN_SYMBOL,
  TOKEN_STRING,
  TOKEN_ERROR
} token_type_t;

/**
 * @brief A single token from the lexical analyzer
 *
 * Contains the token type, its textual value, and position information
 * for error reporting.
 */
typedef struct {
  token_type_t type;
  char *value; ///< The actual text (GC-allocated, may be NULL)
  size_t len;
  int line;   ///< Line number in source (1-based)
  int column; ///< Column number in source (1-based)
} token;

/**
 * @brief Tokenizer state for lexical analysis
 *
 * Maintains the current position in the input stream and tracks
 * line/column numbers for error reporting. The tokenizer operates
 * as a finite state machine, consuming characters and producing tokens.
 *
 * UTF-8 Handling:
 * The tokenizer properly handles multi-byte UTF-8 sequences when
 * advancing through the input stream.
 */
typedef struct {
  const char *input;   ///< Input string being tokenized
  size_t pos;          ///< Current byte position in input
  size_t len;          ///< Total length of input in bytes
  int line;            ///< Current line number (1-based)
  int column;          ///< Current column number (1-based)
  token current_token; ///< The most recently produced token
} tokenizer;

/**
 * @brief Parser state for syntactic analysis
 *
 * Contains a tokenizer and error state. The parser uses recursive
 * descent to build an AST from the token stream.
 */
typedef struct {
  tokenizer *tokenizer; ///< The tokenizer providing tokens
  bool has_error;
  char *error_message; ///< Description of the error (GC-allocated)
} parser;

/*
 * PUBLIC API FUNCTIONS
 **/

/**
 * @brief Create a new tokenizer for the given input
 *
 * Initializes a tokenizer that will break the input string into tokens.
 * The first token is immediately generated and stored in current_token.
 *
 * @param input UTF-8 encoded input string to tokenize
 * @return New tokenizer instance, or NULL on allocation failure
 *
 * @note The input string must remain valid for the lifetime of the tokenizer
 */
[[nodiscard]] tokenizer *create_tokenizer(const char *input);

/**
 * @brief Create a new parser for the given input
 *
 * Creates both a parser and its internal tokenizer. The parser is ready
 * to begin parsing immediately after creation.
 *
 * @param input UTF-8 encoded Serene source code to parse
 * @return New parser instance, or NULL on allocation failure
 *
 */
[[nodiscard]] parser *create_parser(const char *input);

/**
 * @brief Parse one complete Serene expression
 *
 * Parses a single Serene expression from the parser's token stream and
 * returns an AST representation. This handles all Serene forms:
 * - Atoms: numbers, symbols, strings
 * - Lists: (expr1 expr2 ...)
 * - Vectors: [expr1 expr2 ...]
 * - Quotes: 'expr, `expr, ,expr, ,@expr
 *
 * @param p Parser instance to read from
 * @return AST node representing the parsed expression, or NULL on error/EOF
 *
 * Error Handling:
 * If parsing fails, returns NULL and sets the parser's error state.
 * Use parser_has_error() and parser_error_message() to check for errors.
 *
 * @example
 * ```c
 * Parser *p = create_parser("(+ 1 2)");
 * Syntax *ast = parse(p);
 * if (parser_has_error(p)) {
 *     printf("Parse error: %s\n", parser_error_message(p));
 * }
 * ```
 */
[[nodiscard]] syntax_t *parse(parser *p);

/**
 * @brief Check if the parser encountered an error
 *
 * @param p Parser instance to check
 * @return true if an error occurred, false otherwise
 */
bool parser_has_error(parser *p);

/**
 * @brief Get the parser's error message
 *
 * @param p Parser instance to check
 * @return Human-readable error description, or "Invalid parser" if p is NULL
 *
 * @note The returned string is GC-managed and remains valid until GC collection
 */
const char *parser_error_message(parser *p);

/**
 * @brief Print a Serene value to stdout
 *
 * Recursively prints the AST in standard Serene notation. Handles all
 * Serene types including nested structures. UTF-8 characters are printed
 * correctly if the locale is properly set.
 *
 * @param val The Serene value to print (may be NULL)
 * @param indent Indentation level (used internally for nested structures)
 *
 * Output Examples:
 * - Numbers: 42, 3.14159
 * - Symbols: hello, +, λ
 * - Strings: "hello world", "UTF-8: αβγ"
 * - Lists: (+ 1 2), (defun f (x) (* x x))
 * - Vectors: [1 2 3], [a b c]
 * - Quotes: 'expr, `(list ,x ,@rest)
 *
 * @note For production use, consider implementing a custom printer
 *       that writes to a string buffer instead of stdout
 */
void print_syntax(syntax_t *val, int indent);

#endif
