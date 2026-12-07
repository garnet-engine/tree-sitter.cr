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
	vendor/bash/parser.o vendor/bash/scanner.o \
	vendor/libgdx_atlas/parser.o

ifeq ($(OS),Windows_NT)
# Crystal on Windows links with MSVC's link.exe and the dynamic CRT, so build
# with cl.exe (from a Developer Command Prompt or vcvars). Options use the
# dash form so MSYS make does not rewrite them as paths. Each grammar's own
# directory is on the include path, as in the rules below.
WIN_OBJECTS = $(OBJECTS:.o=.obj)

all: garnet_tree_sitter_grammars.lib

garnet_tree_sitter_grammars.lib: $(WIN_OBJECTS)
	lib -nologo -OUT:$@ $^

%.obj: %.c
	cl -nologo -O2 -MD -std:c11 -utf-8 -W1 -I$(dir $<) -c $< -Fo$@

clean:
	rm -f $(WIN_OBJECTS) garnet_tree_sitter_grammars.lib
else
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

vendor/libgdx_atlas/%.o: vendor/libgdx_atlas/%.c
	$(CC) $(CFLAGS) -Ivendor/libgdx_atlas -c $< -o $@

clean:
	rm -f $(OBJECTS) libgarnet_tree_sitter_grammars.a
endif

.PHONY: all clean
