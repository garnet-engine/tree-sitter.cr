require "spec"
require "../src/tree-sitter"

describe TreeSitter do
  it "parses Crystal code and produces Zed-style highlight spans" do
    source = <<-CR
      # Greeting helper
      class Greeter
        getter name : String

        def initialize(@name = "world")
        end

        def greet(count : Int32) : String
          "Hello, \#{@name}!" * count
        end
      end
    CR

    registry = TreeSitter::LanguageRegistry.default
    crystal = registry.for_path("greeter.cr").not_nil!
    crystal.id.should eq("crystal")

    parser = TreeSitter::Parser.new(crystal.language)
    tree = parser.parse(source)
    tree.root_node.has_error?.should be_false

    highlighter = TreeSitter::Highlighter.new(crystal)
    spans = highlighter.highlight_range(tree, source, 0, source.bytesize)
    spans.should_not be_empty

    token_map = spans.to_h { |s| {source.byte_slice(s.start_byte, s.end_byte - s.start_byte), s.capture} }
    token_map["class"].should eq("keyword")
    token_map["def"].should eq("keyword")
    token_map["end"].should eq("keyword")
    token_map["getter"].should eq("keyword")
    token_map["Greeter"].should eq("type")
    token_map["String"].should eq("type")
    token_map["Int32"].should eq("type")
    token_map["greet"].should eq("function")
    token_map["@name"].should eq("property")
    token_map["# Greeting helper"].should eq("comment.doc")
  end

  it "supports incremental tree edits and re-parsing" do
    source = "def foo\n  1 + 2\nend\n"
    parser = TreeSitter::Parser.new(TreeSitter::Language.crystal)
    tree = parser.parse(source)
    tree.root_node.has_error?.should be_false

    # Replace "foo" (bytes 4...7) with "bar_baz"
    updated = "def bar_baz\n  1 + 2\nend\n"
    edit = TreeSitter::InputEdit.new(
      start_byte: 4,
      old_end_byte: 7,
      new_end_byte: 11,
      start_point: TreeSitter::Point.new(0, 4),
      old_end_point: TreeSitter::Point.new(0, 7),
      new_end_point: TreeSitter::Point.new(0, 11)
    )
    tree.edit(edit)
    new_tree = parser.parse(updated, tree)
    new_tree.root_node.has_error?.should be_false

    highlighter = TreeSitter::Highlighter.new(TreeSitter::LanguageRegistry.default["crystal"])
    spans = highlighter.highlight_range(new_tree, updated, 0, updated.bytesize)
    fn_span = spans.find { |s| updated.byte_slice(s.start_byte, s.end_byte - s.start_byte) == "bar_baz" }
    fn_span.not_nil!.capture.should eq("function")
  end

  it "highlights JSON files with built-in JSON grammar" do
    source = %({"version": 1, "active": true, "name": "baloa"})
    json_lang = TreeSitter::LanguageRegistry.default.for_path("scene.json").not_nil!
    parser = TreeSitter::Parser.new(json_lang.language)
    tree = parser.parse(source)
    tree.root_node.has_error?.should be_false

    highlighter = TreeSitter::Highlighter.new(json_lang)
    spans = highlighter.highlight_range(tree, source, 0, source.bytesize)
    spans.any? { |s| s.capture == "property" }.should be_true
    spans.any? { |s| s.capture == "string" }.should be_true
    spans.any? { |s| s.capture == "number" }.should be_true
    spans.any? { |s| s.capture == "constant.builtin" }.should be_true
  end

  it "restores enclosing highlights and keeps precedence when capture edges coincide" do
    source = %({"port": [1, 2], "sea": "藍"})
    definition = TreeSitter::LanguageDefinition.new("nested", "Test", [".json"], TreeSitter::Language.json, <<-SCM)
      (object) @object
      (pair) @pair
      (array) @array
      (number) @number
      (string) @string
      (pair key: (string) @key)
      SCM
    tree = TreeSitter::Parser.new(definition.language).parse(source)
    highlighter = TreeSitter::Highlighter.new(definition)
    spans = highlighter.highlight_range(tree, source, 0, source.bytesize)
    spans.map { |s| {source.byte_slice(s.start_byte, s.end_byte - s.start_byte), s.capture} }.should eq([
      {"{", "object"}, {"\"port\"", "key"}, {": ", "pair"}, {"[", "array"}, {"1", "number"},
      {", ", "array"}, {"2", "number"}, {"]", "array"}, {", ", "object"}, {"\"sea\"", "key"},
      {": ", "pair"}, {"\"藍\"", "string"}, {"}", "object"},
    ])
    highlighter.highlight_range(tree, source, 1, 7).should eq([TreeSitter::HighlightSpan.new(1, 7, "key")])
  end

  it "coalesces adjacent equal captures and preserves gaps across a long single-line sample" do
    source = "[" + Array.new(1200, "[1, 2]").join(", ") + "]"
    definition = TreeSitter::LanguageRegistry.default["json"]
    tree = TreeSitter::Parser.new(definition.language).parse(source)
    spans = TreeSitter::Highlighter.new(definition).highlight_range(tree, source, 0, source.bytesize)
    spans.count { |span| span.capture == "number" }.should eq(2400)
    spans.first.should eq(TreeSitter::HighlightSpan.new(0, 2, "punctuation.bracket"))
    spans.last.should eq(TreeSitter::HighlightSpan.new(source.bytesize - 2, source.bytesize, "punctuation.bracket"))
    spans.join { |s| source.byte_slice(s.start_byte, s.end_byte - s.start_byte) }.should eq(source.delete(" "))
  end

  it "highlights GLSL shaders with types, functions, qualifiers, and gl_* builtins" do
    source = <<-GLSL
      // Water depth helper
      uniform float uTime;
      float waterDepth(vec2 p) {
        vec3 col = mix(vec3(0.0), vec3(1.0), smoothstep(0.0, 1.0, p.x));
        return gl_FragCoord.y + col.r * MAX_DEPTH;
      }
    GLSL
    glsl = TreeSitter::LanguageRegistry.default.for_path("water.glsl").not_nil!
    glsl.id.should eq("glsl")
    tree = TreeSitter::Parser.new(glsl.language).parse(source)
    tree.root_node.has_error?.should be_false

    spans = TreeSitter::Highlighter.new(glsl).highlight_range(tree, source, 0, source.bytesize)
    by_tok = spans.to_h { |s| {source.byte_slice(s.start_byte, s.end_byte - s.start_byte), s.capture} }
    by_tok["uniform"].should eq("keyword")
    by_tok["return"].should eq("keyword")
    by_tok["float"].should eq("type")
    by_tok["vec2"].should eq("type")
    by_tok["vec3"].should eq("type")
    by_tok["waterDepth"].should eq("function")
    by_tok["smoothstep"].should eq("function")
    by_tok["gl_FragCoord"].should eq("variable.special")
    by_tok["MAX_DEPTH"].should eq("constant")
    by_tok["// Water depth helper"].should eq("comment")
  end

  it "highlights Markdown with inline formatting and fenced Crystal code injections" do
    source = <<-MD
      # Tideweave Guide

      Uses **Spine 4.2** and *soft* `water.glsl` shaders — see [docs](https://garnet.dev).

      ```crystal
      class Cove
        def tide : Float32
          1.0_f32
        end
      end
      ```
    MD
    md = TreeSitter::LanguageRegistry.default.for_path("DESIGN.md").not_nil!
    md.id.should eq("markdown")
    tree = TreeSitter::Parser.new(md.language).parse(source)
    spans = TreeSitter::Highlighter.new(md).highlight_range(tree, source, 0, source.bytesize)

    spans.any? { |s| s.capture == "text.title" }.should be_true
    spans.any? { |s| s.capture == "text.strong" }.should be_true
    spans.any? { |s| s.capture == "text.emphasis" }.should be_true
    spans.any? { |s| s.capture == "text.literal" }.should be_true
    spans.any? { |s| s.capture == "text.uri" }.should be_true
    # Injected Crystal fenced code block highlights!
    spans.any? { |s| s.capture == "keyword" && source.byte_slice(s.start_byte, s.end_byte - s.start_byte) == "class" }.should be_true
    spans.any? { |s| s.capture == "type" && source.byte_slice(s.start_byte, s.end_byte - s.start_byte) == "Cove" }.should be_true
  end

  it "highlights YAML, XML/SVG/Plist, and Bash build scripts" do
    reg = TreeSitter::LanguageRegistry.default

    yaml_src = "name: garnet\nversion: 0.1.0\nenabled: true\n"
    yaml = reg.for_path("shard.yml").not_nil!
    ytree = TreeSitter::Parser.new(yaml.language).parse(yaml_src)
    yspans = TreeSitter::Highlighter.new(yaml).highlight_range(ytree, yaml_src, 0, yaml_src.bytesize)
    yspans.any? { |s| s.capture == "property" }.should be_true
    yspans.any? { |s| s.capture == "boolean" }.should be_true

    svg_src = %(<svg width="64" height="64"><path d="M0 0 L10 10" /></svg>)
    xml = reg.for_path("icon.svg").not_nil!
    reg.for_path("Info.plist").not_nil!.id.should eq("xml")
    xtree = TreeSitter::Parser.new(xml.language).parse(svg_src)
    xspans = TreeSitter::Highlighter.new(xml).highlight_range(xtree, svg_src, 0, svg_src.bytesize)
    xspans.any? { |s| s.capture == "tag" }.should be_true
    xspans.any? { |s| s.capture == "property" }.should be_true
    xspans.any? { |s| s.capture == "string" }.should be_true

    sh_src = "#!/bin/bash\nif [ -f \"$1\" ]; then echo \"ok\"; fi\n"
    bash = reg.for_path("engine/examples/tideweave/build").not_nil!
    bash.id.should eq("bash")
    btree = TreeSitter::Parser.new(bash.language).parse(sh_src)
    bspans = TreeSitter::Highlighter.new(bash).highlight_range(btree, sh_src, 0, sh_src.bytesize)
    bspans.any? { |s| s.capture == "keyword" }.should be_true
    bspans.any? { |s| s.capture == "function" }.should be_true
    bspans.any? { |s| s.capture == "comment" }.should be_true
  end

  it "highlights libGDX and Spine texture atlas files" do
    atlas_src = <<-ATLAS

      koa.png
      size: 72, 72
      format: RGBA8888
      filter: Nearest, Nearest
      repeat: none
      pma: false
      body
        rotate: false
        xy: 0, 0
        size: 72, 72
        index: -1
    ATLAS

    atlas = TreeSitter::LanguageRegistry.default.for_path("assets/spine/koa.atlas").not_nil!
    atlas.id.should eq("libgdx_atlas")
    atlas.display_name.should eq("Texture Atlas")

    tree = TreeSitter::Parser.new(atlas.language).parse(atlas_src)
    tree.root_node.has_error?.should be_false

    spans = TreeSitter::Highlighter.new(atlas).highlight_range(tree, atlas_src, 0, atlas_src.bytesize)
    by_tok = spans.to_h { |span| {atlas_src.byte_slice(span.start_byte, span.end_byte - span.start_byte), span.capture} }
    by_tok["koa.png"].should eq("string.special")
    by_tok["body"].should eq("function")
    by_tok["format"].should eq("property")
    by_tok["RGBA8888"].should eq("type")
    by_tok["Nearest"].should eq("type")
    by_tok["none"].should eq("constant.builtin")
    by_tok["false"].should eq("boolean")
    by_tok["-1"].should eq("number")
  end
end
