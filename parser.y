/* Types needed by YYSTYPE in parser.tab.h (lexer includes parser.tab.h) */
%code requires {
#include <stddef.h>
struct Expr;
struct Stmt;
typedef enum {
    TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_BOOL, TYPE_NULL, TYPE_INVALID
} DataType;
}

%expect 3

%{
/*
 * BhaiLang — Flex/Bison lab-style compiler.
 * Matches official docs: hi bhai / bye bhai (required wrapper; outside ignored),
 * bhai ye hai, agar / nahi to bhai / warna bhai, jab tak bhai,
 * bol bhai with comma args, += -= *= /=, bas kar bhai, agla dekh bhai,
 * nalla, sahi/galat, '..' strings.
 * int/float/string + le bhai kept as course extensions.
 *
 * Include generated header first: some Bison versions place this prologue before
 * parser.tab.h in parser.tab.c; DataType comes from %%code requires there.
 */
#include "parser.tab.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>

int yylex(void);
void yyerror(const char *s);
int yyparse(void);

void lexer_begin_initial(void);

typedef enum {
    VAL_INT, VAL_FLOAT, VAL_STRING, VAL_BOOL, VAL_NULL, VAL_INVALID
} ValueType;

typedef enum {
    E_INT, E_FLOAT, E_STRING, E_BOOL, E_NULL, E_VAR, E_BIN, E_UNARY
} ExprKind;

typedef enum {
    S_DECL, S_ASSIGN, S_PRINT, S_INPUT, S_IF, S_WHILE, S_BLOCK, S_BREAK, S_CONTINUE
} StmtKind;

typedef enum { EXEC_OK = 0, EXEC_BREAK = 1, EXEC_CONTINUE = 2 } ExecCtrl;

typedef struct Value {
    ValueType type;
    int i;
    float f;
    int b;
    char str[256];
} Value;

typedef struct Expr {
    ExprKind kind;
    char op[16];
    DataType declared_type;
    char name[64];
    Value literal;
    struct Expr *left;
    struct Expr *right;
} Expr;

typedef struct Stmt {
    StmtKind kind;
    DataType decl_type;
    int decl_fixed_type;
    char name[64];
    char compound_op[8];
    Expr *expr;
    Expr **print_exprs;
    int print_count;
    Expr *cond;
    Expr **elif_conds;
    struct Stmt **elif_stmts;
    int elif_count;
    struct Stmt **block_stmts;
    int block_count;
    struct Stmt *then_stmt;
    struct Stmt *else_stmt;
    struct Stmt *body_stmt;
} Stmt;

typedef struct {
    char name[64];
    DataType dtype;
    int type_fixed;
    Value value;
    int initialized;
    int scope;
    int alive;
} Symbol;

typedef struct {
    char result[64];
    char op[8];
    char arg1[128];
    char arg2[128];
    int is_dead;
} TAC;

#define MAX_SYMBOLS 512
#define MAX_STMTS 1024
#define MAX_TAC 2048

Symbol symtab[MAX_SYMBOLS];
int sym_count = 0;
int scope_level = 0;
int semantic_error_count = 0;
int lexical_error_count = 0;
int syntax_error_count = 0;
int token_debug_mode = 0;

Stmt *program_stmts[MAX_STMTS];
int program_stmt_count = 0;

TAC tac_list[MAX_TAC];
int tac_count = 0;
int temp_counter = 0;
int label_counter = 0;

int phase_lex_ok = 1;
int phase_syntax_ok = 1;

Expr *make_int_expr(int v);
Expr *make_float_expr(float v);
Expr *make_string_expr(const char *s);
Expr *make_bool_expr(int b);
Expr *make_null_expr(void);
Expr *make_var_expr(const char *name);
Expr *make_bin_expr(const char *op, Expr *l, Expr *r);
Expr *make_unary_expr(const char *op, Expr *e);

Stmt *make_decl_stmt(DataType t, const char *name, Expr *expr, int fixed);
Stmt *make_assign_stmt(const char *name, Expr *expr);
Stmt *make_compound_assign_stmt(const char *name, const char *op, Expr *expr);
Stmt *make_print_stmt_exprs(Expr **arr, int n);
Stmt *make_input_stmt(const char *name);
Stmt *make_if_chain(Expr *cond, Stmt *then_stmt,
                    Expr **ecs, struct Stmt **ests, int ec, Stmt *else_stmt);
Stmt *make_while_stmt(Expr *cond, Stmt *body);
Stmt *make_block_stmt(Stmt **arr, int count);
Stmt *make_break_stmt(void);
Stmt *make_continue_stmt(void);

void append_program_stmt(Stmt *s);
void reset_compiler_state(void);

int add_symbol(const char *name, DataType t, int type_fixed);
int find_symbol(const char *name);
void display_symbol_table(void);
DataType infer_expr_type(Expr *e);
int value_fits_fixed_type(DataType fixed, Value v);

Value eval_expr(Expr *e);
Value read_symbol_value(int idx);
void assign_symbol_value(int idx, Value v);
ExecCtrl execute_stmt_inner(Stmt *s, int loop_depth);
void execute_program(void);

void emit_tac(const char *res, const char *op, const char *a1, const char *a2);
void generate_tac_expr(Expr *e, char *out_name);
void generate_tac_stmt(Stmt *s);
void generate_tac_program(void);
void optimize_tac(void);
void print_tac(const char *title, int optimized);

char *new_temp(void);
char *new_label(void);
int is_number_str(const char *s);
void run_compiler_from_text(const char *src, int show_tokens_only);
char *read_file_text(const char *path);
char *strip_quotes(char *in);

const char *dtype_name(DataType t);
void print_value_inline(Value v);

extern int yylineno;
typedef struct yy_buffer_state *YY_BUFFER_STATE;
YY_BUFFER_STATE yy_scan_string(const char *yystr);
void yy_delete_buffer(YY_BUFFER_STATE b);
%}

%union {
    int ival;
    float fval;
    char *sval;
    struct Expr *expr;
    struct Stmt *stmt;
    struct {
        struct Stmt **arr;
        int count;
    } stmtlist;
    struct {
        struct Expr **arr;
        int n;
    } exprlist;
    struct {
        struct Expr **elif_conds;
        struct Stmt **elif_stmts;
        int elif_count;
    } elifblk;
    DataType dtype;
}

%token PROGRAM_START PROGRAM_END VAR PRINT INPUT IF ELSE ELSEIF WHILE
%token INT_T FLOAT_T STRING_T TRUE_KW FALSE_KW NULL_KW
%token BREAK_KW CONTINUE_KW
%token ASSIGN PLUS MINUS MUL DIV PLUSEQ MINUSEQ MULEQ DIVEQ
%token AND OR NOT
%token EQ NEQ LT GT LEQ GEQ
%token LPAREN RPAREN LBRACE RBRACE SEMICOLON COMMA
%token <ival> INT_LITERAL
%token <fval> FLOAT_LITERAL
%token <sval> STRING_LITERAL CHAR_LITERAL ID

%type <stmt> statement declaration assignment print_stmt input_stmt if_stmt while_stmt block
%type <stmt> break_stmt continue_stmt else_opt
%type <expr> expression
%type <stmtlist> stmt_list
%type <exprlist> expr_list
%type <elifblk> elif_list_opt elif_list
%type <dtype> type_spec

%left OR
%left AND
%left EQ NEQ
%left LT GT LEQ GEQ
%left PLUS MINUS
%left MUL DIV
%right NOT
%right UMINUS

%%

program:
      PROGRAM_START stmt_list PROGRAM_END
      {
          int i;
          for (i = 0; i < $2.count; i++)
              append_program_stmt($2.arr[i]);
      }
    ;

stmt_list:
      stmt_list statement
      {
          $$.count = $1.count + 1;
          $$.arr = (Stmt **)malloc(sizeof(Stmt *) * $$.count);
          if ($1.count > 0)
              memcpy($$.arr, $1.arr, sizeof(Stmt *) * $1.count);
          $$.arr[$1.count] = $2;
      }
    | /* empty */
      {
          $$.count = 0;
          $$.arr = NULL;
      }
    ;

statement:
      declaration
    | assignment
    | print_stmt
    | input_stmt
    | if_stmt
    | while_stmt
    | block
    | break_stmt
    | continue_stmt
    ;

type_spec:
      INT_T    { $$ = TYPE_INT; }
    | FLOAT_T  { $$ = TYPE_FLOAT; }
    | STRING_T { $$ = TYPE_STRING; }
    ;

declaration:
      type_spec ID SEMICOLON
      {
          $$ = make_decl_stmt($1, $2, NULL, 1);
      }
    | type_spec ID ASSIGN expression SEMICOLON
      {
          $$ = make_decl_stmt($1, $2, $4, 1);
      }
    | VAR ID ASSIGN expression SEMICOLON
      {
          $$ = make_decl_stmt(infer_expr_type($4), $2, $4, 0);
      }
    | VAR ID SEMICOLON
      {
          $$ = make_decl_stmt(TYPE_INVALID, $2, NULL, 0);
      }
    ;

assignment:
      ID ASSIGN expression SEMICOLON
      {
          $$ = make_assign_stmt($1, $3);
      }
    | ID PLUSEQ expression SEMICOLON
      {
          $$ = make_compound_assign_stmt($1, "+", $3);
      }
    | ID MINUSEQ expression SEMICOLON
      {
          $$ = make_compound_assign_stmt($1, "-", $3);
      }
    | ID MULEQ expression SEMICOLON
      {
          $$ = make_compound_assign_stmt($1, "*", $3);
      }
    | ID DIVEQ expression SEMICOLON
      {
          $$ = make_compound_assign_stmt($1, "/", $3);
      }
    ;

print_stmt:
      PRINT LPAREN expr_list RPAREN SEMICOLON
      {
          $$ = make_print_stmt_exprs($3.arr, $3.n);
      }
    ;

expr_list:
      expression
      {
          $$.arr = (Expr **)malloc(sizeof(Expr *));
          $$.arr[0] = $1;
          $$.n = 1;
      }
    | expr_list COMMA expression
      {
          $$.n = $1.n + 1;
          $$.arr = (Expr **)realloc($1.arr, sizeof(Expr *) * $$.n);
          $$.arr[$$.n - 1] = $3;
      }
    ;

input_stmt:
      INPUT LPAREN ID RPAREN SEMICOLON
      {
          $$ = make_input_stmt($3);
      }
    ;

elif_list_opt:
      /* empty */
      {
          $$.elif_conds = NULL;
          $$.elif_stmts = NULL;
          $$.elif_count = 0;
      }
    | elif_list { $$ = $1; }
    ;

elif_list:
      ELSEIF LPAREN expression RPAREN statement
      {
          $$.elif_count = 1;
          $$.elif_conds = (Expr **)malloc(sizeof(Expr *));
          $$.elif_stmts = (Stmt **)malloc(sizeof(Stmt *));
          $$.elif_conds[0] = $3;
          $$.elif_stmts[0] = $5;
      }
    | elif_list ELSEIF LPAREN expression RPAREN statement
      {
          $$.elif_count = $1.elif_count + 1;
          $$.elif_conds = (Expr **)realloc($1.elif_conds, sizeof(Expr *) * $$.elif_count);
          $$.elif_stmts = (Stmt **)realloc($1.elif_stmts, sizeof(Stmt *) * $$.elif_count);
          $$.elif_conds[$$.elif_count - 1] = $4;
          $$.elif_stmts[$$.elif_count - 1] = $6;
      }
    ;

if_stmt:
      IF LPAREN expression RPAREN statement elif_list_opt else_opt
      {
          $$ = make_if_chain($3, $5, $6.elif_conds, $6.elif_stmts, $6.elif_count, $7);
      }
    ;

else_opt:
      /* empty */ { $$ = NULL; }
    | ELSE statement { $$ = $2; }
    ;

while_stmt:
      WHILE LPAREN expression RPAREN statement
      {
          $$ = make_while_stmt($3, $5);
      }
    ;

break_stmt:
      BREAK_KW SEMICOLON { $$ = make_break_stmt(); }
    ;

continue_stmt:
      CONTINUE_KW SEMICOLON { $$ = make_continue_stmt(); }
    ;

block:
      LBRACE stmt_list RBRACE
      {
          $$ = make_block_stmt($2.arr, $2.count);
      }
    ;

expression:
      expression PLUS expression   { $$ = make_bin_expr("+", $1, $3); }
    | expression MINUS expression { $$ = make_bin_expr("-", $1, $3); }
    | expression MUL expression   { $$ = make_bin_expr("*", $1, $3); }
    | expression DIV expression   { $$ = make_bin_expr("/", $1, $3); }
    | expression EQ expression    { $$ = make_bin_expr("==", $1, $3); }
    | expression NEQ expression   { $$ = make_bin_expr("!=", $1, $3); }
    | expression LT expression    { $$ = make_bin_expr("<", $1, $3); }
    | expression GT expression    { $$ = make_bin_expr(">", $1, $3); }
    | expression LEQ expression   { $$ = make_bin_expr("<=", $1, $3); }
    | expression GEQ expression   { $$ = make_bin_expr(">=", $1, $3); }
    | expression AND expression   { $$ = make_bin_expr("&&", $1, $3); }
    | expression OR expression    { $$ = make_bin_expr("||", $1, $3); }
    | NOT expression              { $$ = make_unary_expr("!", $2); }
    | MINUS expression %prec UMINUS { $$ = make_unary_expr("NEG", $2); }
    | LPAREN expression RPAREN    { $$ = $2; }
    | INT_LITERAL                 { $$ = make_int_expr($1); }
    | FLOAT_LITERAL               { $$ = make_float_expr($1); }
    | STRING_LITERAL              { $$ = make_string_expr(strip_quotes($1)); }
    | CHAR_LITERAL                { $$ = make_string_expr(strip_quotes($1)); }
    | NULL_KW                     { $$ = make_null_expr(); }
    | TRUE_KW                     { $$ = make_bool_expr(1); }
    | FALSE_KW                    { $$ = make_bool_expr(0); }
    | ID                          { $$ = make_var_expr($1); }
    ;

%%

Expr *alloc_expr(void) {
    return (Expr *)calloc(1, sizeof(Expr));
}

Stmt *alloc_stmt(void) {
    return (Stmt *)calloc(1, sizeof(Stmt));
}

Expr *make_int_expr(int v) {
    Expr *e = alloc_expr();
    e->kind = E_INT;
    e->literal.type = VAL_INT;
    e->literal.i = v;
    return e;
}

Expr *make_float_expr(float v) {
    Expr *e = alloc_expr();
    e->kind = E_FLOAT;
    e->literal.type = VAL_FLOAT;
    e->literal.f = v;
    return e;
}

Expr *make_string_expr(const char *s) {
    Expr *e = alloc_expr();
    e->kind = E_STRING;
    e->literal.type = VAL_STRING;
    strncpy(e->literal.str, s, sizeof(e->literal.str) - 1);
    return e;
}

Expr *make_bool_expr(int b) {
    Expr *e = alloc_expr();
    e->kind = E_BOOL;
    e->literal.type = VAL_BOOL;
    e->literal.b = b ? 1 : 0;
    return e;
}

Expr *make_null_expr(void) {
    Expr *e = alloc_expr();
    e->kind = E_NULL;
    e->literal.type = VAL_NULL;
    return e;
}

Expr *make_var_expr(const char *name) {
    Expr *e = alloc_expr();
    e->kind = E_VAR;
    strncpy(e->name, name, sizeof(e->name) - 1);
    return e;
}

Expr *make_bin_expr(const char *op, Expr *l, Expr *r) {
    Expr *e = alloc_expr();
    e->kind = E_BIN;
    strncpy(e->op, op, sizeof(e->op) - 1);
    e->left = l;
    e->right = r;
    return e;
}

Expr *make_unary_expr(const char *op, Expr *inner) {
    Expr *e = alloc_expr();
    e->kind = E_UNARY;
    strncpy(e->op, op, sizeof(e->op) - 1);
    e->left = inner;
    return e;
}

Stmt *make_decl_stmt(DataType t, const char *name, Expr *expr, int fixed) {
    Stmt *s = alloc_stmt();
    s->kind = S_DECL;
    s->decl_type = t;
    s->decl_fixed_type = fixed;
    strncpy(s->name, name, sizeof(s->name) - 1);
    s->expr = expr;
    return s;
}

Stmt *make_assign_stmt(const char *name, Expr *expr) {
    Stmt *s = alloc_stmt();
    s->kind = S_ASSIGN;
    strncpy(s->name, name, sizeof(s->name) - 1);
    s->expr = expr;
    s->compound_op[0] = '\0';
    return s;
}

Stmt *make_compound_assign_stmt(const char *name, const char *op, Expr *expr) {
    Stmt *s = alloc_stmt();
    s->kind = S_ASSIGN;
    strncpy(s->name, name, sizeof(s->name) - 1);
    strncpy(s->compound_op, op, sizeof(s->compound_op) - 1);
    s->expr = expr;
    return s;
}

Stmt *make_print_stmt_exprs(Expr **arr, int n) {
    Stmt *s = alloc_stmt();
    s->kind = S_PRINT;
    s->print_exprs = arr;
    s->print_count = n;
    return s;
}

Stmt *make_input_stmt(const char *name) {
    Stmt *s = alloc_stmt();
    s->kind = S_INPUT;
    strncpy(s->name, name, sizeof(s->name) - 1);
    return s;
}

Stmt *make_if_chain(Expr *cond, Stmt *then_stmt,
                    Expr **ecs, struct Stmt **ests, int ec, Stmt *else_stmt) {
    Stmt *s = alloc_stmt();
    s->kind = S_IF;
    s->cond = cond;
    s->then_stmt = then_stmt;
    s->elif_conds = ecs;
    s->elif_stmts = ests;
    s->elif_count = ec;
    s->else_stmt = else_stmt;
    return s;
}

Stmt *make_while_stmt(Expr *cond, Stmt *body) {
    Stmt *s = alloc_stmt();
    s->kind = S_WHILE;
    s->cond = cond;
    s->body_stmt = body;
    return s;
}

Stmt *make_block_stmt(Stmt **arr, int count) {
    Stmt *s = alloc_stmt();
    s->kind = S_BLOCK;
    s->block_stmts = arr;
    s->block_count = count;
    return s;
}

Stmt *make_break_stmt(void) {
    Stmt *s = alloc_stmt();
    s->kind = S_BREAK;
    return s;
}

Stmt *make_continue_stmt(void) {
    Stmt *s = alloc_stmt();
    s->kind = S_CONTINUE;
    return s;
}

void append_program_stmt(Stmt *s) {
    if (program_stmt_count < MAX_STMTS)
        program_stmts[program_stmt_count++] = s;
}

int add_symbol(const char *name, DataType t, int type_fixed) {
    int i;
    for (i = 0; i < sym_count; i++) {
        if (symtab[i].alive && symtab[i].scope == scope_level &&
            strcmp(symtab[i].name, name) == 0) {
            fprintf(stderr, "Semantic Error at line %d: Duplicate declaration of '%s'\n",
                    yylineno, name);
            semantic_error_count++;
            return -1;
        }
    }
    if (sym_count >= MAX_SYMBOLS)
        return -1;
    strncpy(symtab[sym_count].name, name, sizeof(symtab[sym_count].name) - 1);
    symtab[sym_count].dtype = t;
    symtab[sym_count].type_fixed = type_fixed;
    symtab[sym_count].initialized = 0;
    symtab[sym_count].scope = scope_level;
    symtab[sym_count].alive = 1;
    symtab[sym_count].value.type = VAL_INVALID;
    sym_count++;
    return sym_count - 1;
}

int find_symbol(const char *name) {
    int i;
    for (i = sym_count - 1; i >= 0; i--) {
        if (symtab[i].alive && strcmp(symtab[i].name, name) == 0)
            return i;
    }
    return -1;
}

const char *dtype_name(DataType t) {
    switch (t) {
        case TYPE_INT: return "int";
        case TYPE_FLOAT: return "float";
        case TYPE_STRING: return "string";
        case TYPE_BOOL: return "bool";
        case TYPE_NULL: return "nalla";
        default: return "?";
    }
}

DataType infer_expr_type(Expr *e) {
    DataType lt, rt;
    int idx;
    if (!e)
        return TYPE_INVALID;
    switch (e->kind) {
        case E_INT: return TYPE_INT;
        case E_FLOAT: return TYPE_FLOAT;
        case E_STRING: return TYPE_STRING;
        case E_BOOL: return TYPE_BOOL;
        case E_NULL: return TYPE_NULL;
        case E_VAR:
            idx = find_symbol(e->name);
            if (idx < 0) {
                fprintf(stderr, "Semantic Error at line %d: Variable '%s' not declared\n",
                        yylineno, e->name);
                semantic_error_count++;
                return TYPE_INVALID;
            }
            if (!symtab[idx].initialized)
                return TYPE_INVALID;
            return symtab[idx].dtype;
        case E_UNARY:
            if (strcmp(e->op, "!") == 0)
                return TYPE_BOOL;
            return infer_expr_type(e->left);
        case E_BIN:
            lt = infer_expr_type(e->left);
            rt = infer_expr_type(e->right);
            if (strcmp(e->op, "+") == 0 || strcmp(e->op, "-") == 0 ||
                strcmp(e->op, "*") == 0 || strcmp(e->op, "/") == 0) {
                if (lt == TYPE_STRING || rt == TYPE_STRING || lt == TYPE_NULL || rt == TYPE_NULL)
                    return TYPE_INVALID;
                if (lt == TYPE_FLOAT || rt == TYPE_FLOAT)
                    return TYPE_FLOAT;
                return TYPE_INT;
            }
            return TYPE_BOOL;
        default:
            return TYPE_INVALID;
    }
}

int value_fits_fixed_type(DataType fixed, Value v) {
    switch (fixed) {
        case TYPE_INT:
            return v.type == VAL_INT || v.type == VAL_BOOL || v.type == VAL_FLOAT;
        case TYPE_FLOAT:
            return v.type == VAL_INT || v.type == VAL_FLOAT || v.type == VAL_BOOL;
        case TYPE_STRING:
            return v.type == VAL_STRING;
        case TYPE_BOOL:
            return v.type == VAL_BOOL || v.type == VAL_INT;
        default:
            return 1;
    }
}

static Value make_invalid_value(void) {
    Value v;
    memset(&v, 0, sizeof(Value));
    v.type = VAL_INVALID;
    return v;
}

static int val_truthy(Value v) {
    if (v.type == VAL_BOOL)
        return v.b;
    if (v.type == VAL_INT)
        return v.i != 0;
    if (v.type == VAL_FLOAT)
        return v.f != 0.0f;
    if (v.type == VAL_NULL)
        return 0;
    if (v.type == VAL_STRING)
        return v.str[0] != '\0';
    return 0;
}

static float val_to_float(Value v) {
    if (v.type == VAL_FLOAT)
        return v.f;
    if (v.type == VAL_INT)
        return (float)v.i;
    if (v.type == VAL_BOOL)
        return (float)v.b;
    return 0.0f;
}

static int values_equal(Value a, Value b) {
    if (a.type != b.type) {
        if ((a.type == VAL_INT || a.type == VAL_FLOAT) &&
            (b.type == VAL_INT || b.type == VAL_FLOAT))
            return val_to_float(a) == val_to_float(b);
        return 0;
    }
    switch (a.type) {
        case VAL_INT: return a.i == b.i;
        case VAL_FLOAT: return a.f == b.f;
        case VAL_BOOL: return a.b == b.b;
        case VAL_STRING: return strcmp(a.str, b.str) == 0;
        case VAL_NULL: return 1;
        default: return 0;
    }
}

Value eval_expr(Expr *e) {
    Value lv, rv, out;
    int idx;
    out = make_invalid_value();
    if (!e)
        return out;

    if (e->kind == E_INT || e->kind == E_FLOAT || e->kind == E_STRING ||
        e->kind == E_BOOL || e->kind == E_NULL)
        return e->literal;

    if (e->kind == E_VAR) {
        idx = find_symbol(e->name);
        if (idx < 0) {
            fprintf(stderr, "Semantic Error at line %d: Variable '%s' not declared\n",
                    yylineno, e->name);
            semantic_error_count++;
            return out;
        }
        if (!symtab[idx].initialized) {
            fprintf(stderr, "Semantic Error at line %d: Variable '%s' used before initialization\n",
                    yylineno, e->name);
            semantic_error_count++;
            return out;
        }
        return symtab[idx].value;
    }

    if (e->kind == E_UNARY) {
        lv = eval_expr(e->left);
        if (strcmp(e->op, "!") == 0) {
            out.type = VAL_BOOL;
            if (lv.type == VAL_BOOL)
                out.b = !lv.b;
            else if (lv.type == VAL_INT)
                out.b = !lv.i;
            else if (lv.type == VAL_FLOAT)
                out.b = (lv.f == 0.0f);
            else if (lv.type == VAL_NULL)
                out.b = 1;
            else
                out.b = 0;
            return out;
        }
        if (strcmp(e->op, "NEG") == 0) {
            if (lv.type == VAL_FLOAT) {
                out.type = VAL_FLOAT;
                out.f = -lv.f;
            } else if (lv.type == VAL_INT) {
                out.type = VAL_INT;
                out.i = -lv.i;
            }
            return out;
        }
    }

    lv = eval_expr(e->left);
    rv = eval_expr(e->right);

    if (strcmp(e->op, "+") == 0 || strcmp(e->op, "-") == 0 ||
        strcmp(e->op, "*") == 0 || strcmp(e->op, "/") == 0) {
        if (lv.type == VAL_STRING || rv.type == VAL_STRING ||
            lv.type == VAL_NULL || rv.type == VAL_NULL)
            return out;
        if (lv.type == VAL_FLOAT || rv.type == VAL_FLOAT) {
            float a = (lv.type == VAL_FLOAT) ? lv.f : (float)lv.i;
            float b = (rv.type == VAL_FLOAT) ? rv.f : (float)rv.i;
            out.type = VAL_FLOAT;
            if (strcmp(e->op, "+") == 0)
                out.f = a + b;
            if (strcmp(e->op, "-") == 0)
                out.f = a - b;
            if (strcmp(e->op, "*") == 0)
                out.f = a * b;
            if (strcmp(e->op, "/") == 0)
                out.f = (b == 0.0f) ? 0.0f : a / b;
        } else {
            out.type = VAL_INT;
            if (strcmp(e->op, "+") == 0)
                out.i = lv.i + rv.i;
            if (strcmp(e->op, "-") == 0)
                out.i = lv.i - rv.i;
            if (strcmp(e->op, "*") == 0)
                out.i = lv.i * rv.i;
            if (strcmp(e->op, "/") == 0)
                out.i = (rv.i == 0) ? 0 : lv.i / rv.i;
        }
        return out;
    }

    out.type = VAL_BOOL;
    if (strcmp(e->op, "&&") == 0)
        out.b = val_truthy(lv) && val_truthy(rv);
    else if (strcmp(e->op, "||") == 0)
        out.b = val_truthy(lv) || val_truthy(rv);
    else if (strcmp(e->op, "==") == 0)
        out.b = values_equal(lv, rv);
    else if (strcmp(e->op, "!=") == 0)
        out.b = !values_equal(lv, rv);
    else {
        float a = val_to_float(lv);
        float b = val_to_float(rv);
        if (strcmp(e->op, "<") == 0)
            out.b = (a < b);
        else if (strcmp(e->op, ">") == 0)
            out.b = (a > b);
        else if (strcmp(e->op, "<=") == 0)
            out.b = (a <= b);
        else if (strcmp(e->op, ">=") == 0)
            out.b = (a >= b);
        else
            out.b = 0;
    }
    return out;
}

static void value_to_leaf_expr(Value v, Expr *out) {
    memset(out, 0, sizeof(Expr));
    out->literal = v;
    switch (v.type) {
        case VAL_INT: out->kind = E_INT; break;
        case VAL_FLOAT: out->kind = E_FLOAT; break;
        case VAL_STRING: out->kind = E_STRING; break;
        case VAL_BOOL: out->kind = E_BOOL; break;
        case VAL_NULL: out->kind = E_NULL; break;
        default: out->kind = E_INT; break;
    }
}

static Value apply_bin_op(const char *op, Value lv, Value rv) {
    Expr L, R, tmp_e;
    value_to_leaf_expr(lv, &L);
    value_to_leaf_expr(rv, &R);
    memset(&tmp_e, 0, sizeof(tmp_e));
    tmp_e.kind = E_BIN;
    strncpy(tmp_e.op, op, sizeof(tmp_e.op) - 1);
    tmp_e.left = &L;
    tmp_e.right = &R;
    return eval_expr(&tmp_e);
}

void print_value_inline(Value v) {
    switch (v.type) {
        case VAL_INT: printf("%d", v.i); break;
        case VAL_FLOAT: printf("%g", v.f); break;
        case VAL_STRING: printf("%s", v.str); break;
        case VAL_BOOL: printf("%s", v.b ? "sahi" : "galat"); break;
        case VAL_NULL: printf("nalla"); break;
        default: printf("?"); break;
    }
}

Value read_symbol_value(int idx) {
    if (idx < 0)
        return make_invalid_value();
    if (!symtab[idx].initialized)
        return make_invalid_value();
    return symtab[idx].value;
}

void assign_symbol_value(int idx, Value v) {
    if (idx < 0)
        return;
    symtab[idx].value = v;
    symtab[idx].initialized = 1;
    if (!symtab[idx].type_fixed) {
        switch (v.type) {
            case VAL_INT: symtab[idx].dtype = TYPE_INT; break;
            case VAL_FLOAT: symtab[idx].dtype = TYPE_FLOAT; break;
            case VAL_STRING: symtab[idx].dtype = TYPE_STRING; break;
            case VAL_BOOL: symtab[idx].dtype = TYPE_BOOL; break;
            case VAL_NULL: symtab[idx].dtype = TYPE_NULL; break;
            default: break;
        }
    }
}

ExecCtrl execute_stmt_inner(Stmt *s, int loop_depth) {
    int idx, i, start;
    Value v, condv, curv, rhs;
    char input_buf[256];

    if (!s)
        return EXEC_OK;

    switch (s->kind) {
        case S_DECL:
            idx = add_symbol(s->name, s->decl_type, s->decl_fixed_type);
            if (idx < 0)
                return EXEC_OK;
            if (s->decl_fixed_type && s->decl_type != TYPE_INVALID)
                symtab[idx].dtype = s->decl_type;
            if (s->expr) {
                v = eval_expr(s->expr);
                if (v.type == VAL_INVALID)
                    return EXEC_OK;
                if (symtab[idx].type_fixed && !value_fits_fixed_type(symtab[idx].dtype, v)) {
                    fprintf(stderr, "Semantic Error at line %d: Type mismatch in declaration of '%s'\n",
                            yylineno, s->name);
                    semantic_error_count++;
                    return EXEC_OK;
                }
                assign_symbol_value(idx, v);
            }
            return EXEC_OK;

        case S_ASSIGN:
            idx = find_symbol(s->name);
            if (idx < 0) {
                fprintf(stderr, "Semantic Error at line %d: Variable '%s' not declared\n",
                        yylineno, s->name);
                semantic_error_count++;
                return EXEC_OK;
            }
            if (s->compound_op[0] == '\0') {
                v = eval_expr(s->expr);
                if (v.type == VAL_INVALID)
                    return EXEC_OK;
                if (symtab[idx].type_fixed && !value_fits_fixed_type(symtab[idx].dtype, v)) {
                    fprintf(stderr, "Semantic Error at line %d: Type mismatch in assignment to '%s'\n",
                            yylineno, s->name);
                    semantic_error_count++;
                    return EXEC_OK;
                }
                assign_symbol_value(idx, v);
            } else {
                curv = read_symbol_value(idx);
                if (curv.type == VAL_INVALID) {
                    fprintf(stderr,
                            "Semantic Error at line %d: Variable '%s' must be initialized before compound assignment (+=, -=, *=, /=)\n",
                            yylineno, s->name);
                    semantic_error_count++;
                    return EXEC_OK;
                }
                rhs = eval_expr(s->expr);
                if (rhs.type == VAL_INVALID)
                    return EXEC_OK;
                v = apply_bin_op(s->compound_op, curv, rhs);
                if (v.type == VAL_INVALID) {
                    fprintf(stderr, "Semantic Error at line %d: Invalid compound assignment for '%s'\n",
                            yylineno, s->name);
                    semantic_error_count++;
                    return EXEC_OK;
                }
                if (symtab[idx].type_fixed && !value_fits_fixed_type(symtab[idx].dtype, v)) {
                    fprintf(stderr, "Semantic Error at line %d: Type mismatch in compound assignment to '%s'\n",
                            yylineno, s->name);
                    semantic_error_count++;
                    return EXEC_OK;
                }
                assign_symbol_value(idx, v);
            }
            return EXEC_OK;

        case S_PRINT:
            for (i = 0; i < s->print_count; i++) {
                if (i)
                    printf(" ");
                v = eval_expr(s->print_exprs[i]);
                print_value_inline(v);
            }
            printf("\n");
            return EXEC_OK;

        case S_INPUT:
            idx = find_symbol(s->name);
            if (idx < 0) {
                fprintf(stderr, "Semantic Error at line %d: Variable '%s' not declared for input\n",
                        yylineno, s->name);
                semantic_error_count++;
                return EXEC_OK;
            }
            printf("Enter value for %s: ", s->name);
            if (!fgets(input_buf, sizeof(input_buf), stdin))
                return EXEC_OK;
            input_buf[strcspn(input_buf, "\r\n")] = '\0';
            memset(&v, 0, sizeof(v));
            if (symtab[idx].dtype == TYPE_FLOAT ||
                (!symtab[idx].type_fixed && strchr(input_buf, '.'))) {
                v.type = VAL_FLOAT;
                v.f = (float)atof(input_buf);
            } else if (symtab[idx].dtype == TYPE_STRING ||
                       (!symtab[idx].type_fixed &&
                        input_buf[0] != '\0' &&
                        !isdigit((unsigned char)input_buf[0]) &&
                        input_buf[0] != '-' && input_buf[0] != '+')) {
                v.type = VAL_STRING;
                strncpy(v.str, input_buf, sizeof(v.str) - 1);
            } else {
                v.type = VAL_INT;
                v.i = atoi(input_buf);
            }
            assign_symbol_value(idx, v);
            return EXEC_OK;

        case S_BLOCK:
            scope_level++;
            start = sym_count;
            for (i = 0; i < s->block_count; i++) {
                ExecCtrl r = execute_stmt_inner(s->block_stmts[i], loop_depth);
                if (r != EXEC_OK) {
                    while (sym_count > start)
                        sym_count--;
                    scope_level--;
                    return r;
                }
            }
            while (sym_count > start)
                sym_count--;
            scope_level--;
            return EXEC_OK;

        case S_IF:
            condv = eval_expr(s->cond);
            if (val_truthy(condv))
                return execute_stmt_inner(s->then_stmt, loop_depth);
            for (i = 0; i < s->elif_count; i++) {
                condv = eval_expr(s->elif_conds[i]);
                if (val_truthy(condv))
                    return execute_stmt_inner(s->elif_stmts[i], loop_depth);
            }
            if (s->else_stmt)
                return execute_stmt_inner(s->else_stmt, loop_depth);
            return EXEC_OK;

        case S_WHILE: {
            int guard = 0;
            while (1) {
                condv = eval_expr(s->cond);
                if (!val_truthy(condv))
                    break;
                ExecCtrl r = execute_stmt_inner(s->body_stmt, loop_depth + 1);
                if (r == EXEC_BREAK)
                    break;
                if (r == EXEC_CONTINUE)
                    continue;
                if (r != EXEC_OK)
                    return r;
                guard++;
                if (guard > 100000)
                    break;
            }
            return EXEC_OK;
        }

        case S_BREAK:
            if (loop_depth == 0) {
                fprintf(stderr, "Semantic Error at line %d: 'bas kar bhai' used outside loop\n",
                        yylineno);
                semantic_error_count++;
                return EXEC_OK;
            }
            return EXEC_BREAK;

        case S_CONTINUE:
            if (loop_depth == 0) {
                fprintf(stderr, "Semantic Error at line %d: 'agla dekh bhai' used outside loop\n",
                        yylineno);
                semantic_error_count++;
                return EXEC_OK;
            }
            return EXEC_CONTINUE;

        default:
            return EXEC_OK;
    }
}

void execute_program(void) {
    int i;
    printf("\nProgram Output:\n");
    for (i = 0; i < program_stmt_count; i++)
        execute_stmt_inner(program_stmts[i], 0);
}

void display_symbol_table(void) {
    int i;
    printf("\n----- SYMBOL TABLE -----\n");
    printf("%-10s %-10s %-10s\n", "Name", "Type", "Value");
    for (i = 0; i < sym_count; i++) {
        if (!symtab[i].alive)
            continue;
        printf("%-10s %-10s ", symtab[i].name, dtype_name(symtab[i].dtype));
        if (!symtab[i].initialized)
            printf("uninit\n");
        else {
            print_value_inline(symtab[i].value);
            printf("\n");
        }
    }
    printf("------------------------\n");
}

char *new_temp(void) {
    char *buf = (char *)malloc(32);
    sprintf(buf, "t%d", ++temp_counter);
    return buf;
}

char *new_label(void) {
    char *buf = (char *)malloc(32);
    sprintf(buf, "L%d", ++label_counter);
    return buf;
}

/* Operand buffers for TAC generation (must hold quoted string literals up to Value.str size) */
#define TAC_OPERAND_MAX 320

void emit_tac(const char *res, const char *op, const char *a1, const char *a2) {
    if (tac_count >= MAX_TAC)
        return;
    strncpy(tac_list[tac_count].result, res ? res : "", sizeof(tac_list[tac_count].result) - 1);
    strncpy(tac_list[tac_count].op, op ? op : "", sizeof(tac_list[tac_count].op) - 1);
    strncpy(tac_list[tac_count].arg1, a1 ? a1 : "", sizeof(tac_list[tac_count].arg1) - 1);
    strncpy(tac_list[tac_count].arg2, a2 ? a2 : "", sizeof(tac_list[tac_count].arg2) - 1);
    tac_list[tac_count].is_dead = 0;
    tac_count++;
}

void generate_tac_expr(Expr *e, char *out_name) {
    char l[TAC_OPERAND_MAX], r[TAC_OPERAND_MAX];
    char *tmp;
    if (!e) {
        strncpy(out_name, "0", TAC_OPERAND_MAX - 1);
        out_name[TAC_OPERAND_MAX - 1] = '\0';
        return;
    }
    if (e->kind == E_INT) {
        snprintf(out_name, TAC_OPERAND_MAX, "%d", e->literal.i);
        return;
    }
    if (e->kind == E_FLOAT) {
        snprintf(out_name, TAC_OPERAND_MAX, "%g", e->literal.f);
        return;
    }
    if (e->kind == E_STRING) {
        snprintf(out_name, TAC_OPERAND_MAX, "\"%s\"", e->literal.str);
        return;
    }
    if (e->kind == E_BOOL) {
        strcpy(out_name, e->literal.b ? "1" : "0");
        return;
    }
    if (e->kind == E_NULL) {
        strcpy(out_name, "nalla");
        return;
    }
    if (e->kind == E_VAR) {
        strcpy(out_name, e->name);
        return;
    }
    if (e->kind == E_UNARY) {
        generate_tac_expr(e->left, l);
        tmp = new_temp();
        if (strcmp(e->op, "NEG") == 0)
            emit_tac(tmp, "-", "0", l);
        else
            emit_tac(tmp, "!", l, "");
        strcpy(out_name, tmp);
        free(tmp);
        return;
    }
    generate_tac_expr(e->left, l);
    generate_tac_expr(e->right, r);
    tmp = new_temp();
    emit_tac(tmp, e->op, l, r);
    strcpy(out_name, tmp);
    free(tmp);
}

void generate_tac_if_chain(Stmt *s) {
    int i;
    char cbuf[TAC_OPERAND_MAX], *fail_label, *end_label;

    end_label = new_label();

    fail_label = new_label();
    generate_tac_expr(s->cond, cbuf);
    emit_tac("ifFalse", "goto", cbuf, fail_label);
    generate_tac_stmt(s->then_stmt);
    emit_tac("goto", "", end_label, "");
    emit_tac(fail_label, "label", "", "");
    free(fail_label);

    for (i = 0; i < s->elif_count; i++) {
        fail_label = new_label();
        generate_tac_expr(s->elif_conds[i], cbuf);
        emit_tac("ifFalse", "goto", cbuf, fail_label);
        generate_tac_stmt(s->elif_stmts[i]);
        emit_tac("goto", "", end_label, "");
        emit_tac(fail_label, "label", "", "");
        free(fail_label);
    }

    if (s->else_stmt)
        generate_tac_stmt(s->else_stmt);
    emit_tac(end_label, "label", "", "");
    free(end_label);
}

void generate_tac_stmt(Stmt *s) {
    int i;
    char ebuf[TAC_OPERAND_MAX], cbuf[TAC_OPERAND_MAX], *l_start, *l_end;
    Expr *comb;

    if (!s)
        return;

    switch (s->kind) {
        case S_DECL:
        case S_ASSIGN:
            if (s->compound_op[0] != '\0') {
                comb = make_bin_expr(s->compound_op, make_var_expr(s->name), s->expr);
                generate_tac_expr(comb, ebuf);
                emit_tac(s->name, "=", ebuf, "");
            } else if (s->expr) {
                generate_tac_expr(s->expr, ebuf);
                emit_tac(s->name, "=", ebuf, "");
            }
            return;

        case S_PRINT:
            for (i = 0; i < s->print_count; i++) {
                generate_tac_expr(s->print_exprs[i], ebuf);
                emit_tac("print", "=", ebuf, "");
            }
            return;

        case S_INPUT:
            emit_tac("input", "=", s->name, "");
            return;

        case S_BLOCK:
            for (i = 0; i < s->block_count; i++)
                generate_tac_stmt(s->block_stmts[i]);
            return;

        case S_IF:
            generate_tac_if_chain(s);
            return;

        case S_WHILE:
            l_start = new_label();
            l_end = new_label();
            emit_tac(l_start, "label", "", "");
            generate_tac_expr(s->cond, cbuf);
            emit_tac("ifFalse", "goto", cbuf, l_end);
            generate_tac_stmt(s->body_stmt);
            emit_tac("goto", "", l_start, "");
            emit_tac(l_end, "label", "", "");
            free(l_start);
            free(l_end);
            return;

        case S_BREAK:
            emit_tac("break", "", "", "");
            return;

        case S_CONTINUE:
            emit_tac("continue", "", "", "");
            return;

        default:
            return;
    }
}

void generate_tac_program(void) {
    int i;
    tac_count = 0;
    temp_counter = 0;
    label_counter = 0;
    for (i = 0; i < program_stmt_count; i++)
        generate_tac_stmt(program_stmts[i]);
}

int is_number_str(const char *s) {
    int i = 0, dots = 0;
    if (!s || !s[0])
        return 0;
    if (s[0] == '-')
        i = 1;
    for (; s[i]; i++) {
        if (s[i] == '.') {
            dots++;
            if (dots > 1)
                return 0;
            continue;
        }
        if (!isdigit((unsigned char)s[i]))
            return 0;
    }
    return 1;
}

void optimize_tac(void) {
    int i, j, used;
    for (i = 0; i < tac_count; i++) {
        if ((strcmp(tac_list[i].op, "+") == 0 || strcmp(tac_list[i].op, "-") == 0 ||
             strcmp(tac_list[i].op, "*") == 0 || strcmp(tac_list[i].op, "/") == 0) &&
            is_number_str(tac_list[i].arg1) && is_number_str(tac_list[i].arg2)) {
            float a = (float)atof(tac_list[i].arg1);
            float b = (float)atof(tac_list[i].arg2);
            float r = 0;
            if (strcmp(tac_list[i].op, "+") == 0)
                r = a + b;
            if (strcmp(tac_list[i].op, "-") == 0)
                r = a - b;
            if (strcmp(tac_list[i].op, "*") == 0)
                r = a * b;
            if (strcmp(tac_list[i].op, "/") == 0)
                r = (b == 0 ? 0 : a / b);
            sprintf(tac_list[i].arg1, "%g", r);
            strcpy(tac_list[i].op, "=");
            strcpy(tac_list[i].arg2, "");
        }
    }

    for (i = 0; i < tac_count; i++) {
        if (tac_list[i].result[0] != 't')
            continue;
        used = 0;
        for (j = i + 1; j < tac_count; j++) {
            if (strcmp(tac_list[i].result, tac_list[j].arg1) == 0 ||
                strcmp(tac_list[i].result, tac_list[j].arg2) == 0) {
                used = 1;
                break;
            }
        }
        if (!used)
            tac_list[i].is_dead = 1;
    }
}

void print_tac(const char *title, int optimized) {
    int i;
    printf("\n%s:\n", title);
    for (i = 0; i < tac_count; i++) {
        if (optimized && tac_list[i].is_dead)
            continue;
        if (strcmp(tac_list[i].op, "label") == 0)
            printf("%s:\n", tac_list[i].result);
        else if (strcmp(tac_list[i].result, "ifFalse") == 0)
            printf("ifFalse %s goto %s\n", tac_list[i].arg1, tac_list[i].arg2);
        else if (strcmp(tac_list[i].result, "goto") == 0)
            printf("goto %s\n", tac_list[i].arg1);
        else if (strcmp(tac_list[i].result, "print") == 0)
            printf("print %s\n", tac_list[i].arg1);
        else if (strcmp(tac_list[i].result, "input") == 0)
            printf("input %s\n", tac_list[i].arg1);
        else if (strcmp(tac_list[i].result, "break") == 0)
            printf("break\n");
        else if (strcmp(tac_list[i].result, "continue") == 0)
            printf("continue\n");
        else if (strcmp(tac_list[i].op, "=") == 0)
            printf("%s = %s\n", tac_list[i].result, tac_list[i].arg1);
        else
            printf("%s = %s %s %s\n",
                   tac_list[i].result, tac_list[i].arg1,
                   tac_list[i].op, tac_list[i].arg2);
    }
}

void yyerror(const char *s) {
    syntax_error_count++;
    fprintf(stderr,
            "\nArre Bhai Bhai Bhai !!!\n"
            "> kya kar rha hai tu??... Unexpected token / parse error: %s\n",
            s);
}

char *strip_quotes(char *in) {
    static char buf[256];
    size_t len;
    if (!in) {
        buf[0] = '\0';
        return buf;
    }
    len = strlen(in);
    if (len >= 2 &&
        ((in[0] == '"' && in[len - 1] == '"') ||
         (in[0] == '\'' && in[len - 1] == '\''))) {
        size_t copy_len = len - 2;
        if (copy_len >= sizeof(buf))
            copy_len = sizeof(buf) - 1;
        memcpy(buf, in + 1, copy_len);
        buf[copy_len] = '\0';
        return buf;
    }
    strncpy(buf, in, sizeof(buf) - 1);
    buf[sizeof(buf) - 1] = '\0';
    return buf;
}

void reset_compiler_state(void) {
    lexer_begin_initial();
    sym_count = 0;
    scope_level = 0;
    semantic_error_count = 0;
    lexical_error_count = 0;
    syntax_error_count = 0;
    program_stmt_count = 0;
    tac_count = 0;
    temp_counter = 0;
    label_counter = 0;
    phase_lex_ok = 1;
    phase_syntax_ok = 1;
    yylineno = 1;
}

char *read_file_text(const char *path) {
    FILE *fp;
    long len;
    char *buf;
    fp = fopen(path, "rb");
    if (!fp)
        return NULL;
    fseek(fp, 0, SEEK_END);
    len = ftell(fp);
    fseek(fp, 0, SEEK_SET);
    buf = (char *)malloc((size_t)len + 1);
    if (!buf) {
        fclose(fp);
        return NULL;
    }
    if (fread(buf, 1, (size_t)len, fp) != (size_t)len) {
        fclose(fp);
        free(buf);
        return NULL;
    }
    buf[len] = '\0';
    fclose(fp);
    return buf;
}

void run_compiler_from_text(const char *src, int show_tokens_only) {
    YY_BUFFER_STATE b;
    reset_compiler_state();
    token_debug_mode = show_tokens_only;
    b = yy_scan_string(src);

    if (show_tokens_only) {
        while (yylex() != 0) {}
        yy_delete_buffer(b);
        return;
    }

    yyparse();
    yy_delete_buffer(b);
    printf("\n============================\n");
    printf("\n...Assalam o Alaikum Bhai...\n");
    printf("\n============================\n");
    if (lexical_error_count == 0)
        printf("\n=> Lexical Analysis Successful\n");
    else
        phase_lex_ok = 0;

    if (syntax_error_count == 0)
        printf("=> Syntax Analysis Successful\n");
    else
        phase_syntax_ok = 0;

    if (!phase_lex_ok || !phase_syntax_ok) {
        printf("\n=> Arry Bhaiiiiii Compilation Failed\n");
        return;
    }
    printf("\n____________________________\n");
    /* Parse-time semantic checks (e.g. infer_expr_type in declarations) */
    if (semantic_error_count != 0) {
        printf("\n=> Arry Bhaiiiiii Compilation Failed\n");
        return;
    }

    execute_program();

    /* Interpreter may report semantic errors (undeclared use, break outside loop, etc.) */
    if (semantic_error_count != 0) {
        printf("\n=> Arry Bhaiiiiii Compilation Failed\n");
        return;
    }
    printf("\n____________________________\n");


    printf("\n\n\n=> Semantic Analysis Successful\n");

    display_symbol_table();
    generate_tac_program();
    print_tac("Three Address Code (TAC)", 0);
    optimize_tac();
    print_tac("Optimized Code", 1);
    printf("\n=============================================\n");
    printf("\n=> Mubarak ho Bhai.....Compilation Successful\n");
    printf("\n=> Allah Hafiz Bhai...\n");
    printf("\n=============================================\n");
}

void interactive_mode(void) {
    char line[512];
    size_t total = 0;
    size_t cap = 8192;
    char *buf = (char *)malloc(cap);
    if (!buf)
        return;
    buf[0] = '\0';
    printf("Interactive BhaiLang mode. Must include hi bhai ... bye bhai in buffer.\n");
    printf("Enter basKarBhai on its own line to compile and run.\n");
    while (1) {
        printf(">> ");
        if (!fgets(line, sizeof(line), stdin))
            break;
        if (strncmp(line, "basKarBhai", 10) == 0)
            break;
        if (total + strlen(line) + 2 >= cap) {
            cap *= 2;
            buf = (char *)realloc(buf, cap);
            if (!buf)
                return;
        }
        strcat(buf, line);
        total += strlen(line);
    }
    run_compiler_from_text(buf, 0);
    free(buf);
}

int main(int argc, char **argv) {
    char *src;
    if (argc == 1) {
        interactive_mode();
        return 0;
    }

    if (argc >= 2) {
        src = read_file_text(argv[1]);
        if (!src) {
            fprintf(stderr, "Error: Cannot open source file '%s'\n", argv[1]);
            return 1;
        }
        if (argc == 3 && strcmp(argv[2], "--tokens") == 0)
            run_compiler_from_text(src, 1);
        else
            run_compiler_from_text(src, 0);
        free(src);
        return 0;
    }
    return 0;
}
