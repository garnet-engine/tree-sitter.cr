module TreeSitter
  record QueryCapture, node : Node, index : Int32, name : String

  class QueryMatch
    getter id : UInt32
    getter pattern_index : Int32
    getter captures : Array(QueryCapture)

    def initialize(@id, @pattern_index, @captures)
    end
  end

  private enum PredicateKind
    Eq
    NotEq
    Match
    NotMatch
    AnyOf
    NotAnyOf
  end

  private struct PredicateArg
    getter? is_capture : Bool
    getter capture_index : Int32
    getter string_value : String

    def initialize(@is_capture : Bool, @capture_index : Int32 = -1, @string_value : String = "")
    end
  end

  private class CompiledPredicate
    getter kind : PredicateKind
    getter args : Array(PredicateArg)
    getter regex : Regex?

    def initialize(@kind, @args, @regex = nil)
    end
  end

  class Query
    @raw : LibTreeSitter::TSQuery*
    getter language : Language
    getter capture_names : Array(String)
    @predicates : Array(Array(CompiledPredicate))

    def initialize(@language : Language, source : String)
      error_offset = 0_u32
      error_type = LibTreeSitter::TSQueryError::None
      @raw = LibTreeSitter.query_new(
        @language.to_unsafe,
        source.to_unsafe,
        source.bytesize.to_u32,
        pointerof(error_offset),
        pointerof(error_type)
      )
      if @raw.null?
        raise QueryError.new(error_type, error_offset.to_i32)
      end

      capture_count = LibTreeSitter.query_capture_count(@raw).to_i32
      @capture_names = Array(String).new(capture_count) do |i|
        len = 0_u32
        ptr = LibTreeSitter.query_capture_name_for_id(@raw, i.to_u32, pointerof(len))
        String.new(ptr, len.to_i32)
      end

      string_count = LibTreeSitter.query_string_count(@raw).to_i32
      strings = Array(String).new(string_count) do |i|
        len = 0_u32
        ptr = LibTreeSitter.query_string_value_for_id(@raw, i.to_u32, pointerof(len))
        String.new(ptr, len.to_i32)
      end

      pattern_count = LibTreeSitter.query_pattern_count(@raw).to_i32
      @predicates = Array(Array(CompiledPredicate)).new(pattern_count) do |pat|
        compile_predicates(pat, strings)
      end
    end

    def finalize
      LibTreeSitter.query_delete(@raw) unless @raw.null?
      @raw = Pointer(LibTreeSitter::TSQuery).null
    end

    def to_unsafe : LibTreeSitter::TSQuery*
      @raw
    end

    def pattern_count : Int32
      @predicates.size
    end

    def capture_name(index : Int32) : String
      @capture_names[index]
    end

    def satisfies_predicates?(pattern_index : Int32, captures : Array(QueryCapture), source : String) : Bool
      preds = @predicates[pattern_index]?
      return true unless preds && !preds.empty?
      preds.all? { |pred| evaluate_predicate(pred, captures, source) }
    end

    private def compile_predicates(pattern_index : Int32, strings : Array(String)) : Array(CompiledPredicate)
      step_count = 0_u32
      steps_ptr = LibTreeSitter.query_predicates_for_pattern(@raw, pattern_index.to_u32, pointerof(step_count))
      result = [] of CompiledPredicate
      return result if step_count == 0 || steps_ptr.null?

      steps = Slice.new(steps_ptr, step_count.to_i32)
      i = 0
      while i < steps.size
        start = i
        while i < steps.size && !steps[i].type.done?
          i += 1
        end
        if i > start && steps[start].type.string?
          op = strings[steps[start].value_id.to_i32]
          args = [] of PredicateArg
          (start + 1...i).each do |j|
            step = steps[j]
            if step.type.capture?
              args << PredicateArg.new(true, capture_index: step.value_id.to_i32)
            elsif step.type.string?
              args << PredicateArg.new(false, string_value: strings[step.value_id.to_i32])
            end
          end
          kind = case op
                 when "eq?"        then PredicateKind::Eq
                 when "not-eq?"    then PredicateKind::NotEq
                 when "match?"     then PredicateKind::Match
                 when "not-match?" then PredicateKind::NotMatch
                 when "any-of?"    then PredicateKind::AnyOf
                 when "not-any-of?" then PredicateKind::NotAnyOf
                 else                   nil
                 end
          if kind && !args.empty?
            regex = if (kind.match? || kind.not_match?) && args.size >= 2 && !args[1].is_capture?
                      Regex.new(args[1].string_value) rescue nil
                    else
                      nil
                    end
            result << CompiledPredicate.new(kind, args, regex)
          end
        end
        i += 1
      end
      result
    end

    private def evaluate_predicate(pred : CompiledPredicate, captures : Array(QueryCapture), source : String) : Bool
      args = pred.args
      return true if args.size < 2

      case pred.kind
      when .eq?, .not_eq?
        lhs = resolve_arg(args[0], captures, source)
        rhs = resolve_arg(args[1], captures, source)
        return true if lhs.nil? || rhs.nil?
        eq = lhs == rhs
        pred.kind.eq? ? eq : !eq
      when .match?, .not_match?
        lhs = resolve_arg(args[0], captures, source)
        return true unless lhs
        regex = pred.regex
        return true unless regex
        matched = regex.matches?(lhs)
        pred.kind.match? ? matched : !matched
      when .any_of?, .not_any_of?
        lhs = resolve_arg(args[0], captures, source)
        return true unless lhs
        matched = (1...args.size).any? { |k| resolve_arg(args[k], captures, source) == lhs }
        pred.kind.any_of? ? matched : !matched
      else
        true
      end
    end

    private def resolve_arg(arg : PredicateArg, captures : Array(QueryCapture), source : String) : String?
      return arg.string_value unless arg.is_capture?
      cap = captures.find { |c| c.index == arg.capture_index }
      cap.try(&.node.slice(source))
    end
  end

  class QueryCursor
    @raw : LibTreeSitter::TSQueryCursor*

    def initialize
      @raw = LibTreeSitter.query_cursor_new
      raise Error.new("Failed to allocate TSQueryCursor") if @raw.null?
    end

    def finalize
      LibTreeSitter.query_cursor_delete(@raw) unless @raw.null?
      @raw = Pointer(LibTreeSitter::TSQueryCursor).null
    end

    def set_byte_range(start_byte : Int32, end_byte : Int32) : Bool
      LibTreeSitter.query_cursor_set_byte_range(@raw, start_byte.to_u32, end_byte.to_u32)
    end

    def set_point_range(start_point : Point, end_point : Point) : Bool
      LibTreeSitter.query_cursor_set_point_range(@raw, start_point.to_unsafe, end_point.to_unsafe)
    end

    def exec(query : Query, node : Node, source : String, & : QueryMatch ->) : Nil
      LibTreeSitter.query_cursor_exec(@raw, query.to_unsafe, node.to_unsafe)
      raw_match = LibTreeSitter::TSQueryMatch.new
      while LibTreeSitter.query_cursor_next_match(@raw, pointerof(raw_match))
        count = raw_match.capture_count.to_i32
        captures = Array(QueryCapture).new(count) do |i|
          raw_cap = raw_match.captures[i]
          idx = raw_cap.index.to_i32
          QueryCapture.new(Node.new(node.tree, raw_cap.node), idx, query.capture_name(idx))
        end
        pat = raw_match.pattern_index.to_i32
        next unless query.satisfies_predicates?(pat, captures, source)
        yield QueryMatch.new(raw_match.id, pat, captures)
      end
    end
  end
end
