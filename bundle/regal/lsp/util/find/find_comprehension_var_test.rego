package regal.lsp.util.find_test

import rego.v2

import data.regal.lsp.util.find

test_comprehension_var_at_position_array if {
	policy := `package p

r := result if {
	result := [x |
		some x in input.items
		x > 0
	]
}`

	module := regal.parse_module("p.rego", policy)
	[var, comp] := find.comprehension_var_at_position
		with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 4, "character": 7}
		with input.regal as module.regal

	var.value == "x"
	comp.type == "arraycomprehension"
}

test_comprehension_var_at_position_object if {
	policy := `package p

r := result if {
	result := {k: v |
		some k, v in input.items
	}
}`

	module := regal.parse_module("p.rego", policy)
	[var, comp] := find.comprehension_var_at_position
		with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 4, "character": 7}
		with input.regal as module.regal

	var.value == "k"
	comp.type == "objectcomprehension"
}

test_comprehension_var_at_position_from_output if {
	policy := `package p

r := result if {
	result := [x |
		some x in input.items
	]
}`

	module := regal.parse_module("p.rego", policy)

	# cursor on the output 'x' (line 3, col 12), which is a use of the variable declared on line 4
	[var, _] := find.comprehension_var_at_position
		with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 3, "character": 12}
		with input.regal as module.regal

	var.value == "x"
	var.location == "5:8:5:9"
}
