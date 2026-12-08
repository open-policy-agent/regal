package regal.lsp.util.references_test

import data.regal.lsp.testing
import data.regal.lsp.util.references

test_assigned_var_refs_only_in_its_own_scope[name] if {
	some name, tc in {
		"not the var of the same name in a comprehension": {
			"snippet": "r if {\n\tx@ := input.a\n\tx > 1\n\t_ = [x | some x in input.xs]\n}",
			"refs": {_write(3, 1), _read(4, 1)},
		},
		"in a comprehension, not the assignment of the same name outside of it": {
			"snippet": "r if {\n\tx := input.a\n\tx > 1\n\t_ = [x | x@ := input.xs[_]]\n}",
			"refs": {_read(5, 6), _write(5, 10)},
		},
		"not the var of the same name declared by every": {
			"snippet": "r if {\n\tx@ := input.a\n\tx > 1\n\tevery x in input.xs {\n\t\tx > 0\n\t}\n}",
			"refs": {_write(3, 1), _read(4, 1)},
		},
		"in the body, not the assignment of the same name in the else body": {
			"snippet": "r := x if {\n\tx@ := input.a\n} else := x if {\n\tx := input.b\n}",
			"refs": {_read(2, 5), _write(3, 1)},
		},
		"in the else body, not the assignment of the same name in the body": {
			"snippet": "r := x if {\n\tx := input.a\n} else := x if {\n\tx@ := input.b\n}",
			"refs": {_read(4, 10), _write(5, 1)},
		},
		"by unification, not the var of the same name in a comprehension": {
			"snippet": "r if {\n\tx@ = input.a\n\tx > 1\n\t_ = [x | some x in input.xs]\n}",
			"refs": {_write(3, 1), _read(4, 1)},
		},
	}

	[tdp, module] := testing.at_cursor(tc.snippet)
	refs := references.refs
		with input as object.union(tdp, {"params": {"context": {"includeDeclaration": true}}})
		with data.workspace.parsed["file:///p.rego"] as module

	refs == tc.refs
}

test_declared_var_refs_only_in_its_own_scope[name] if {
	some name, tc in {
		"some, not the var of the same name in a comprehension": {
			"snippet": "r if {\n\tsome x@ in input.a\n\tx > 1\n\t_ = [x | some x in input.xs]\n}",
			"refs": {_write(3, 6), _read(4, 1)},
		},
		"comprehension, not the assignment of the same name outside of it": {
			"snippet": "r if {\n\tx := input.a\n\tx > 1\n\t_ = [x | some x@ in input.xs]\n}",
			"refs": {_read(5, 6), _write(5, 15)},
		},
		"argument, not the var of the same name in a comprehension": {
			"snippet": "f(x@) if {\n\tx > 1\n\t_ = [x | some x in input.xs]\n}",
			"refs": {_write(2, 2), _read(3, 1)},
		},
		"comprehension, not the argument of the same name": {
			"snippet": "f(x) if {\n\tx > 1\n\t_ = [x | some x@ in input.xs]\n}",
			"refs": {_read(4, 6), _write(4, 15)},
		},
		"every, not the var of the same name in a nested comprehension": {
			"snippet": "r if {\n\tevery x@ in input.xs {\n\t\tx > 0\n\t\t_ = [x | some x in x.items]\n\t}\n}",
			"refs": {_write(3, 7), _read(4, 2)},
		},
	}

	[tdp, module] := testing.at_cursor(tc.snippet)
	refs := references.refs
		with input as object.union(tdp, {"params": {"context": {"includeDeclaration": true}}})
		with data.workspace.parsed["file:///p.rego"] as module

	refs == tc.refs
}

_write(line, character) := _var_ref(line, character, references.kind_write)

_read(line, character) := _var_ref(line, character, references.kind_read)

_var_ref(line, character, kind) := {
	"uri": "file:///p.rego",
	"range": {"start": {"line": line, "character": character}, "end": {"line": line, "character": character + 1}},
	"kind": kind,
}
