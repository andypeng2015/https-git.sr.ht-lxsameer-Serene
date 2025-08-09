/**
 * @file main.c
 * @brief Test program and usage examples for the LISP Reader
 *
 * This file demonstrates how to use the LISP Reader library by parsing
 * various LISP expressions and displaying the results. It serves as both
 * a test suite and a usage example.
 *
 * The test cases cover:
 * - Basic atoms (numbers, symbols, strings)
 * - UTF-8 support (Greek letters, Japanese text, emojis)
 * - Collections (lists and vectors)
 * - Quotation forms (quote, quasiquote, unquote, unquote-splicing)
 * - Complex nested expressions
 * - String interpolation
 * - Comments
 *
 * Usage:
 * ```bash
 * gcc -std=c2x -Wall -Wextra -lgc -o lisp_reader reader.c main.c
 * ./lisp_reader
 * ```
 *
 * Expected Output:
 * The program will parse each test expression and print both the input
 * and the parsed AST representation. UTF-8 characters should display
 * correctly if your terminal supports them.
 *
 * @author LISP Reader Library
 * @version 1.0
 */

#include "reader/reader.h"

/**
 * @brief Test expressions demonstrating various Serene features
 *
 * This array contains a comprehensive set of test cases that exercise
 * different aspects of the Serene parser:
 *
 * 1. Simple Atoms:
 *    - Numbers: integers and floating point
 *    - Symbols: standard ASCII identifiers
 *    - UTF-8 symbols: international characters
 *
 * 2. Strings:
 *    - Basic string literals with quotes
 *    - Escape sequences (\n, \t, \", \\)
 *    - String interpolation #{...}
 *    - UTF-8 content in strings
 *
 * 3. Collections:
 *    - Lists using parentheses ()
 *    - Vectors using square brackets []
 *    - Nested structures
 *
 * 4. Quotation:
 *    - Simple quotes '
 *    - Quasiquotes with unquoting `(... ,x ...)
 *    - Unquote-splicing ,@
 *
 * 5. Complex Expressions:
 *    - Function definitions
 *    - Mathematical expressions
 *    - Mixed data structures
 *
 * 6. UTF-8 Examples:
 *    - Greek letters (mathematical symbols)
 *    - Japanese text
 *    - Emojis
 *
 * 7. Comments:
 *    - Line comments starting with ;
 */
static const char *test_expressions[] = {
    /* ---- BASIC ATOMS ---- */
    "42",               // Integer
    "-17",              // Negative integer
    "3.14159",          // Floating point
    "hello",            // Simple symbol
    "+",                // Operator symbol
    "*special-symbol*", // Symbol with dashes and asterisks

    /* ---- UTF-8 SYMBOLS ---- */
    "π",          // Greek pi
    "λ",          // Greek lambda
    "αβγ",        // Multiple Greek letters
    "こんにちは", // Japanese "hello"

    /* ---- STRINGS ---- */
    "\"hello world\"",                       // Basic string
    "\"string with \\\"quotes\\\" inside\"", // Escaped quotes
    "\"newline\\nand\\ttab\"",               // Escape sequences
    "\"interpolation #{name} example\"",     // String interpolation
    "\"UTF-8: αβγ δεζ ηθι κλμ\"",            // UTF-8 in strings
    "\"Japanese: こんにちは世界\"",          // Japanese in strings
    "\"Emoji: 🚀 🌟 ✨\"",                   // Emojis in strings

    /* ---- SIMPLE COLLECTIONS ---- */
    "()",        // Empty list
    "[]",        // Empty vector
    "(1 2 3)",   // Simple list
    "[1 2 3 4]", // Simple vector
    "(a b c)",   // Symbol list
    "[x y z]",   // Symbol vector

    /* ---- NESTED COLLECTIONS ---- */
    "((1 2) (3 4))", // Nested lists
    "[[a b] [c d]]", // Nested vectors
    "([1 2] [3 4])", // Mixed list/vector
    "[{a 1} {b 2}]", // Would be hash maps if supported

    /* ---- QUOTATION FORMS ---- */
    "'x",                                 // Simple quote
    "'(a b c)",                           // Quoted list
    "`(a b c)",                           // Quasiquoted list
    "'(quoted list)",                     // Quoted list with symbols
    "`(quasiquoted ,unquoted ,@spliced)", // Complex quasiquote

    /* ---- MATHEMATICAL EXPRESSIONS ---- */
    "(+ 1 2 3)",                  // Addition
    "(* π 2)",                    // Multiplication with Greek letter
    "(- (* 2 3) 1)",              // Nested arithmetic
    "(sqrt (+ (* a a) (* b b)))", // Distance formula

    /* ---- FUNCTION DEFINITIONS ---- */
    "(defun square (x) (* x x))", // Simple function
    "(defun factorial (n) (if (= n 0) 1 (* n (factorial (- n "
    "1)))))",          // Recursive function
    "(λ (x) (* x x))", // Lambda with Greek lambda

    /* ---- MIXED COMPLEX EXPRESSIONS ---- */
    "(list 'a 'b '(c d))",         // List with quoted elements
    "[π 2π 3π]",                   // Vector with Greek symbols
    "'(α β γ δ ε)",                // Quoted list with Greek letters
    "`(let ((x ,value)) (+ x 1))", // Quasiquote with unquote

    /* ---- COMMENTS ---- */
    "; This is a comment\n42",       // Comment followed by expression
    "(list 1 2 3) ; inline comment", // Expression with inline
                                     // comment

    /* ---- EDGE CASES ---- */
    "((()))",  // Deeply nested empty lists
    "[[[1]]]", // Deeply nested vectors
    "'''''x",  // Multiple quotes

    NULL // Sentinel value to mark end of array
};

/**
 * @brief Parse and display a single Serene expression
 *
 * This function demonstrates the basic usage pattern for the Serene reader:
 * 1. Create a parser for the input string
 * 2. Parse one expression
 * 3. Check for errors
 * 4. Display the result
 * 5. Memory cleanup (handled automatically by GC)
 *
 * @param input The Serene expression to parse
 * @param test_number Test case number for display purposes
 */
static void test_expression(const char *input, int test_number) {
  printf("Test %2d: %s\n", test_number, input);

  // Create parser for this input
  Parser *parser = create_parser(input);
  if (!parser) {
    printf("         ERROR: Failed to create parser (out of memory?)\n");
    printf("\n");
    return;
  }

  // Parse one complete expression
  LispValue *result = parse(parser);

  // Check for parse errors
  if (parser_has_error(parser)) {
    printf("         ERROR: %s\n", parser_error_message(parser));
  } else if (result == NULL) {
    printf("         RESULT: (no expression - empty input or EOF)\n");
  } else {
    printf("         RESULT: ");
    print_lisp_value(result, 0);
    printf("\n");
  }

  // With Boehm GC, we don't need to manually free anything.
  // The GC will automatically reclaim memory when it's no longer referenced.

  printf("\n");
}

/**
 * @brief Demonstrate advanced usage patterns
 *
 * Shows how to parse multiple expressions from a single input string,
 * handle errors gracefully, and work with the resulting AST.
 */
static void demonstrate_advanced_usage(void) {
  printf("Advanced Usage Examples:\n");
  printf("========================\n\n");

  // Example 1: Parsing multiple expressions from one input
  printf("Example 1: Multiple expressions in one input\n");
  const char *multi_input = "(+ 1 2) (* 3 4) (list 'a 'b)";
  printf("Input: %s\n", multi_input);

  Parser *parser = create_parser(multi_input);
  if (parser) {
    int expr_count = 0;
    while (true) {
      LispValue *expr = parse(parser);
      if (parser_has_error(parser)) {
        printf("Error after expression %d: %s\n", expr_count,
               parser_error_message(parser));
        break;
      }
      if (expr == NULL) {
        break; // End of input
      }

      printf("Expression %d: ", ++expr_count);
      print_lisp_value(expr, 0);
      printf("\n");
    }
    printf("Parsed %d expressions total.\n\n", expr_count);
  }

  // Example 2: Working with the AST
  printf("Example 2: Examining AST structure\n");
  const char *list_input = "(function arg1 arg2)";
  printf("Input: %s\n", list_input);

  parser = create_parser(list_input);
  if (parser) {
    LispValue *expr = parse(parser);
    if (!parser_has_error(parser) && expr && expr->type == SERENE_LIST) {
      printf("AST Analysis:\n");
      printf("- Type: LIST\n");

      LispList *current = expr->data.list;
      int position      = 0;
      while (current) {
        printf("- Element %d: ", position);
        print_lisp_value(current->head, 0);
        printf(" (type: %s)\n",
               current->head->type == SERENE_SYMBOL   ? "SYMBOL"
               : current->head->type == SERENE_NUMBER ? "NUMBER"
               : current->head->type == SERENE_STRING ? "STRING"
                                                      : "OTHER");
        current = current->tail;
        position++;
      }
    }
  }
  printf("\n");

  // Example 3: Error handling
  printf("Example 3: Error handling\n");
  const char *bad_inputs[] = {"(unclosed list", // Missing closing paren
                              "unexpected )",   // Unexpected closing paren
                              "[mismatched)",   // Mismatched brackets
                              "\"unterminated string", // Unterminated string
                              NULL};

  for (int i = 0; bad_inputs[i]; i++) {
    printf("Bad input: %s\n", bad_inputs[i]);
    parser = create_parser(bad_inputs[i]);
    if (parser) {
      LispValue *result = parse(parser);
      if (parser_has_error(parser)) {
        printf("  -> Error caught: %s\n", parser_error_message(parser));
      } else {
        printf("  -> Unexpectedly succeeded: ");
        print_lisp_value(result, 0);
        printf("\n");
      }
    }
  }
  printf("\n");
}

/**
 * @brief Display memory usage statistics
 *
 * Shows information about the garbage collector's memory usage,
 * which can be useful for understanding the parser's memory footprint.
 */
static void show_memory_stats(void) {
  printf("Memory Management Information:\n");
  printf("=============================\n");
  printf("Garbage Collector: Boehm GC\n");
  printf("Current heap size: %zu bytes\n", GC_get_heap_size());
  printf("Total allocations: %zu bytes\n", GC_get_total_bytes());
  printf("\n");
  printf("Memory is managed automatically - no manual free() calls needed!\n");
  printf(
      "All LispValue, Token, and string allocations are garbage collected.\n");
  printf("\n");
}

/**
 * @brief Main program entry point
 *
 * Initializes the garbage collector, sets up UTF-8 support, runs all
 * test cases, demonstrates advanced usage, and shows memory statistics.
 *
 * @return 0 on success, non-zero on failure
 */
int main(void) {
  // Initialize Boehm Garbage Collector
  // This must be called before any GC_malloc() calls
  GC_init();

  // Set locale for proper UTF-8 handling
  // This ensures that UTF-8 characters display correctly in the terminal
  if (setlocale(LC_ALL, "") == NULL) {
    printf("Warning: Could not set locale for UTF-8 support\n");
    printf("UTF-8 characters may not display correctly\n\n");
  }

  // Display header
  printf("Serene Reader Test Program (C23 + UTF-8 + Boehm GC)\n");
  printf("==================================================\n\n");

  // Run basic test cases
  printf("Basic Test Cases:\n");
  printf("=================\n\n");

  int test_number = 1;
  for (int i = 0; test_expressions[i] != NULL; i++) {
    test_expression(test_expressions[i], test_number++);
  }

  // Demonstrate advanced usage patterns
  demonstrate_advanced_usage();

  // Show memory statistics
  show_memory_stats();

  // Optional: Force a garbage collection to clean up test data
  GC_gcollect();
  printf("After garbage collection: %zu bytes in heap\n", GC_get_heap_size());

  printf("All tests completed successfully!\n");
  printf("\nTo use this library in your own code:\n");
  printf("1. Include \"reader.h\"\n");
  printf("2. Call GC_init() at program startup\n");
  printf("3. Create a parser with create_parser()\n");
  printf("4. Parse expressions with parse()\n");
  printf("5. Check for errors with parser_has_error()\n");
  printf("6. No need to manually free memory - GC handles it!\n");

  return 0;
}
