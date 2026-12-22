package regal.lsp.util.references_test

import rego.v2

import data.regal.lsp.testing
import data.regal.lsp.util.references

test_definitions_of_rules_by_name_and_path[name] if {
	some name, tc in {
		"bare name": {
			"policies": {"file:///a.rego": `package p

allow if input.a

use if allow@`},
			"expected": [["file:///a.rego", 2, 0, 5]],
		},
		"full path": {
			"policies": {
				"file:///a.rego": `package p

allow if input.a`,
				"file:///b.rego": `package q

use if data.p.allow@`,
			},
			"expected": [["file:///a.rego", 2, 0, 5]],
		},
	}

	[tdp, modules] := testing.at_cursor_in(tc.policies)

	defs := references.definitions
		with input as object.union(tdp, {"method": "textDocument/definition"})
		with data.workspace.parsed as modules

	defs == {{
		"uri": file,
		"range": {"start": {"line": line, "character": start}, "end": {"line": line, "character": end}},
	} |
		some [file, line, start, end] in tc.expected
	}
}

test_definitions_of_rules_through_imports[name] if {
	some name, tc in {
		"through alias": {
			"policies": {
				"file:///a.rego": `package p

allow if input.a`,
				"file:///b.rego": `package q

import data.p as r

use if r.allow@`,
			},
			"expected": [["file:///a.rego", 2, 0, 5]],
		},
		"imported directly": {
			"policies": {
				"file:///a.rego": `package p

allow if input.a`,
				"file:///b.rego": `package q

import data.p.allow

use if allow@`,
			},
			"expected": [["file:///a.rego", 2, 0, 5]],
		},
	}

	[tdp, modules] := testing.at_cursor_in(tc.policies)

	defs := references.definitions
		with input as object.union(tdp, {"method": "textDocument/definition"})
		with data.workspace.parsed as modules

	defs == {{
		"uri": file,
		"range": {"start": {"line": line, "character": start}, "end": {"line": line, "character": end}},
	} |
		some [file, line, start, end] in tc.expected
	}
}

test_definitions_of_rules_with_ref_heads[name] if {
	some name, tc in {
		"head with a dynamic part": {
			"policies": {
				"file:///a.rego": `package p

found.calls[x] := 1

found.vars[x] := 1`,
				"file:///b.rego": `package q

import data.p

use := p.found.vars@[_]`,
			},
			"expected": [["file:///a.rego", 4, 0, 5]],
		},
		"ref relative to the package": {
			"policies": {"file:///a.rego": `package p

a.b := 1

use := a.b@`},
			"expected": [["file:///a.rego", 2, 0, 1]],
		},
		"all heads": {
			"policies": {
				"file:///a.rego": `package p

allow if input.a

allow if input.b

use if allow@`,
				"file:///b.rego": `package p

allow if input.c`,
			},
			"expected": [["file:///a.rego", 2, 0, 5], ["file:///a.rego", 4, 0, 5], ["file:///b.rego", 2, 0, 5]],
		},
	}

	[tdp, modules] := testing.at_cursor_in(tc.policies)

	defs := references.definitions
		with input as object.union(tdp, {"method": "textDocument/definition"})
		with data.workspace.parsed as modules

	defs == {{
		"uri": file,
		"range": {"start": {"line": line, "character": start}, "end": {"line": line, "character": end}},
	} |
		some [file, line, start, end] in tc.expected
	}
}

test_definitions_of_imports_and_non_symbols[name] if {
	some name, tc in {
		"import": {
			"policies": {"file:///a.rego": `package p

import data.ext

use := ext@.a.b`},
			"expected": [["file:///a.rego", 2, 7, 15]],
		},
		"first term of a ref through import is the import": {
			"policies": {
				"file:///a.rego": `package p

f(x) := x`,
				"file:///b.rego": `package q

import data.p

use := p@.f(1)`,
			},
			"expected": [["file:///b.rego", 2, 7, 13]],
		},
		"declaration itself": {
			"policies": {"file:///a.rego": `package p

r if {
	x@ := input.a
}`},
			"expected": [],
		},
		"input": {
			"policies": {"file:///a.rego": `package p

r if {
	input.a
	input@.b
}`},
			"expected": [],
		},
	}

	[tdp, modules] := testing.at_cursor_in(tc.policies)

	defs := references.definitions
		with input as object.union(tdp, {"method": "textDocument/definition"})
		with data.workspace.parsed as modules

	defs == {{
		"uri": file,
		"range": {"start": {"line": line, "character": start}, "end": {"line": line, "character": end}},
	} |
		some [file, line, start, end] in tc.expected
	}
}

test_definitions_of_vars_in_refs[name] if {
	some name, tc in {
		"iteration var to the rule it iterates": {
			"policies": {
				"file:///a.rego": `package p

items := [1]`,
				"file:///b.rego": `package q

r if {
	some x@ in data.p.items
}`,
			},
			"expected": [["file:///a.rego", 2, 0, 5]],
		},
		"every var to the rule it iterates": {
			"policies": {
				"file:///a.rego": `package p

items := [1]`,
				"file:///b.rego": `package q

r if {
	every x@ in data.p.items {
		x > 0
	}
}`,
			},
			"expected": [["file:///a.rego", 2, 0, 5]],
		},
		"var in a ref to its declaration": {
			"policies": {"file:///a.rego": `package p

vars := [1]

r if {
	some i in [1]
	data.p.vars[i@]
}`},
			"expected": [["file:///a.rego", 5, 6, 7]],
		},
	}

	[tdp, modules] := testing.at_cursor_in(tc.policies)

	defs := references.definitions
		with input as object.union(tdp, {"method": "textDocument/definition"})
		with data.workspace.parsed as modules

	defs == {{
		"uri": file,
		"range": {"start": {"line": line, "character": start}, "end": {"line": line, "character": end}},
	} |
		some [file, line, start, end] in tc.expected
	}
}

test_definitions_of_names_that_could_be_more_than_one_thing[name] if {
	some name, tc in {
		"rule used as an index in a ref": {
			"policies": {"file:///a.rego": `package p

allow if input.a

r := input.a[allow@]`},
			"expected": [["file:///a.rego", 2, 0, 5]],
		},
		"rule not hidden by a variable in another scope": {
			"policies": {"file:///a.rego": `package p

x := 1

r if {
	_ = [x | some x in input.a]
	y := x@
}`},
			"expected": [["file:///a.rego", 2, 0, 1]],
		},
		"two imports with the same name": {
			"policies": {"file:///a.rego": `package p

import data.a.x
import data.b.x

r := x@.y`},
			"expected": [["file:///a.rego", 2, 7, 15]],
		},
	}

	[tdp, modules] := testing.at_cursor_in(tc.policies)

	defs := references.definitions
		with input as object.union(tdp, {"method": "textDocument/definition"})
		with data.workspace.parsed as modules

	defs == {{
		"uri": file,
		"range": {"start": {"line": line, "character": start}, "end": {"line": line, "character": end}},
	} |
		some [file, line, start, end] in tc.expected
	}
}

test_definitions_of_package_paths[name] if {
	some name, tc in {
		"path of a package": {
			"policies": {
				"file:///a.rego": `package p

r := data.q@`,
				"file:///b.rego": `package q

zed := 1`,
			},
			"expected": [],
		},
		"rule after the package segments of a ref": {
			"policies": {"file:///a.rego": `package p

allow := true

r := data.p.allow@`},
			"expected": [["file:///a.rego", 2, 0, 5]],
		},
		"package segment of a ref": {
			"policies": {"file:///a.rego": `package p

allow := true

r := data.p@.allow`},
			"expected": [],
		},
	}

	[tdp, modules] := testing.at_cursor_in(tc.policies)

	defs := references.definitions
		with input as object.union(tdp, {"method": "textDocument/definition"})
		with data.workspace.parsed as modules

	defs == {{
		"uri": file,
		"range": {"start": {"line": line, "character": start}, "end": {"line": line, "character": end}},
	} |
		some [file, line, start, end] in tc.expected
	}
}
