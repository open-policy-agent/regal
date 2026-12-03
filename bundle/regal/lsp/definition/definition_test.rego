package regal.lsp.definition_test

import rego.v2

import data.regal.lsp.definition
import data.regal.lsp.testing

test_definition_is_the_first_of_many if {
	[tdp, modules] := testing.at_cursor_in({
		"file:///a.rego": `package p

use if allow@

allow if input.a`,
		"file:///b.rego": `package p

allow if input.b`,
	})

	resp := definition.result.response
		with input as object.union(tdp, {"method": "textDocument/definition"})
		with data.workspace.parsed as modules

	resp == {
		"uri": "file:///a.rego",
		"range": {"start": {"line": 4, "character": 0}, "end": {"line": 4, "character": 5}},
	}
}

test_definition_prefers_the_current_file if {
	[tdp, modules] := testing.at_cursor_in({
		"file:///a.rego": `package p

allow if input.a`,
		"file:///z.rego": `package p

use if allow@

allow if input.z`,
	})

	resp := definition.result.response
		with input as object.union(tdp, {"method": "textDocument/definition"})
		with data.workspace.parsed as modules

	resp == {
		"uri": "file:///z.rego",
		"range": {"start": {"line": 4, "character": 0}, "end": {"line": 4, "character": 5}},
	}
}

test_definition_is_null_without_a_definition if {
	[tdp, modules] := testing.at_cursor_in({"file:///a.rego": `package p

r if input.a@`})

	resp := definition.result.response
		with input as object.union(tdp, {"method": "textDocument/definition"})
		with data.workspace.parsed as modules

	resp == null
}
