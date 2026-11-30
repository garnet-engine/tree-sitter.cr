module TreeSitter
  class Tree
    @raw : LibTreeSitter::TSTree*

    def initialize(@raw : LibTreeSitter::TSTree*)
      raise Error.new("Null tree pointer") if @raw.null?
    end

    def finalize
      LibTreeSitter.tree_delete(@raw) unless @raw.null?
      @raw = Pointer(LibTreeSitter::TSTree).null
    end

    def to_unsafe : LibTreeSitter::TSTree*
      @raw
    end

    def root_node : Node
      Node.new(self, LibTreeSitter.tree_root_node(@raw))
    end

    def copy : Tree
      Tree.new(LibTreeSitter.tree_copy(@raw))
    end

    def edit(input_edit : InputEdit) : Nil
      raw_edit = input_edit.to_unsafe
      LibTreeSitter.tree_edit(@raw, pointerof(raw_edit))
    end
  end
end
