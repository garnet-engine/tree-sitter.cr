CC ?= cc
CFLAGS ?= -O2 -fPIC -std=c11 -Wno-unused-parameter -Wno-unused-but-set-variable -Wno-sign-compare
AR ?= ar

OBJECTS = \
	vendor/crystal/parser.o vendor/crystal/scanner.o \
	vendor/json/parser.o \
	vendor/glsl/parser.o \
	vendor/markdown/parser.o vendor/markdown/scanner.o \
	vendor/markdown_inline/parser.o vendor/markdown_inline/scanner.o \
	vendor/yaml/parser.o vendor/yaml/scanner.o \
	vendor/xml/xml/src/parser.o vendor/xml/xml/src/scanner.o \
	vendor/bash/parser.o vendor/bash/scanner.o

all: libgarnet_tree_sitter_grammars.a

libgarnet_tree_sitter_grammars.a: $(OBJECTS)
	$(AR) rcs $@ $^

vendor/crystal/%.o: vendor/crystal/%.c
	$(CC) $(CFLAGS) -Ivendor/crystal -c $< -o $@

vendor/json/%.o: vendor/json/%.c
	$(CC) $(CFLAGS) -Ivendor/json -c $< -o $@

vendor/glsl/%.o: vendor/glsl/%.c
	$(CC) $(CFLAGS) -Ivendor/glsl -c $< -o $@

vendor/markdown/%.o: vendor/markdown/%.c
	$(CC) $(CFLAGS) -Ivendor/markdown -c $< -o $@

vendor/markdown_inline/%.o: vendor/markdown_inline/%.c
	$(CC) $(CFLAGS) -Ivendor/markdown_inline -c $< -o $@

vendor/yaml/%.o: vendor/yaml/%.c
	$(CC) $(CFLAGS) -Ivendor/yaml -c $< -o $@

vendor/xml/xml/src/%.o: vendor/xml/xml/src/%.c
	$(CC) $(CFLAGS) -Ivendor/xml/xml/src -c $< -o $@

vendor/bash/%.o: vendor/bash/%.c
	$(CC) $(CFLAGS) -Ivendor/bash -c $< -o $@

clean:
	rm -f $(OBJECTS) libgarnet_tree_sitter_grammars.a

.PHONY: all clean
