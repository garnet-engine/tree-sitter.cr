module TreeSitter
  class Error < Exception
  end

  class QueryError < Error
    getter offset : Int32
    getter kind : LibTreeSitter::TSQueryError

    def initialize(@kind, @offset, message : String? = nil)
      super(message || "Tree-sitter query error (#{@kind}) at byte offset #{@offset}")
    end
  end

  struct Point
    getter row : Int32
    getter column : Int32

    def initialize(@row : Int32, @column : Int32)
    end

    def to_unsafe : LibTreeSitter::TSPoint
      LibTreeSitter::TSPoint.new(row: @row.to_u32, column: @column.to_u32)
    end

    def self.from_unsafe(raw : LibTreeSitter::TSPoint) : self
      new(raw.row.to_i32, raw.column.to_i32)
    end
  end

  struct InputEdit
    getter start_byte : Int32
    getter old_end_byte : Int32
    getter new_end_byte : Int32
    getter start_point : Point
    getter old_end_point : Point
    getter new_end_point : Point

    def initialize(@start_byte, @old_end_byte, @new_end_byte,
                   @start_point, @old_end_point, @new_end_point)
    end

    def to_unsafe : LibTreeSitter::TSInputEdit
      LibTreeSitter::TSInputEdit.new(
        start_byte: @start_byte.to_u32,
        old_end_byte: @old_end_byte.to_u32,
        new_end_byte: @new_end_byte.to_u32,
        start_point: @start_point.to_unsafe,
        old_end_point: @old_end_point.to_unsafe,
        new_end_point: @new_end_point.to_unsafe
      )
    end
  end

  # Value wrapper around a `TSNode`. Keeps a reference to its owning `Tree`
  # so the underlying native tree is never freed while the node is alive.
  struct Node
    getter tree : Tree
    @raw : LibTreeSitter::TSNode

    def initialize(@tree : Tree, @raw : LibTreeSitter::TSNode)
    end

    def to_unsafe : LibTreeSitter::TSNode
      @raw
    end

    def null? : Bool
      LibTreeSitter.node_is_null(@raw)
    end

    def named? : Bool
      LibTreeSitter.node_is_named(@raw)
    end

    def missing? : Bool
      LibTreeSitter.node_is_missing(@raw)
    end

    def extra? : Bool
      LibTreeSitter.node_is_extra(@raw)
    end

    def error? : Bool
      LibTreeSitter.node_is_error(@raw)
    end

    def has_error? : Bool
      LibTreeSitter.node_has_error(@raw)
    end

    def type : String
      ptr = LibTreeSitter.node_type(@raw)
      ptr.null? ? "" : String.new(ptr)
    end

    def start_byte : Int32
      LibTreeSitter.node_start_byte(@raw).to_i32
    end

    def end_byte : Int32
      LibTreeSitter.node_end_byte(@raw).to_i32
    end

    def byte_range : Range(Int32, Int32)
      start_byte...end_byte
    end

    def start_point : Point
      Point.from_unsafe(LibTreeSitter.node_start_point(@raw))
    end

    def end_point : Point
      Point.from_unsafe(LibTreeSitter.node_end_point(@raw))
    end

    def slice(source : String) : String
      sb = start_byte
      eb = end_byte
      return "" if sb < 0 || eb <= sb || eb > source.bytesize
      source.byte_slice(sb, eb - sb)
    end

    def parent : Node?
      raw = LibTreeSitter.node_parent(@raw)
      LibTreeSitter.node_is_null(raw) ? nil : Node.new(@tree, raw)
    end

    def child_count : Int32
      LibTreeSitter.node_child_count(@raw).to_i32
    end

    def named_child_count : Int32
      LibTreeSitter.node_named_child_count(@raw).to_i32
    end

    def child(index : Int32) : Node?
      return nil if index < 0 || index >= child_count
      raw = LibTreeSitter.node_child(@raw, index.to_u32)
      LibTreeSitter.node_is_null(raw) ? nil : Node.new(@tree, raw)
    end

    def named_child(index : Int32) : Node?
      return nil if index < 0 || index >= named_child_count
      raw = LibTreeSitter.node_named_child(@raw, index.to_u32)
      LibTreeSitter.node_is_null(raw) ? nil : Node.new(@tree, raw)
    end

    def child_by_field_name(name : String) : Node?
      raw = LibTreeSitter.node_child_by_field_name(@raw, name.to_unsafe, name.bytesize.to_u32)
      LibTreeSitter.node_is_null(raw) ? nil : Node.new(@tree, raw)
    end

    def each_child(& : Node ->) : Nil
      child_count.times do |i|
        if c = child(i)
          yield c
        end
      end
    end

    def each_named_child(& : Node ->) : Nil
      named_child_count.times do |i|
        if c = named_child(i)
          yield c
        end
      end
    end

    def descendant_for_byte_range(start_byte : Int32, end_byte : Int32) : Node?
      raw = LibTreeSitter.node_descendant_for_byte_range(@raw, start_byte.to_u32, end_byte.to_u32)
      LibTreeSitter.node_is_null(raw) ? nil : Node.new(@tree, raw)
    end

    def named_descendant_for_byte_range(start_byte : Int32, end_byte : Int32) : Node?
      raw = LibTreeSitter.node_named_descendant_for_byte_range(@raw, start_byte.to_u32, end_byte.to_u32)
      LibTreeSitter.node_is_null(raw) ? nil : Node.new(@tree, raw)
    end

    def s_expr : String
      ptr = LibTreeSitter.node_string(@raw)
      return "" if ptr.null?
      begin
        String.new(ptr)
      ensure
        LibC.free(ptr.as(Void*))
      end
    end

    def ==(other : Node) : Bool
      LibTreeSitter.node_eq(@raw, other.to_unsafe)
    end
  end
end
