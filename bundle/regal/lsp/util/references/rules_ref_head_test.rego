package regal.lsp.util.references_test

import rego.v2

import data.regal.lsp.testing
import data.regal.lsp.util.references

test_rule_with_ref_head_found_from_the_cursor[name] if {
	some name, tc in {
		"later term of a head": {
			"snippet": `found.vars@[x] := 1

found.calls[x] := 1

use := data.p.found.vars[1]`,
			"expected": [[2, 6, 10, references.kind_write], [6, 20, 24, references.kind_read]],
		},
		"later term of a ref using it": {
			"snippet": `found.vars[x] := 1

found.calls[x] := 1

use := found.vars@[1]`,
			"expected": [[2, 6, 10, references.kind_write], [6, 13, 17, references.kind_read]],
		},
		"quoted name": {
			"snippet": `found["vars"@] := 1

use := data.p.found.vars`,
			"expected": [[2, 7, 11, references.kind_write], [4, 20, 24, references.kind_read]],
		},
		"without the declarations": {
			"include": false,
			"snippet": `found.vars@[x] := 1

use := data.p.found.vars[1]`,
			"expected": [[4, 20, 24, references.kind_read]],
		},
	}

	[tdp, module] := testing.at_cursor(tc.snippet)

	refs := references.refs
		with input as object.union(tdp, {"params": {"context": {"includeDeclaration": object.get(tc, "include", true)}}})
		with data.workspace.parsed["file:///p.rego"] as module

	refs == {{
		"uri": "file:///p.rego",
		"range": {"start": {"line": line, "character": start}, "end": {"line": line, "character": end}},
		"kind": kind,
	} |
		some [line, start, end, kind] in tc.expected
	}
}

test_rule_with_ref_head_not_found_from_the_cursor[name] if {
	some name, tc in {
		"first term hidden by a local": {
			"snippet": `found.vars[x] := 1

r if {
	found := input.a
	found.vars@[1]
}`,
			"expected": [],
		},
		"field after a dynamic term": {
			"snippet": `found := {"a": {"y": 1}}

r := data.p.found[x].y@`,
			"expected": [],
		},
		"dynamic term is the variable, not the rule": {
			"snippet": `found.vars[x@] := 1 if x := input.a

use := data.p.found.vars[1]`,
			"expected": [[2, 11, 12, references.kind_read], [2, 22, 23, references.kind_write]],
		},
	}

	[tdp, module] := testing.at_cursor(tc.snippet)

	refs := references.refs
		with input as object.union(tdp, {"params": {"context": {"includeDeclaration": true}}})
		with data.workspace.parsed["file:///p.rego"] as module

	refs == {{
		"uri": "file:///p.rego",
		"range": {"start": {"line": line, "character": start}, "end": {"line": line, "character": end}},
		"kind": kind,
	} |
		some [line, start, end, kind] in tc.expected
	}
}
