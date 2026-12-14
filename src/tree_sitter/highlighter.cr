module TreeSitter
  record HighlightSpan, start_byte : Int32, end_byte : Int32, capture : String

  class LanguageDefinition
    getter id : String
    getter display_name : String
    getter extensions : Array(String)
    getter filenames : Array(String)
    getter aliases : Array(String)
    getter language : Language
    getter highlights_query : Query

    def initialize(@id : String, @display_name : String, @extensions : Array(String),
                   @language : Language, highlights_scm : String,
                   *, @filenames : Array(String) = [] of String,
                   @aliases : Array(String) = [] of String)
      @highlights_query = Query.new(@language, highlights_scm)
    end
  end

  module BuiltinQueries
    CRYSTAL_HIGHLIGHTS         = {{ read_file("#{__DIR__}/../../queries/crystal/highlights.scm") }}
    JSON_HIGHLIGHTS            = {{ read_file("#{__DIR__}/../../queries/json/highlights.scm") }}
    GLSL_HIGHLIGHTS            = {{ read_file("#{__DIR__}/../../queries/glsl/highlights.scm") }}
    MARKDOWN_HIGHLIGHTS        = {{ read_file("#{__DIR__}/../../queries/markdown/highlights.scm") }}
    MARKDOWN_INLINE_HIGHLIGHTS = {{ read_file("#{__DIR__}/../../queries/markdown_inline/highlights.scm") }}
    YAML_HIGHLIGHTS            = {{ read_file("#{__DIR__}/../../queries/yaml/highlights.scm") }}
    XML_HIGHLIGHTS             = {{ read_file("#{__DIR__}/../../queries/xml/highlights.scm") }}
    BASH_HIGHLIGHTS            = {{ read_file("#{__DIR__}/../../queries/bash/highlights.scm") }}
    LIBGDX_ATLAS_HIGHLIGHTS    = {{ read_file("#{__DIR__}/../../queries/libgdx_atlas/highlights.scm") }}
  end

  # Registry of tree-sitter language definitions (grammar + Zed-style `highlights.scm`).
  # Ships with Crystal, JSON, GLSL, Markdown (block + inline), YAML, XML/SVG/Plist,
  # and Bash built in; additional grammars can be registered at runtime.
  class LanguageRegistry
    @by_id = {} of String => LanguageDefinition
    @by_ext = {} of String => LanguageDefinition
    @by_name = {} of String => LanguageDefinition

    def initialize
      register(LanguageDefinition.new(
        id: "crystal",
        display_name: "Crystal",
        extensions: [".cr", ".ecr"],
        aliases: ["cr"],
        language: Language.crystal,
        highlights_scm: BuiltinQueries::CRYSTAL_HIGHLIGHTS
      ))
      register(LanguageDefinition.new(
        id: "json",
        display_name: "JSON",
        extensions: [".json", ".gltf"],
        aliases: ["jsonc"],
        language: Language.json,
        highlights_scm: BuiltinQueries::JSON_HIGHLIGHTS
      ))
      register(LanguageDefinition.new(
        id: "glsl",
        display_name: "GLSL",
        extensions: [".glsl", ".vert", ".frag", ".comp", ".geom", ".tesc", ".tese"],
        aliases: ["vert", "frag", "shader"],
        language: Language.glsl,
        highlights_scm: BuiltinQueries::GLSL_HIGHLIGHTS
      ))
      register(LanguageDefinition.new(
        id: "markdown",
        display_name: "Markdown",
        extensions: [".md", ".markdown"],
        aliases: ["md"],
        language: Language.markdown,
        highlights_scm: BuiltinQueries::MARKDOWN_HIGHLIGHTS
      ))
      register(LanguageDefinition.new(
        id: "markdown_inline",
        display_name: "Markdown Inline",
        extensions: [] of String,
        language: Language.markdown_inline,
        highlights_scm: BuiltinQueries::MARKDOWN_INLINE_HIGHLIGHTS
      ))
      register(LanguageDefinition.new(
        id: "yaml",
        display_name: "YAML",
        extensions: [".yml", ".yaml"],
        filenames: ["shard.lock"],
        aliases: ["yml"],
        language: Language.yaml,
        highlights_scm: BuiltinQueries::YAML_HIGHLIGHTS
      ))
      register(LanguageDefinition.new(
        id: "xml",
        display_name: "XML / SVG",
        extensions: [".xml", ".svg", ".plist"],
        aliases: ["svg", "plist"],
        language: Language.xml,
        highlights_scm: BuiltinQueries::XML_HIGHLIGHTS
      ))
      register(LanguageDefinition.new(
        id: "bash",
        display_name: "Shell",
        extensions: [".sh", ".bash", ".zsh"],
        filenames: ["build", "build-web", "build-ios", "build-desktop"],
        aliases: ["sh", "shell", "zsh"],
        language: Language.bash,
        highlights_scm: BuiltinQueries::BASH_HIGHLIGHTS
      ))
      register(LanguageDefinition.new(
        id: "libgdx_atlas",
        display_name: "Texture Atlas",
        extensions: [".atlas", ".pack"],
        aliases: ["atlas", "spine_atlas", "texture_atlas"],
        language: Language.libgdx_atlas,
        highlights_scm: BuiltinQueries::LIBGDX_ATLAS_HIGHLIGHTS
      ))
    end

    def register(definition : LanguageDefinition) : Nil
      @by_id[definition.id] = definition
      definition.aliases.each do |al|
        @by_id[al.downcase] = definition
      end
      definition.extensions.each do |ext|
        @by_ext[ext.downcase] = definition
      end
      definition.filenames.each do |name|
        @by_name[name.downcase] = definition
      end
    end

    def [](id : String) : LanguageDefinition
      @by_id[id.downcase]
    end

    def []?(id : String) : LanguageDefinition?
      @by_id[id.downcase]?
    end

    def for_path(path : String) : LanguageDefinition?
      base = File.basename(path).downcase
      if by_name = @by_name[base]?
        return by_name
      end
      ext = File.extname(base)
      return nil if ext.empty?
      @by_ext[ext]?
    end

    def languages : Array(LanguageDefinition)
      @by_id.values.uniq
    end

    def self.default : LanguageRegistry
      @@default ||= new
    end
  end

  # Zed-style tree-sitter syntax highlighter.
  # Evaluates `highlights.scm` over a byte range, performs Markdown inline and
  # fenced code block language injections, and resolves overlapping captures
  # into clean non-overlapping `HighlightSpan`s.
  class Highlighter
    private record RawCapture, start_byte : Int32, end_byte : Int32, capture : String, pattern : Int32, order : Int32

    getter definition : LanguageDefinition
    @cursor = QueryCursor.new
    @registry : LanguageRegistry
    @inline_parser : Parser?
    @inline_highlighter : Highlighter?
    @sub_parsers = {} of String => Parser
    @sub_highlighters = {} of String => Highlighter

    def initialize(@definition : LanguageDefinition, @registry : LanguageRegistry = LanguageRegistry.default,
                   *, enable_injections : Bool = true)
      if enable_injections && @definition.id == "markdown"
        if inline_def = @registry["markdown_inline"]?
          @inline_parser = Parser.new(inline_def.language)
          @inline_highlighter = Highlighter.new(inline_def, @registry, enable_injections: false)
        end
      end
    end

    def highlight_range(tree : Tree, source : String, start_byte : Int32, end_byte : Int32) : Array(HighlightSpan)
      return [] of HighlightSpan if end_byte <= start_byte || source.empty?
      clamped_start = start_byte.clamp(0, source.bytesize)
      clamped_end = end_byte.clamp(clamped_start, source.bytesize)
      return [] of HighlightSpan if clamped_end <= clamped_start

      raw = [] of RawCapture
      order = 0
      @cursor.set_byte_range(clamped_start, clamped_end)
      @cursor.exec(@definition.highlights_query, tree.root_node, source) do |match|
        match.captures.each do |cap|
          sb = cap.node.start_byte
          eb = cap.node.end_byte
          next if eb <= clamped_start || sb >= clamped_end || eb <= sb
          raw << RawCapture.new(
            {sb, clamped_start}.max,
            {eb, clamped_end}.min,
            cap.name,
            match.pattern_index,
            order
          )
          order += 1
        end
      end

      if @definition.id == "markdown" && @inline_parser && @inline_highlighter
        order = collect_markdown_injections(tree.root_node, source, clamped_start, clamped_end, raw, order)
      end

      return [] of HighlightSpan if raw.empty?
      resolve_overlaps(raw)
    end

    private def collect_markdown_injections(node : Node, source : String, range_start : Int32, range_end : Int32,
                                            raw : Array(RawCapture), order : Int32) : Int32
      return order if node.end_byte <= range_start || node.start_byte >= range_end
      t = node.type

      if t == "inline"
        sb = node.start_byte
        eb = node.end_byte
        if eb > sb && (ip = @inline_parser) && (ih = @inline_highlighter)
          slice = source.byte_slice(sb, eb - sb)
          sub_tree = ip.parse(slice)
          sub_spans = ih.highlight_range(sub_tree, slice, {range_start - sb, 0}.max, {range_end - sb, slice.bytesize}.min)
          sub_spans.each do |sp|
            abs_s = sb + sp.start_byte
            abs_e = sb + sp.end_byte
            next if abs_e <= range_start || abs_s >= range_end || abs_e <= abs_s
            raw << RawCapture.new({abs_s, range_start}.max, {abs_e, range_end}.min, sp.capture, 1000, order)
            order += 1
          end
        end
        return order
      elsif t == "fenced_code_block"
        lang_name : String? = nil
        content_node : Node? = nil
        node.each_named_child do |child|
          ct = child.type
          if ct == "info_string"
            lang_name = child.slice(source).strip.split(/\s+/).first?
          elsif ct == "code_fence_content"
            content_node = child
          end
        end
        if (ln = lang_name) && (cn = content_node) && (sub_def = @registry[ln]?) && sub_def.id != "markdown"
          sb = cn.start_byte
          eb = cn.end_byte
          if eb > sb
            sp = @sub_parsers[sub_def.id] ||= Parser.new(sub_def.language)
            sh = @sub_highlighters[sub_def.id] ||= Highlighter.new(sub_def, @registry, enable_injections: false)
            slice = source.byte_slice(sb, eb - sb)
            sub_tree = sp.parse(slice)
            sub_spans = sh.highlight_range(sub_tree, slice, {range_start - sb, 0}.max, {range_end - sb, slice.bytesize}.min)
            sub_spans.each do |sp_item|
              abs_s = sb + sp_item.start_byte
              abs_e = sb + sp_item.end_byte
              next if abs_e <= range_start || abs_s >= range_end || abs_e <= abs_s
              raw << RawCapture.new({abs_s, range_start}.max, {abs_e, range_end}.min, sp_item.capture, 1000, order)
              order += 1
            end
          end
        end
        return order
      end

      node.each_named_child do |child|
        order = collect_markdown_injections(child, source, range_start, range_end, raw, order)
      end
      order
    end

    private def resolve_overlaps(captures : Array(RawCapture)) : Array(HighlightSpan)
      points = Array(Int32).new(captures.size * 2)
      captures.each do |cap|
        points << cap.start_byte
        points << cap.end_byte
      end
      points.sort!
      points.uniq!

      # Sweep the byte boundaries. Only captures that overlap this segment
      # can win, even when an injected language adds captures out of order.
      captures.sort_by!(&.start_byte)
      active = [] of RawCapture
      cursor = 0
      result = [] of HighlightSpan
      (0...(points.size - 1)).each do |i|
        seg_start = points[i]
        seg_end = points[i + 1]
        active.reject! { |cap| cap.end_byte <= seg_start }
        while cursor < captures.size && captures[cursor].start_byte == seg_start
          active << captures[cursor]
          cursor += 1
        end

        best : RawCapture? = nil
        active.each do |cap|
          if current = best
            if better_capture?(cap, current)
              best = cap
            end
          else
            best = cap
          end
        end

        if chosen = best
          if !result.empty? && result.last.end_byte == seg_start && result.last.capture == chosen.capture
            prev = result.pop
            result << HighlightSpan.new(prev.start_byte, seg_end, prev.capture)
          else
            result << HighlightSpan.new(seg_start, seg_end, chosen.capture)
          end
        end
      end
      result
    end

    private def better_capture?(candidate : RawCapture, current : RawCapture) : Bool
      cand_len = candidate.end_byte - candidate.start_byte
      curr_len = current.end_byte - current.start_byte
      return candidate.pattern > current.pattern || (candidate.pattern == current.pattern && candidate.order > current.order) if cand_len == curr_len
      cand_len < curr_len
    end
  end
end
