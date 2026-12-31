package regal.rules.performance["non-loop-expression_test"]

import rego.v2

import data.regal.ast

import data.regal.rules.performance["non-loop-expression"] as rule

# https://github.com/open-policy-agent/regal/issues/2187
test_fail_nested_call_in_loop if {
	r := rule.report with input as ast.policy(`r if {
	some x in input
	s := concat("", [x, http.send({"method": "GET", "url": "https://example.com"}).body])
	s == "foobar"
}`)
		with ast.builtin_names as {"concat", "http.send"}

	r == with_location({
		"file": "policy.rego",
		"row": 5,
		"col": 22,
		"end": {
			"row": 5,
			"col": 80,
		},
		"text": "\ts := concat(\"\", [x, http.send({\"method\": \"GET\", \"url\": \"https://example.com\"}).body])",
	})
}

test_fail_nested_calls[expr] if {
	some expr, [start, end] in {
		"x.n > count(input.arr) + 1": [8, 24],
		"x.y == count(lower(input.name))": [9, 33],
		`x.z in split(input.path, "/")`: [9, 31],
		"data.foo[x.k][lower(input.v)]": [16, 30],
	}

	r := rule.report with input as ast.policy($"r if \{\n\tsome x in input.items\n\t{expr}\n}")
		with ast.builtin_names as {"count", "lower", "split"}

	{[v.location.row, v.location.col, v.location.end.col] | some v in r} == {[5, start, end]}
}

test_ok_nested_calls[expr] if {
	some expr in {
		"x.a == lower(x.b)",
		"x.a == lower(y)",
		"x.a == lower(input.a[_])",
		"not startswith(x, lower(input.k))",
		"a := {\"k\": [lower(input.v) |\n\t\tx.active\n\t]}",
		"b := {z: lower(input.v) | some z in x}",
		`c := $"{concat("", [x, lower(input.y)])}"`,
		"print(x, lower(input.v))",
		`d := concat("", [x, lower(input.v)]) with input.v as "a"`,
		"count := x.count; x.n == abs(count)",
		"[n, data] := x; n == lower(data.b)",
		"data := x; x.a == lower(data.b)",
		"input := x; x.a == lower(input.b)",
	}

	r := rule.report with input as ast.policy($"r if \{\n\ty := input.y\n\tsome x in input.items\n\t{expr}\n}")
		with ast.builtin_names as {"abs", "concat", "count", "lower", "startswith"}

	r == set()
}

test_only_global_data_counts_as_known_outside_of_loop if {
	r := rule.report with input as ast.policy(`r if {
	some data
	some x in input.items
	f(x, data)
	x.a == lower(data.b)
	x.a == lower(input.b)
}`)

	{v.location.row | some v in r} == {8}
}
