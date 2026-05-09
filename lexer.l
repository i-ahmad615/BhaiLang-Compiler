%{
#ifndef _DEFAULT_SOURCE
#define _DEFAULT_SOURCE
#endif
#include "parser.tab.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern int yylineno;
extern int token_debug_mode;
extern int lexical_error_count;

void lexer_begin_initial(void);

static void print_token(const char *name) {
    if (token_debug_mode) {
        printf("TOKEN %-18s LEXEME '%s'\n", name, yytext);
    }
}
%}

%option noyywrap yylineno
%x PROGRAM AFTER_PROG

WS          [ \t\r]+
ID          [a-zA-Z_][a-zA-Z0-9_]*
INTNUM      [0-9]+
FLOATNUM    [0-9]+"."[0-9]+
STRING_DQ   \"([^\\\"\n]|\\.)*\"
/* Single-quoted string literals like 'ok' (no escaped newline) */
STRING_SQ   \'[^\']*\'

%%

<INITIAL>{
"//".*                          ;
"/*"                            {
                                    int c;
                                    while ((c = input()) != 0) {
                                        if (c == '*') {
                                            if ((c = input()) == '/') break;
                                            unput(c);
                                        }
                                    }
                                }
[\n\f\v]+                       ;
{WS}                            ;
"hi bhai"                       {
                                    BEGIN(PROGRAM);
                                    print_token("PROGRAM_START");
                                    return PROGRAM_START;
                                }
.                               ;
}

<AFTER_PROG>{
"//".*                          ;
"/*"                            {
                                    int c;
                                    while ((c = input()) != 0) {
                                        if (c == '*') {
                                            if ((c = input()) == '/') break;
                                            unput(c);
                                        }
                                    }
                                }
[\n\f\v]+                       ;
{WS}                            ;
.                               ;
}

<PROGRAM>{
"//".*                          ;
"/*"                            {
                                    int c;
                                    while ((c = input()) != 0) {
                                        if (c == '*') {
                                            if ((c = input()) == '/') break;
                                            unput(c);
                                        }
                                    }
                                }

{WS}                            ;
\n                              ;

"nahi to bhai"                  { print_token("ELSEIF"); return ELSEIF; }
"agla dekh bhai"                { print_token("CONTINUE"); return CONTINUE_KW; }
"bas kar bhai"                  { print_token("BREAK"); return BREAK_KW; }
"jab tak bhai"                  { print_token("WHILE"); return WHILE; }
"bhai ye hai"                   { print_token("VAR"); return VAR; }
"agar bhai"                     { print_token("IF"); return IF; }
"warna bhai"                    { print_token("ELSE"); return ELSE; }
"bol bhai"                      { print_token("PRINT"); return PRINT; }
"bye bhai"                      {
                                    BEGIN(AFTER_PROG);
                                    print_token("PROGRAM_END");
                                    return PROGRAM_END;
                                }

"int"                           { print_token("INT_T"); return INT_T; }
"float"                         { print_token("FLOAT_T"); return FLOAT_T; }
"string"                        { print_token("STRING_T"); return STRING_T; }

"nalla"                         { print_token("NULL_KW"); return NULL_KW; }
"sahi"                          { print_token("TRUE_KW"); return TRUE_KW; }
"galat"                         { print_token("FALSE_KW"); return FALSE_KW; }

"le bhai"                       { print_token("INPUT"); return INPUT; }

"+="                            { print_token("PLUSEQ"); return PLUSEQ; }
"-="                            { print_token("MINUSEQ"); return MINUSEQ; }
"*="                            { print_token("MULEQ"); return MULEQ; }
"/="                            { print_token("DIVEQ"); return DIVEQ; }

"&&"                            { print_token("AND"); return AND; }
"||"                            { print_token("OR"); return OR; }
"=="                            { print_token("EQ"); return EQ; }
"!="                            { print_token("NEQ"); return NEQ; }
"<="                            { print_token("LEQ"); return LEQ; }
">="                            { print_token("GEQ"); return GEQ; }
"<"                             { print_token("LT"); return LT; }
">"                             { print_token("GT"); return GT; }
"="                             { print_token("ASSIGN"); return ASSIGN; }
"+"                             { print_token("PLUS"); return PLUS; }
"-"                             { print_token("MINUS"); return MINUS; }
"*"                             { print_token("MUL"); return MUL; }
"/"                             { print_token("DIV"); return DIV; }
"!"                             { print_token("NOT"); return NOT; }

";"                             { print_token("SEMICOLON"); return SEMICOLON; }
","                             { print_token("COMMA"); return COMMA; }
"("                             { print_token("LPAREN"); return LPAREN; }
")"                             { print_token("RPAREN"); return RPAREN; }
"{"                             { print_token("LBRACE"); return LBRACE; }
"}"                             { print_token("RBRACE"); return RBRACE; }

{FLOATNUM}                      {
                                    yylval.fval = (float)atof(yytext);
                                    print_token("FLOAT_LITERAL");
                                    return FLOAT_LITERAL;
                                }
{INTNUM}                        {
                                    yylval.ival = atoi(yytext);
                                    print_token("INT_LITERAL");
                                    return INT_LITERAL;
                                }
{STRING_DQ}                     {
                                    yylval.sval = strdup(yytext);
                                    print_token("STRING_LITERAL");
                                    return STRING_LITERAL;
                                }
{STRING_SQ}                     {
                                    yylval.sval = strdup(yytext);
                                    print_token("CHAR_LITERAL");
                                    return CHAR_LITERAL;
                                }
{ID}                            {
                                    yylval.sval = strdup(yytext);
                                    print_token("ID");
                                    return ID;
                                }

.                               {
                                    lexical_error_count++;
                                    fprintf(stderr,
                                            "Lexical Error at line %d: Invalid token '%s'\n",
                                            yylineno, yytext);
                                }
}

%%

void lexer_begin_initial(void) {
    BEGIN(INITIAL);
}
