CC     ?= clang
CFLAGS ?= -std=c99 -Wall -Wextra -Werror -O2
REFS   ?= ../references

SRC = container.c gamedb.c langdb.c rating.c shortlist.c
OBJ = $(SRC:.c=.o)

libfmcore.a: $(OBJ)
	ar rcs $@ $(OBJ)

%.o: %.c fmcore.h reader.h
	$(CC) $(CFLAGS) -c $< -o $@

tests/test_core: tests/test_core.c libfmcore.a
	$(CC) $(CFLAGS) $< libfmcore.a -lm -o $@

test: tests/test_core
	./tests/test_core $(REFS)

clean:
	rm -rf $(OBJ) libfmcore.a tests/test_core tests/test_core.dSYM

.PHONY: test clean
