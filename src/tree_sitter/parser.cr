module TreeSitter
  struct Language
    getter name : String
    @raw : LibTreeSitter::TSLanguage*

    def initialize(@name : String, @raw : LibTreeSitter::TSLanguage*)
      raise Error.new("Null TSLanguage pointer for #{@name}") if @raw.null?
    end

    def to_unsafe : LibTreeSitter::TSLanguage*
      @raw
    end

    def self.crystal : Language
      new("crystal", LibTreeSitter.language_crystal)
    end

    def self.json : Language
      new("json", LibTreeSitter.language_json)
    end

    def self.glsl : Language
      new("glsl", LibTreeSitter.language_glsl)
    end

    def self.markdown : Language
      new("markdown", LibTreeSitter.language_markdown)
    end

    def self.markdown_inline : Language
      new("markdown_inline", LibTreeSitter.language_markdown_inline)
    end

    def self.yaml : Language
      new("yaml", LibTreeSitter.language_yaml)
    end

    def self.xml : Language
      new("xml", LibTreeSitter.language_xml)
    end

    def self.bash : Language
      new("bash", LibTreeSitter.language_bash)
    end

    def self.libgdx_atlas : Language
      new("libgdx_atlas", LibTreeSitter.language_libgdx_atlas)
    end
  end

  class Parser
    @raw : LibTreeSitter::TSParser*
    getter language : Language?

    def initialize(language : Language? = nil)
      @raw = LibTreeSitter.parser_new
      raise Error.new("Failed to allocate TSParser") if @raw.null?
      self.language = language if language
    end

    def finalize
      LibTreeSitter.parser_delete(@raw) unless @raw.null?
      @raw = Pointer(LibTreeSitter::TSParser).null
    end

    def language=(language : Language) : Language
      unless LibTreeSitter.parser_set_language(@raw, language.to_unsafe)
        raise Error.new("Tree-sitter failed to set language #{language.name} (ABI version mismatch?)")
      end
      @language = language
    end

    def reset : Nil
      LibTreeSitter.parser_reset(@raw)
    end

    def parse(source : String, old_tree : Tree? = nil) : Tree
      raise Error.new("Parser language is not set") unless @language
      old_ptr = old_tree ? old_tree.to_unsafe : Pointer(LibTreeSitter::TSTree).null
      raw = LibTreeSitter.parser_parse_string(@raw, old_ptr, source.to_unsafe, source.bytesize.to_u32)
      raise Error.new("Tree-sitter parse returned null") if raw.null?
      Tree.new(raw)
    end
  end
end
