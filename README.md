# tree-sitter.cr

Crystal bindings to [tree-sitter](https://tree-sitter.github.io/) with built-in grammars (Crystal, JSON, GLSL, Markdown, YAML, XML, Bash, libGDX/Spine Texture Atlas) and Zed-style highlight queries. Garnet's code editor uses it for syntax highlighting.

```crystal
require "tree-sitter"

registry = TreeSitter::LanguageRegistry.default
crystal = registry.for_path("greeter.cr")
if crystal
  tree = TreeSitter::Parser.new(crystal.language).parse(source)
  spans = TreeSitter::Highlighter.new(crystal).highlight_range(tree, source, 0, source.bytesize)
end
```

When highlighting an entire snippet, the highlighter walks the capture
boundaries in byte order and compares only active captures. Nested highlights
and injected languages use the same precedence rules as a visible editor range.

## Installation

Add the shard:

```yaml
dependencies:
  tree-sitter:
    github: garnet-engine/tree-sitter.cr
    branch: main
```

The tree-sitter runtime library (0.25 or newer, for grammar ABI 15) must be installed, and the vendored grammars are compiled into a static archive by `make -C native`, which `shards install` runs as a postinstall step for dependents.

- **macOS:** `brew install tree-sitter`.
- **Linux:** install the distribution's tree-sitter development package (for example `libtree-sitter-dev`), or build tree-sitter from source when the packaged version is older than 0.25.
- **Windows (x64, MSVC):** install the runtime with [vcpkg](https://vcpkg.io): `vcpkg install tree-sitter --triplet x64-windows` (a static `tree-sitter.lib`), and add `<vcpkg>\installed\x64-windows\lib` to `CRYSTAL_LIBRARY_PATH`. The grammars are built with `cl` and `lib`, so run `shards install` (or `make -C native`) from a Developer Command Prompt with GNU make on `PATH` (for example `choco install make`).

## Development

```sh
shards install
make -C native
crystal spec
```

## Contributing

Fork the repository, create a branch, run `crystal tool format` and `crystal spec`, and open a pull request.

## License

MIT for the Crystal bindings. Each vendored grammar under `native/vendor` keeps its upstream license.
