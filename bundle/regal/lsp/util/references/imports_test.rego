package regal.lsp.util.references_test

import rego.v2

import data.regal.lsp.testing
import data.regal.lsp.util.references

test_references_import_uses_in_file if {
	policy := `package p

import data.pkgb
import data.pkgb.sub as s

wow := pkgb.b

other := s.c

bare := count(pkgb)

local if {
	pkgb := {"b": 2}
	pkgb.b == 2
}

fn(pkgb) := pkgb.b`

	module := regal.parse_module("p.rego", policy)
	refs := references.refs with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 2, "character": 10}
		with input.regal as module.regal

	refs == {
		{
			"uri": "file:///p.rego",
			"range": {"start": {"line": 5, "character": 7}, "end": {"line": 5, "character": 11}},
			"kind": references.kind_read,
		},
		{
			"uri": "file:///p.rego",
			"range": {"start": {"line": 9, "character": 14}, "end": {"line": 9, "character": 18}},
			"kind": references.kind_read,
		},
	}
}

test_references_import_with_declaration if {
	policy := `package p

import data.pkgb

wow := pkgb.b`

	module := regal.parse_module("p.rego", policy)
	refs := references.refs with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 2, "character": 10}
		with input.regal as module.regal
		with input.params.context as {"includeDeclaration": true}

	refs == {
		{
			"uri": "file:///p.rego",
			"range": {"start": {"line": 2, "character": 7}, "end": {"line": 2, "character": 16}},
			"kind": references.kind_write,
		},
		{
			"uri": "file:///p.rego",
			"range": {"start": {"line": 4, "character": 7}, "end": {"line": 4, "character": 11}},
			"kind": references.kind_read,
		},
	}
}

test_references_import_with_alias if {
	policy := `package p

import data.pkgb.sub as s

other := s.c

wow := pkgb.b`

	module := regal.parse_module("p.rego", policy)
	refs := references.refs with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 2, "character": 10}
		with input.regal as module.regal

	refs == {
		{
			"uri": "file:///p.rego",
			"range": {"start": {"line": 4, "character": 9}, "end": {"line": 4, "character": 10}},
			"kind": references.kind_read,
		},
	}
}

test_references_import_used_as_ref_index_is_not_shadowing if {
	policy := `package p

import data.pkgb

idx := data.q[pkgb]

wow := pkgb.b`

	module := regal.parse_module("p.rego", policy)
	refs := references.refs with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 2, "character": 10}
		with input.regal as module.regal

	refs == {
		{
			"uri": "file:///p.rego",
			"range": {"start": {"line": 4, "character": 14}, "end": {"line": 4, "character": 18}},
			"kind": references.kind_read,
		},
		{
			"uri": "file:///p.rego",
			"range": {"start": {"line": 6, "character": 7}, "end": {"line": 6, "character": 11}},
			"kind": references.kind_read,
		},
	}
}

test_references_import_from_alias_position if {
	policy := `package p

import data.pkgb as wow

allow if wow.b == 1

allow if wow.b == 2`

	module := regal.parse_module("p.rego", policy)
	refs := references.refs with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 2, "character": 21}
		with input.regal as module.regal

	refs == {
		{
			"uri": "file:///p.rego",
			"range": {"start": {"line": 4, "character": 9}, "end": {"line": 4, "character": 12}},
			"kind": references.kind_read,
		},
		{
			"uri": "file:///p.rego",
			"range": {"start": {"line": 6, "character": 9}, "end": {"line": 6, "character": 12}},
			"kind": references.kind_read,
		},
	}
}

test_references_import_from_use if {
	snippet := `import data.pkgb

wow := pkgb@.b

local if {
	pkgb := 1
	pkgb == 1
}`

	[tdp, module] := testing.at_cursor(snippet)

	refs := references.refs
		with input as object.union(tdp, {"params": {"context": {"includeDeclaration": true}}})
		with data.workspace.parsed["file:///p.rego"] as module

	refs == {
		{
			"uri": "file:///p.rego",
			"range": {"start": {"line": 2, "character": 7}, "end": {"line": 2, "character": 16}},
			"kind": references.kind_write,
		},
		{
			"uri": "file:///p.rego",
			"range": {"start": {"line": 4, "character": 7}, "end": {"line": 4, "character": 11}},
			"kind": references.kind_read,
		},
	}
}

test_references_import_shadowed_by_local_variable_not_included if {
	snippet := `import data.pkgb

local if {
	pkgb := 1
	pkgb@ == 1
}`

	[tdp, module] := testing.at_cursor(snippet)

	refs := references.refs
		with input as object.union(tdp, {"params": {"context": {"includeDeclaration": true}}})
		with data.workspace.parsed["file:///p.rego"] as module

	refs == {
		{
			"uri": "file:///p.rego",
			"range": {"start": {"line": 5, "character": 1}, "end": {"line": 5, "character": 5}},
			"kind": references.kind_write,
		},
		{
			"uri": "file:///p.rego",
			"range": {"start": {"line": 6, "character": 1}, "end": {"line": 6, "character": 5}},
			"kind": references.kind_read,
		},
	}
}

test_references_import_unrelated_variable_not_included if {
	snippet := `import data.pkgb

allow if input@.user == "admin"`

	[tdp, module] := testing.at_cursor(snippet)

	refs := references.refs
		with input as object.union(tdp, {"params": {"context": {"includeDeclaration": true}}})
		with data.workspace.parsed["file:///p.rego"] as module

	refs == set()
}

test_references_import_rule_with_the_name_of_import_is_not_a_use if {
	policy := `package p

import data.pkgb

pkgb if input.a

use := pkgb.b`

	module := regal.parse_module("p.rego", policy)
	refs := references.refs with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 2, "character": 10}
		with input.regal as module.regal

	refs == {{
		"uri": "file:///p.rego",
		"range": {"start": {"line": 6, "character": 7}, "end": {"line": 6, "character": 11}},
		"kind": references.kind_read,
	}}
}

test_references_import_not_hidden_by_variable_in_other_scope if {
	[tdp, module] := testing.at_cursor(`import data.pkgb@

r if {
	_ = [pkgb | some pkgb in input.a]
	pkgb.b
}`)

	refs := references.refs
		with input as tdp
		with data.workspace.parsed["file:///p.rego"] as module

	refs == {{
		"uri": "file:///p.rego",
		"range": {"start": {"line": 6, "character": 1}, "end": {"line": 6, "character": 5}},
		"kind": references.kind_read,
	}}
}
