@[Link("tree-sitter")]
{% if flag?(:win32) %}
  @[Link(ldflags: "#{__DIR__}/../../native/garnet_tree_sitter_grammars.lib")]
{% else %}
  @[Link(ldflags: "#{__DIR__}/../../native/libgarnet_tree_sitter_grammars.a")]
{% end %}
lib LibTreeSitter
  alias TSSymbol = UInt16
  alias TSFieldId = UInt16
  alias TSStateId = UInt16

  type TSLanguage = Void
  type TSParser = Void
  type TSTree = Void
  type TSQuery = Void
  type TSQueryCursor = Void

  enum TSInputEncoding : UInt32
    UTF8    = 0
    UTF16LE = 1
    UTF16BE = 2
    Custom  = 3
  end

  enum TSQueryPredicateStepType : UInt32
    Done    = 0
    Capture = 1
    String  = 2
  end

  enum TSQueryError : UInt32
    None      = 0
    Syntax    = 1
    NodeType  = 2
    Field     = 3
    Capture   = 4
    Structure = 5
    Language  = 6
  end

  struct TSPoint
    row : UInt32
    column : UInt32
  end

  struct TSRange
    start_point : TSPoint
    end_point : TSPoint
    start_byte : UInt32
    end_byte : UInt32
  end

  struct TSInputEdit
    start_byte : UInt32
    old_end_byte : UInt32
    new_end_byte : UInt32
    start_point : TSPoint
    old_end_point : TSPoint
    new_end_point : TSPoint
  end

  struct TSNode
    context : UInt32[4]
    id : Void*
    tree : TSTree*
  end

  struct TSQueryCapture
    node : TSNode
    index : UInt32
  end

  struct TSQueryMatch
    id : UInt32
    pattern_index : UInt16
    capture_count : UInt16
    captures : TSQueryCapture*
  end

  struct TSQueryPredicateStep
    type : TSQueryPredicateStepType
    value_id : UInt32
  end

  # Parser
  fun parser_new = ts_parser_new : TSParser*
  fun parser_delete = ts_parser_delete(self : TSParser*) : Void
  fun parser_set_language = ts_parser_set_language(self : TSParser*, language : TSLanguage*) : Bool
  fun parser_parse_string = ts_parser_parse_string(self : TSParser*, old_tree : TSTree*, string : UInt8*, length : UInt32) : TSTree*
  fun parser_reset = ts_parser_reset(self : TSParser*) : Void

  # Tree
  fun tree_copy = ts_tree_copy(self : TSTree*) : TSTree*
  fun tree_delete = ts_tree_delete(self : TSTree*) : Void
  fun tree_root_node = ts_tree_root_node(self : TSTree*) : TSNode
  fun tree_edit = ts_tree_edit(self : TSTree*, edit : TSInputEdit*) : Void

  # Node
  fun node_type = ts_node_type(self : TSNode) : UInt8*
  fun node_symbol = ts_node_symbol(self : TSNode) : TSSymbol
  fun node_start_byte = ts_node_start_byte(self : TSNode) : UInt32
  fun node_end_byte = ts_node_end_byte(self : TSNode) : UInt32
  fun node_start_point = ts_node_start_point(self : TSNode) : TSPoint
  fun node_end_point = ts_node_end_point(self : TSNode) : TSPoint
  fun node_is_null = ts_node_is_null(self : TSNode) : Bool
  fun node_is_named = ts_node_is_named(self : TSNode) : Bool
  fun node_is_missing = ts_node_is_missing(self : TSNode) : Bool
  fun node_is_extra = ts_node_is_extra(self : TSNode) : Bool
  fun node_has_error = ts_node_has_error(self : TSNode) : Bool
  fun node_is_error = ts_node_is_error(self : TSNode) : Bool
  fun node_parent = ts_node_parent(self : TSNode) : TSNode
  fun node_child = ts_node_child(self : TSNode, index : UInt32) : TSNode
  fun node_child_count = ts_node_child_count(self : TSNode) : UInt32
  fun node_named_child = ts_node_named_child(self : TSNode, index : UInt32) : TSNode
  fun node_named_child_count = ts_node_named_child_count(self : TSNode) : UInt32
  fun node_child_by_field_name = ts_node_child_by_field_name(self : TSNode, name : UInt8*, name_length : UInt32) : TSNode
  fun node_next_sibling = ts_node_next_sibling(self : TSNode) : TSNode
  fun node_prev_sibling = ts_node_prev_sibling(self : TSNode) : TSNode
  fun node_descendant_for_byte_range = ts_node_descendant_for_byte_range(self : TSNode, start_byte : UInt32, end_byte : UInt32) : TSNode
  fun node_named_descendant_for_byte_range = ts_node_named_descendant_for_byte_range(self : TSNode, start_byte : UInt32, end_byte : UInt32) : TSNode
  fun node_string = ts_node_string(self : TSNode) : UInt8*
  fun node_eq = ts_node_eq(self : TSNode, other : TSNode) : Bool

  # Query
  fun query_new = ts_query_new(language : TSLanguage*, source : UInt8*, source_len : UInt32, error_offset : UInt32*, error_type : TSQueryError*) : TSQuery*
  fun query_delete = ts_query_delete(self : TSQuery*) : Void
  fun query_pattern_count = ts_query_pattern_count(self : TSQuery*) : UInt32
  fun query_capture_count = ts_query_capture_count(self : TSQuery*) : UInt32
  fun query_string_count = ts_query_string_count(self : TSQuery*) : UInt32
  fun query_predicates_for_pattern = ts_query_predicates_for_pattern(self : TSQuery*, pattern_index : UInt32, step_count : UInt32*) : TSQueryPredicateStep*
  fun query_capture_name_for_id = ts_query_capture_name_for_id(self : TSQuery*, index : UInt32, length : UInt32*) : UInt8*
  fun query_string_value_for_id = ts_query_string_value_for_id(self : TSQuery*, index : UInt32, length : UInt32*) : UInt8*

  # Query cursor
  fun query_cursor_new = ts_query_cursor_new : TSQueryCursor*
  fun query_cursor_delete = ts_query_cursor_delete(self : TSQueryCursor*) : Void
  fun query_cursor_exec = ts_query_cursor_exec(self : TSQueryCursor*, query : TSQuery*, node : TSNode) : Void
  fun query_cursor_set_byte_range = ts_query_cursor_set_byte_range(self : TSQueryCursor*, start_byte : UInt32, end_byte : UInt32) : Bool
  fun query_cursor_set_point_range = ts_query_cursor_set_point_range(self : TSQueryCursor*, start_point : TSPoint, end_point : TSPoint) : Bool
  fun query_cursor_next_match = ts_query_cursor_next_match(self : TSQueryCursor*, match : TSQueryMatch*) : Bool
  fun query_cursor_next_capture = ts_query_cursor_next_capture(self : TSQueryCursor*, match : TSQueryMatch*, capture_index : UInt32*) : Bool

  # Built-in vendored grammars
  fun language_crystal = tree_sitter_crystal : TSLanguage*
  fun language_json = tree_sitter_json : TSLanguage*
  fun language_glsl = tree_sitter_glsl : TSLanguage*
  fun language_markdown = tree_sitter_markdown : TSLanguage*
  fun language_markdown_inline = tree_sitter_markdown_inline : TSLanguage*
  fun language_yaml = tree_sitter_yaml : TSLanguage*
  fun language_xml = tree_sitter_xml : TSLanguage*
  fun language_bash = tree_sitter_bash : TSLanguage*
  fun language_libgdx_atlas = tree_sitter_libgdx_atlas : TSLanguage*
end
