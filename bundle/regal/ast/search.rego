package regal.ast

import rego.v2

import data.regal.util

_find_nested_vars(node) := [term |
	walk(node, [_, term])

	term.type == "var"
	not startswith(term.value, "$")
]

# simple assignment, i.e. `x := 100` returns `x`
# always returns a single var, but wrapped in an
# array for consistency or
# 'destructuring' array/object assignment, i.e.
# [a, b, c] := [1, 2, 3] or {"a": b} := {"a": "value"}
_find_assign_vars(value) := [value] if {
	value.type == "var"
} else := _find_nested_vars(value.value) if {
	value.type in {"array", "object"}
}

# METADATA
# description: |
#   true if a var of 'name' can be found in the provided AST node
has_named_var(node, name) if {
	node.value == name
	node.type == "var"
} or {
	node.type in {"array", "object", "set", "ref", "templatestring"}

	walk(node.value, [_, nested])

	nested.value == name
	nested.type == "var"
}

# METADATA
# description: |
#   traverses all nodes in provided terms (using `walk`), and returns an array with
#   all variables declared in terms, i,e [x, y] or {x: y}, etc.
find_term_vars(terms) := [term |
	walk(terms, [_, term])

	term.type == "var"
]

# hack to work around the different input models of linting vs. the lsp package.. we
# should probably consider something more robust
_rules := input.rules
_rules := data.workspace.parsed[input.regal.file.uri].rules if not input.rules

# even worse hack to support the new LSP router, and to allow those handlers to use code from
# the AST package. object.get used here to circument schema validation of input..
# there's no doubt that we need to find a better model for this going forward
_rules := data.workspace.parsed[object.get(input, ["params", "textDocument", "uri"], null)].rules if not input.rules

# METADATA:
# description: |
#   object containing all variables found in the input AST, keyed first by the index of
#   the rule where the variables were found (as a numeric string), and then the context
#   of the variable, which will be one of:
#   - args
#   - term
#   - assign
#   - every
#   - some
#   - somein
#   - ref
# scope: document
found.vars[rule_index].every contains term if {
	some rule_index
	evry := found.every[rule_index][_]

	some kind in ["key", "value"]
	term := evry[kind]

	term.type == "var"
	not startswith(term.value, "$")
}

found.vars[rule_index].args contains term if {
	some rule_index
	term := _rules[rule_index].head.args[_]

	term.type == "var"
	not startswith(term.value, "$")
}

# find vars in array destructuring arguments, e.g. f([a, [c]])
found.vars[rule_index].args contains term if {
	some rule_index, i

	_rules[rule_index].head.args[i].type == "array"

	some item in _rules[rule_index].head.args[i].value
	not item.type in {"string", "number", "boolean", "null", "set"}

	walk(item, [_, term])

	term.type == "var"
	not startswith(term.value, "$")
}

# find vars in object destructuring arguments, e.g. b in f({"a": b, "baz": _})
found.vars[rule_index].args contains term if {
	some rule_index, i

	_rules[rule_index].head.args[i].type == "object"

	some item in _rules[rule_index].head.args[i].value
	some node in item
	not node.type in {"string", "number", "boolean", "null", "set"}

	walk(node, [_, term])

	term.type == "var"
	not startswith(term.value, "$")
}

found.vars[rule_index].ref contains term if {
	some rule_index, ref
	found.refs[rule_index][ref]

	some i, term in ref.value

	i > 0
	term.type == "var"
}

# find "return value vars", i.e. those placed after a functions declared
# number of args, e.g `x` in `count(x, y)`
found.vars[rule_index].term contains var if {
	some rule_index, calls in found.calls
	some call in calls

	call[0].value[0].value != "assign"

	fn_name := ref_static_to_string(call[0].value)
	undeclared_start := count(all_functions[fn_name].decl.args) + 1

	_ = call[undeclared_start]
	fn_name != "print"

	some var in find_term_vars(array.slice(call, undeclared_start, 100))
}

# `=` isn't necessarily assignment, and only considering the variable on the
# left-hand side is equally dubious, but we'll treat `x = 1` as `x := 1` for
# the purpose of this function until we have a more robust way of dealing with
# unification
found.vars[rule_index].assign contains var if {
	some rule_index, calls in found.calls
	some call in calls

	call[0].value[0].value in {"assign", "eq"}

	some var in _find_assign_vars(call[1])
}

found.vars[rule_index].somein contains var if {
	some rule_index, symbols in found.symbols
	some value in symbols

	value[0].type == "call"

	arr := value[0].value

	some var in array.flatten([_find_nested_vars(arr[1]), [var |
		count(arr) == 4
		some var in _find_nested_vars(arr[2])
	]])
}

found.vars[rule_index].some contains term if {
	some rule_index, symbols in found.symbols
	some decl in symbols

	decl[0].type != "call"

	some term in decl
	term.type == "var"
}

# METADATA
# description: all ref terms found in module
found.refs[rule_index] contains term if {
	some rule_index

	walk(_rules[rule_index], [_, term])

	term.type == "ref"
}

# METADATA
# description: all calls found in module
found.calls[rule_index] contains value if {
	some rule_index

	walk(_rules[rule_index], [_, value])

	value[0].type == "ref"
}

# METADATA
# description: all symbols found in module
found.symbols[rule_index] contains value.symbols if {
	some rule_index

	walk(_rules[rule_index], [_, value])
}

# METADATA
# description: all every constructs found in module
found.every[rule_index] contains terms if {
	some rule_index, i
	found.expressions[rule_index][i].terms.domain

	terms := found.expressions[rule_index][i].terms
}

# METADATA
# description: all comprehensions found in module
found.comprehensions[rule_index] contains value if {
	some rule_index, rule in _rules
	some node in ["head", "body", "else"]

	walk(rule[node], [_, value])

	value.type in {"arraycomprehension", "objectcomprehension", "setcomprehension"}
}

# METADATA
# description: set containing all expressions in input AST
found.expressions[rule_index] contains value if {
	some rule_index, rule in _rules
	some node in ["head", "body", "else"]

	walk(rule[node], [_, value])

	_ = value.terms
}

# METADATA
# description: |
#   locations of the expressions that make up the entirety of an `and`/`or` operand in the
#   rule at rule_index, i.e. those that can't be removed without leaving the enclosing
#   expression without an operand
logical_operand_locations[rule_index] contains expr.location if {
	some rule_index, i

	terms := found.expressions[rule_index][i].terms
	terms.type in {"and", "or"}

	some operand in [terms.lhs, terms.rhs]

	count(operand) == 1

	expr := operand[0]
}

# METADATA
# description: |
#   answers whether a variable of the given name (value) is declared in the
#   local scope of the provided rule at the provided location
is_in_local_scope(rule_index, location, value) if {
	some var
	found.vars[rule_index][_][var].value == value
	var.location != location

	_before_location(_rules[rule_index].head, var, util.to_location_object(location))
}

# METADATA
# description: |
#   finds all vars declared in `rule` *before* the `location` provided
#   note: this isn't 100% accurate, as it doesn't take into account `=`
#   assignments / unification, but it's likely good enough since other rules
#   recommend against those
find_vars_in_local_scope(rule_index, location) := [var |
	var := found.vars[rule_index][_][_]

	not startswith(var.value, "$")
	_before_location(_rules[rule_index].head, var, util.to_location_object(location))
]

# special case — the value location of the rule head "sees"
# all local variables declared in the rule body
# regal ignore:narrow-argument
_before_location(head, _, loc) if {
	value_start := util.to_location_object(head.value.location)

	loc.row >= value_start.row
	loc.col >= value_start.col
	loc.row <= value_start.row + strings.count(value_start.text, "\n")
	loc.col <= value_start.col + count(regex.replace(value_start.text, `.*\n`, ""))
}

# regal ignore:narrow-argument
_before_location(_, var, loc) if util.to_location_object(var.location).row < loc.row

_before_location(_, var, loc) if {
	var_loc := util.to_location_object(var.location)

	var_loc.row == loc.row
	var_loc.col < loc.col
}

# METADATA
# description: find *only* names in the local scope, and not e.g. rule names
find_names_in_local_scope(rule_index, location) := {var.value |
	some var in find_vars_in_local_scope(rule_index, util.to_location_object(location))
}

# METADATA
# description: |
#   similar to `find_vars_in_local_scope`, but returns all variable names in scope
#   of the given location *and* the rule names present in the scope (i.e. module)
find_names_in_scope(rule_index, location) := (rule_names | imported_identifiers) | find_names_in_local_scope(
	rule_index,
	util.to_location_object(location),
)

# METADATA
# description: |
#   find all variables declared via `some` declarations (and *not* `some .. in`)
#   in the scope of the given location
find_some_decl_names_in_scope(rule_index, location) := {some_var.value |
	loc := util.to_location_object(location)
	some some_var in found.vars[rule_index].some
	_before_location(_rules[rule_index].head, some_var, loc)
}

# METADATA
# description: |
#   the declarations of the variable in the rule that the variable is in the scope of. A declaration is an argument,
#   or a variable declared by :=, some or every. A local variable hides any rule, import or package of the same name.
declarations_in_scope(rule, var) := decls if {
	var.type == "var"

	args := _declared_in_args(object.get(rule.head, "args", []), var.value)

	decls := (args | _declared_in_bodies(rule, var)) | _declared_in_every(rule, var)
}

# METADATA
# description: |
#   the declaration that the variable refers to, which is the innermost of its declarations in scope, as a variable
#   declared in e.g. a comprehension hides one of the same name declared outside of it. Undefined if the variable has
#   no declaration, like when it is bound by unification (=). Use `declarations` to look up more than one variable
## regal ignore:narrow-argument
declaration_of(rule, var) := declarations(rule, var.value)[var]

# METADATA
# description: |
#   the declaration that each variable named `name` in the rule refers to, keyed by the variable, as described in
#   `declaration_of`. Variables without a declaration are left out. The rule is walked once for all of the variables,
#   rather than once for each of them
declarations(rule, name) := decls if {
	args := _declared_in_args(object.get(rule.head, "args", []), name)
	scoped := _scoped_declarations(rule, name)

	decls := {var: decl |
		walk(rule, [path, var])

		var.type == "var"
		var.value == name

		decl := _innermost(path, args, scoped)
	}
}

# the declarations by :=, some and every named `name`, each with the path to the part of the rule where it is in scope
_scoped_declarations(rule, name) := {[decl, _declaration_scope(path, expr.terms)] |
	walk(rule, [path, expr])

	some decl in _find_nested_vars(_declared_vars(expr.terms))
	decl.value == name
}

# the vars declared by every are in scope in its key, value and body, and other vars are in scope in the body they're
# declared in, which is the path to their expression without "body" and its index. Only every has a domain, and so
# the argument can't be narrowed to it, as it is undefined for the other expressions
# regal ignore:narrow-argument
_declaration_scope(path, terms) := array.flatten([path, "terms"]) if terms.domain

_declaration_scope(path, terms) := array.slice(path, 0, count(path) - 2) if not terms.domain

# the innermost declaration in scope at the path, i.e. the one in the most deeply nested scope. Arguments are in
# scope in the whole rule, and so are never nested deeper than any other declaration
_innermost(path, args, scoped) := decl if {
	visible := array.concat(
		[[0, arg] | some arg in args],
		[[count(scope), candidate] | some [candidate, scope] in scoped; _in_scope(path, scope)],
	)
	depth := max([d | some [d, _] in visible])
	innermost := {candidate | some [d, candidate] in visible; d == depth}

	# two declarations in the same scope is an error, so we can't tell which one is meant
	count(innermost) == 1

	some decl in innermost
}

_declared_in_args(args, name) := {decl |
	some decl in _find_nested_vars(args)
	decl.value == name
}

_declared_in_bodies(rule, var) := {decl |
	walk(rule, [use_path, node])
	node == var
	walk(rule, [declaration_path, expr])

	not expr.terms.domain
	some decl in _find_nested_vars(_declared_vars(expr.terms))
	decl.value == var.value

	_in_scope(use_path, array.slice(declaration_path, 0, count(declaration_path) - 2))
}

_declared_in_every(rule, var) := {decl |
	walk(rule, [use_path, node])
	node == var
	walk(rule, [declaration_path, expr])

	expr.terms.domain
	some decl in _find_nested_vars(_declared_vars(expr.terms))
	decl.value == var.value

	_in_scope(use_path, array.flatten([declaration_path, "terms"]))
}

_in_scope(use_path, scope) if {
	array.slice(use_path, 0, count(scope)) == scope
	not use_path[count(scope)] in {"else", "domain"}
}

# the variables declared by :=, every and some, not including the domain they iterate
_declared_vars(terms) := [lhs] if [lhs, _] := assignment_terms(terms)

_declared_vars(terms) := [var | some key in ["key", "value"]; var := terms[key]] if terms.domain

_declared_vars(terms) := array.flatten([_declared_by(symbol) | some symbol in terms.symbols]) if terms.symbols

_declared_by(symbol) := [symbol] if symbol.type != "call"

_declared_by(symbol) := array.slice(symbol.value, 1, count(symbol.value) - 1) if symbol.type == "call"
