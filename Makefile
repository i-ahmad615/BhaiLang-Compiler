CC = gcc
LEX = flex
YACC = bison
CFLAGS = -Wall -Wextra -std=c11 -D_DEFAULT_SOURCE
TARGET = bhaic

all: $(TARGET)

$(TARGET): parser.tab.c lex.yy.c
	$(CC) $(CFLAGS) parser.tab.c lex.yy.c -lfl -o $(TARGET)

parser.tab.c parser.tab.h: parser.y
	$(YACC) -d parser.y

lex.yy.c: lexer.l parser.tab.h
	$(LEX) lexer.l

clean:
	rm -f $(TARGET) parser.tab.c parser.tab.h lex.yy.c

# Strip Windows CRLF if present (bash on Linux rejects \r in scripts)
test:
	sed -i 's/\r$$//' tests/run_tests.sh
	bash tests/run_tests.sh

.PHONY: all clean test
