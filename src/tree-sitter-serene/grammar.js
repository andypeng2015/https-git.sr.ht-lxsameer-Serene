/**
 * @file A dependently typed lisp
 * @author Sameer Rahmani <lxsameer@gnu.org>
 * @license GPL-3.0-or-later
 */

/// <reference types="tree-sitter-cli/dsl" />
// @ts-check

const common = {
    whitespace: /[ \r\n\t\f\v\p{Zs}\p{Zl}\p{Zp}]/,
    intra_whitespace: /[\t\p{Zs}]/,
    line_ending: /[\n\r\u{2028}\u{0085}]|(\r\n)|(\r\u{0085})/,
    any_char: /.[\r\n\u{85}\u{2028}\u{2029}]/,
    symbol_element: /[^ \r\n\t\f\v\p{Zs}\p{Zl}\p{Zp}#;"'`,\(\)\{\}\[\]\\\|]/,
    boolean: seq("#", /[tTfF]/),
};

const escape_sequence = seq(
    "\\",
    choice(
        /[abtnvfr"\\]/,
        /x[0-9a-fA-F]+;/,
        seq(
            common.intra_whitespace,
            common.line_ending,
            common.intra_whitespace)))

module.exports = grammar({
    name: "serene",

    rules: {
        // Top-level rule - a program is a sequence of expressions
        syntax: $ => repeat($._expression),

        // An expression can be any of these forms
        _expression: $ => choice(
            $.atom,
            $.number,
            $.string,
            $.list,
            $.seq,
            $.character,
            $.quote,
            $.quasiquote,
            $.unquote,
            $.unquote_slicing,
            $.comment,
        ),

        character: $ => token(seq(
            '#\\',
            choice(
                // Named characters
                'newline',
                'space',
                'tab',
                'return',
                'backspace',
                'formfeed',
                'linefeed',
                'page',
                'null',
                'escape',
                /x[0-9a-fA-F]+/,
                // Single character
                /./
            )
        )),

        // Lists are parenthesized expressions
        list: $ => seq(
            '(',
            repeat($._expression),
            ')'
        ),
        seq: $ => seq(
            '[',
            repeat($._expression),
            ']'
        ),
        quote: $ => seq(
            "'",
            $._expression
        ),
        quasiquote: $ => seq(
            "`",
            $._expression
        ),

        unquote: $ => seq(
            "~",
            $._expression
        ),

        unquote_slicing: $ => seq(
            "~@",
            $._expression
        ),
        // Atoms (symbols/identifiers)
        atom: $ => /[a-zA-Z_+\-*\/=<>!?][a-zA-Z0-9_+\-*\/=<>!?]*/,

        // Numbers (integers and floats)
        number: $ => {
            const decimal_digits = /\d+/;
            const signed_integer = seq(optional(choice('-', '+')), decimal_digits);
            const decimal_integer_literal = signed_integer;
            const decimal_literal = choice(
                seq(signed_integer, '.', optional(decimal_digits)),
                seq(optional(signed_integer), '.', decimal_digits),
                decimal_integer_literal
            );
            return token(decimal_literal);
        },
        // Strings (double-quoted with escape sequences)
        string: $ => seq(
            '"',
            repeat(choice(
                token.immediate(/[^"\\]+/),  // any char except " and \
                seq('\\', token.immediate(/./))  // escaped characters
            )),
            '"'
        ),


        // Comments (semicolon to end of line)
        comment: $ => token(/;.*/),

    }
});
