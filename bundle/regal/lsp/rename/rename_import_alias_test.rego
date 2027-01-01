package regal.lsp.rename_test

import rego.v2

import data.regal.lsp.rename

test_rename_import_alias[from] if {
	policy := `package p

import data.ext as f
import input.x as g

x := f.y if g.f

y := [f | some f in g]

fn(f) := f.y`

	module := regal.parse_module("p.rego", policy)

	some from, position in {"alias": [2, 19], "use": [5, 5]}

	resp := rename.result.response with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": position[0], "character": position[1]}
		with input.params.newName as "foo"
		with input.regal as module.regal
		with input.method as "textDocument/rename"

	resp == {"changes": {"file:///p.rego": _edits({[2, 19, 20], [5, 5, 6]})}}
}

test_rename_import_alias_of_name_in_workspace[name] if {
	policy_a := `package rules

allow if input.admin`
	policy_b := `package app

import data.rules as r
import data.rules.allow as a
import data.rules.allow as allow

x if r.allow

y if a

z if allow`

	module_b := regal.parse_module("b.rego", policy_b)

	some name, [alias, use] in {
		"package": [[2, 21, 22], [6, 5, 6]],
		"rule": [[3, 27, 28], [8, 5, 6]],
		"rule with alias same as its name": [[4, 27, 32], [10, 5, 10]],
	}

	resp := rename.result.response with data.workspace.parsed as {
		"file:///a.rego": regal.parse_module("a.rego", policy_a),
		"file:///b.rego": module_b,
	}
		with input.params.textDocument.uri as "file:///b.rego"
		with input.params.position as {"line": use[0], "character": use[1]}
		with input.params.newName as "foo"
		with input.regal as module_b.regal
		with input.method as "textDocument/rename"

	resp == {"changes": {"file:///b.rego": _edits({alias, use})}}
}

test_rename_leaves_import_alias_same_as_name[name] if {
	policy_a := `package rules

allow if input.admin`
	policy_b := `package app

import data.rules as rules
import data.rules.allow as allow

x if rules.allow

y if allow`

	module_a := regal.parse_module("a.rego", policy_a)

	some name, [in_a, in_b] in {
		"package": [[0, 8, 13], {[2, 12, 17], [3, 12, 17]}],
		"rule": [[2, 0, 5], {[3, 18, 23], [5, 11, 16]}],
	}

	resp := rename.result.response with data.workspace.parsed as {
		"file:///a.rego": module_a,
		"file:///b.rego": regal.parse_module("b.rego", policy_b),
	}
		with input.params.textDocument.uri as "file:///a.rego"
		with input.params.position as {"line": in_a[0], "character": in_a[1]}
		with input.params.newName as "foo"
		with input.regal as module_a.regal
		with input.method as "textDocument/rename"

	resp == {"changes": {"file:///a.rego": _edits({in_a}), "file:///b.rego": _edits(in_b)}}
}

test_rename_rule_with_name_of_import_alias if {
	policy := `package p

import data.ext as f

f if input.a`

	module := regal.parse_module("p.rego", policy)
	resp := rename.result.response with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 4, "character": 0}
		with input.params.newName as "foo"
		with input.regal as module.regal
		with input.method as "textDocument/rename"

	resp == {"changes": {"file:///p.rego": _edits({[4, 0, 1]})}}
}

_edits(ranges) := {edit |
	some [line, start, end] in ranges

	edit := {
		"newText": "foo",
		"range": {"start": {"line": line, "character": start}, "end": {"line": line, "character": end}},
	}
}
