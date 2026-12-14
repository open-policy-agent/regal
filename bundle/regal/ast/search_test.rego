package regal.ast_test

import data.regal.ast

test_find_some_decl_names_in_scope if {
	policy := `package p

	allow if {
		foo := 1
		some x
		input[x]
		some y, z
		input[y][z] == x
	}`

	module := regal.parse_module("p.rego", policy)

	{"x"} == ast.find_some_decl_names_in_scope(0, {"col": 1, "row": 6}) with input as module
	{"x", "y", "z"} == ast.find_some_decl_names_in_scope(0, {"col": 1, "row": 8}) with input as module
}

test_find_vars_in_local_scope if {
	policy := `
	package p

	global := "foo"

	allow if {
		a := global
		b := [c | c := input[d]]

		every e in input {
			f == "foo"
			g := "bar"
			h == "foo"
		}
	}`

	module := regal.parse_module("p.rego", policy)

	var_locations := {
		"a": {"col": 3, "row": 9},
		"b": {"col": 3, "row": 10},
		"c": {"col": 13, "row": 10},
		"d": {"col": 9, "row": 12},
		"e": {"col": 4, "row": 14},
	}

	var_names(ast.find_vars_in_local_scope(1, var_locations.a)) with input as module == set()
	var_names(ast.find_vars_in_local_scope(1, var_locations.b)) with input as module == {"a"}
	var_names(ast.find_vars_in_local_scope(1, var_locations.c)) with input as module == {"a", "b", "c"}
	var_names(ast.find_vars_in_local_scope(1, var_locations.d)) with input as module == {"a", "b", "c", "d"}
	var_names(ast.find_vars_in_local_scope(1, var_locations.e)) with input as module == {"a", "b", "c", "d", "e"}
}

test_find_vars_in_local_scope_complex_comprehension_term if {
	policy := `
	package p

	allow if {
		a := [{"b": b} | c := input[b]]
	}`

	module := regal.parse_module("p.rego", policy)

	ast.find_vars_in_local_scope(0, {"col": 10, "row": 10}) with input as module == [
		{"location": {"col": 3, "row": 7, "text": "YQ=="}, "type": "var", "value": "a"},
		{"location": {"col": 15, "row": 7, "text": "Yg=="}, "type": "var", "value": "b"},
		{"location": {"col": 20, "row": 7, "text": "Yw=="}, "type": "var", "value": "c"},
		{"location": {"col": 31, "row": 7, "text": "Yg=="}, "type": "var", "value": "b"},
	]
}

test_found_vars_in_args if {
	policy := `package p

	f(a, b, c) := a + b + c`

	module := regal.parse_module("p.rego", policy)
	found := ast.found.vars[0].args with input as module

	{term.value | some term in found} == {"a", "b", "c"}
}

test_found_vars_in_argument_array_destructuring if {
	policy := `package p

	f([a, [b]], c) := a + b + c`

	module := regal.parse_module("p.rego", policy)
	found := ast.found.vars[0].args with input as module

	{term.value | some term in found} == {"a", "b", "c"}
}

test_found_vars_in_argument_object_destructuring if {
	policy := `package p

	f({"a": b, "baz": _}) := b + 1`

	module := regal.parse_module("p.rego", policy)
	found := ast.found.vars[0].args with input as module

	{term.value | some term in found} == {"b"}
}

test_found_refs_in_template_strings if {
	refs := ast.found.refs[0] with input as ast.policy(`r := $"{input.foo + input.bar} {data.baz}"`)

	count(refs) == 4
}

test_found_calls_in_template_strings if {
	calls := ast.found.calls[0] with input as ast.policy("r := $`{count(split(input.ref, \".\"))}`")

	count(calls) == 2
}

test_found_expressions_in_template_strings if {
	exprs := ast.found.expressions[0] with input as ast.policy(`r if $"{x > 10}" == "true"`)

	count(exprs) == 2
	count([1 | exprs[_].interpolated]) == 1
}

test_found_comprehensions_in_template_strings if {
	comps := ast.found.comprehensions[0] with input as ast.policy(`r := $"{[x | some x in input.arr]}"`)

	count(comps) == 1
}

test_found_symbols_in_template_strings if {
	syms := ast.found.symbols[0] with input as ast.policy(`r := $"{[{x, y} |
		some x
		some y in input.arr
		data.foo[a][b] == x + y
	]}"`)

	count(syms) == 2
}

test_found_expressions_in_logical_operands if {
	exprs := ast.found.expressions[0] with input as ast.policy(`import future.keywords.or

	r if {
		input.a == 1 or input.b == 2
	}`)

	# the `or` expression itself, plus one expression for each of its operands
	count(exprs) == 3
}

test_logical_operand_locations if {
	locations := ast.logical_operand_locations[0] with input as ast.policy(`import future.keywords.and
	import future.keywords.or

	r if {
		input.a or {
			x := input.b
			x == 1
		} and input.c
	}`)

	# the `or` operands (`input.a` and the whole `and` expression) and the `and` rhs, but not the braced lhs
	locations == {"7:3:7:10", "7:14:10:16", "10:9:10:16"}
}

test_logical_operand_locations_none_found if {
	ast.logical_operand_locations == {} with input as ast.policy(`r if input.a == 1`)
}

test_declaration_of_is_the_innermost_declaration_in_scope if {
	rule := regal.parse_module("p.rego", `package p

f(x) if {
	x > 1
	_ = [x | some x in input.xs]
	y = input.a
	y > 1
}`).rules[0]

	# the argument, for a use of it
	ast.declaration_of(rule, _var_at(rule, "4:2:4:3")).location == "3:3:3:4"

	# the var declared in the comprehension, which hides the argument
	ast.declaration_of(rule, _var_at(rule, "5:7:5:8")).location == "5:16:5:17"

	# unification doesn't declare a var
	not ast.declaration_of(rule, _var_at(rule, "7:2:7:3"))
}

test_declarations_of_all_vars_of_a_name if {
	rules := regal.parse_module("p.rego", `package p

r[x] := y if {
	some x in input.xs
	y := [x | some x in input.ys]
}

f(x) := y if {
	every x in input.xs {
		x > 1
	}
	y := x
} else := x`).rules

	# the x in the rule head appears in both head.ref and head.key, which must not conflict
	_locations(ast.declarations(rules[0], "x")) == {
		"3:3:3:4": "4:7:4:8",
		"4:7:4:8": "4:7:4:8",
		"5:8:5:9": "5:17:5:18",
		"5:17:5:18": "5:17:5:18",
	}

	# the argument is in scope in the else body, but not where the every var hides it
	_locations(ast.declarations(rules[1], "x")) == {
		"8:3:8:4": "8:3:8:4",
		"9:8:9:9": "9:8:9:9",
		"10:3:10:4": "9:8:9:9",
		"12:7:12:8": "8:3:8:4",
		"13:11:13:12": "8:3:8:4",
	}
}

_locations(decls) := {var.location: decl.location | some var, decl in decls}

_var_at(rule, location) := var if {
	walk(rule, [_, var])

	var.type == "var"
	var.location == location
}
