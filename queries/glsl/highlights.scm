; GLSL highlights (Zed last-pattern-wins ordering)
(identifier) @variable

"break" @keyword
"case" @keyword
"const" @keyword
"continue" @keyword
"default" @keyword
"do" @keyword
"else" @keyword
"enum" @keyword
"extern" @keyword
"for" @keyword
"if" @keyword
"inline" @keyword
"return" @keyword
"sizeof" @keyword
"static" @keyword
"struct" @keyword
"switch" @keyword
"typedef" @keyword
"union" @keyword
"volatile" @keyword
"while" @keyword
"subroutine" @keyword

[
  "in"
  "out"
  "inout"
  "uniform"
  "shared"
  "layout"
  "attribute"
  "varying"
  "buffer"
  "coherent"
  "readonly"
  "writeonly"
  "precision"
  "highp"
  "mediump"
  "lowp"
  "centroid"
  "sample"
  "patch"
  "smooth"
  "flat"
  "noperspective"
  "invariant"
  "precise"
] @keyword

(extension_storage_class) @keyword

[
  "#define"
  "#elif"
  "#else"
  "#endif"
  "#if"
  "#ifdef"
  "#ifndef"
  "#include"
  (preproc_directive)
] @preproc

[
  "--" "-" "-=" "->" "=" "!=" "*" "&" "&&" "+" "++" "+=" "<" "==" ">" "||"
  "/" "/=" "*=" "<=" ">=" "!" "?" ":"
] @operator

[
  "." "," ";"
] @punctuation.delimiter

[
  "(" ")" "[" "]" "{" "}"
] @punctuation.bracket

(string_literal) @string
(system_lib_string) @string

[
  (null)
  (true)
  (false)
] @constant.builtin

(number_literal) @number
(char_literal) @number

(type_identifier) @type
(primitive_type) @type
(sized_type_specifier) @type

(field_identifier) @property
(statement_identifier) @label

(call_expression
  function: (identifier) @function)
(call_expression
  function: (field_expression
    field: (field_identifier) @function))
(function_declarator
  declarator: (identifier) @function)
(preproc_function_def
  name: (identifier) @function)

((identifier) @type
 (#match? @type "^([biud]?vec[234]|d?mat[234](x[234])?|[iu]?sampler(1D|2D|3D|Cube|2DArray|2DShadow))$"))

((identifier) @constant
 (#match? @constant "^[A-Z][A-Z0-9_]*$"))

((identifier) @variable.special
 (#match? @variable.special "^gl_"))

(comment) @comment
