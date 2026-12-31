package regal.lsp.rename_test

import rego.v2

import data.regal.lsp.rename

test_rename_arg_cross_file if {
	policy_a := `package shared

greet(name) := msg if {
	msg := sprintf("hello, %s", [name])
}`
	policy_b := `package shared

greet(name) := msg if {
	count(name) > 50
	msg := sprintf("hi %s", [name])
}`

	module_a := regal.parse_module("a.rego", policy_a)
	module_b := regal.parse_module("b.rego", policy_b)
	resp := rename.result.response with data.workspace.parsed as {
		"file:///a.rego": module_a,
		"file:///b.rego": module_b,
	}
		with input.params.textDocument.uri as "file:///a.rego"
		with input.params.position as {"line": 2, "character": 6}
		with input.params.newName as "user"
		with input.regal as module_a.regal
		with input.method as "textDocument/rename"

	resp == {"changes": {
		"file:///a.rego": {
			{"newText": "user", "range": {"start": {"line": 2, "character": 6}, "end": {"line": 2, "character": 10}}},
			{"newText": "user", "range": {"start": {"line": 3, "character": 30}, "end": {"line": 3, "character": 34}}},
		},
		"file:///b.rego": {
			{"newText": "user", "range": {"start": {"line": 2, "character": 6}, "end": {"line": 2, "character": 10}}},
			{"newText": "user", "range": {"start": {"line": 3, "character": 7}, "end": {"line": 3, "character": 11}}},
			{"newText": "user", "range": {"start": {"line": 4, "character": 26}, "end": {"line": 4, "character": 30}}},
		},
	}}
}

test_rename_some_var_single_file if {
	policy := `package p

list_admins contains admin if {
	some user in input.users
	user.role == "admin"
	admin := user.name
}`

	module := regal.parse_module("p.rego", policy)
	resp := rename.result.response with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 3, "character": 6}
		with input.params.newName as "u"
		with input.regal as module.regal
		with input.method as "textDocument/rename"

	resp == {"changes": {"file:///p.rego": {
		{"newText": "u", "range": {"start": {"line": 3, "character": 6}, "end": {"line": 3, "character": 10}}},
		{"newText": "u", "range": {"start": {"line": 4, "character": 1}, "end": {"line": 4, "character": 5}}},
		{"newText": "u", "range": {"start": {"line": 5, "character": 10}, "end": {"line": 5, "character": 14}}},
	}}}
}

test_rename_no_match if {
	policy := `package p

foo := 42`

	module := regal.parse_module("p.rego", policy)
	resp := rename.result.response with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 2, "character": 11}
		with input.params.newName as "x"
		with input.regal as module.regal
		with input.method as "textDocument/rename"

	resp == null
}

test_rename_every_var if {
	policy := `package p

r if {
	every k, v in input.items {
		k > 0
		v.active
	}
}`

	module := regal.parse_module("p.rego", policy)
	resp := rename.result.response with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 3, "character": 7}
		with input.params.newName as "key"
		with input.regal as module.regal
		with input.method as "textDocument/rename"

	resp == {"changes": {"file:///p.rego": {
		{"newText": "key", "range": {"start": {"line": 3, "character": 7}, "end": {"line": 3, "character": 8}}},
		{"newText": "key", "range": {"start": {"line": 4, "character": 2}, "end": {"line": 4, "character": 3}}},
	}}}
}

test_rename_comprehension_var if {
	policy := `package p

r := result if {
	result := [x |
		some x in input.items
		x > 0
	]
}`

	module := regal.parse_module("p.rego", policy)
	resp := rename.result.response with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 4, "character": 7}
		with input.params.newName as "item"
		with input.regal as module.regal
		with input.method as "textDocument/rename"

	resp == {"changes": {"file:///p.rego": {
		{"newText": "item", "range": {"start": {"line": 3, "character": 12}, "end": {"line": 3, "character": 13}}},
		{"newText": "item", "range": {"start": {"line": 4, "character": 7}, "end": {"line": 4, "character": 8}}},
		{"newText": "item", "range": {"start": {"line": 5, "character": 2}, "end": {"line": 5, "character": 3}}},
	}}}
}

test_rename_rule_cross_file if {
	policy_a := `package rules

allow if input.admin

allow if is_root

is_root if input.user == "root"`
	policy_b := `package app

import data.rules
import data.rules as r

x if rules.allow

y if r.allow

z if data.rules.allow`
	policy_c := `package other

allow if true`
	policy_d := `package imports

import data.rules.allow
import data.rules.allow as a

r if allow

s if a`

	module_a := regal.parse_module("a.rego", policy_a)
	resp := rename.result.response with data.workspace.parsed as {
		"file:///a.rego": module_a,
		"file:///b.rego": regal.parse_module("b.rego", policy_b),
		"file:///c.rego": regal.parse_module("c.rego", policy_c),
		"file:///d.rego": regal.parse_module("d.rego", policy_d),
	}
		with input.params.textDocument.uri as "file:///a.rego"
		with input.params.position as {"line": 2, "character": 1}
		with input.params.newName as "permit"
		with input.regal as module_a.regal
		with input.method as "textDocument/rename"

	resp == {"changes": {
		"file:///a.rego": {
			{"newText": "permit", "range": {"start": {"line": 2, "character": 0}, "end": {"line": 2, "character": 5}}},
			{"newText": "permit", "range": {"start": {"line": 4, "character": 0}, "end": {"line": 4, "character": 5}}},
		},
		"file:///b.rego": {
			{"newText": "permit", "range": {"start": {"line": 5, "character": 11}, "end": {"line": 5, "character": 16}}},
			{"newText": "permit", "range": {"start": {"line": 7, "character": 7}, "end": {"line": 7, "character": 12}}},
			{"newText": "permit", "range": {"start": {"line": 9, "character": 16}, "end": {"line": 9, "character": 21}}},
		},
		# a direct import is renamed, but the alias of one, and its uses, are not
		"file:///d.rego": {
			{"newText": "permit", "range": {"start": {"line": 2, "character": 18}, "end": {"line": 2, "character": 23}}},
			{"newText": "permit", "range": {"start": {"line": 3, "character": 18}, "end": {"line": 3, "character": 23}}},
			{"newText": "permit", "range": {"start": {"line": 5, "character": 5}, "end": {"line": 5, "character": 10}}},
		},
	}}
}

test_rename_new_name[new_name] if {
	policy := `package rules

allow if input.admin`
	module := regal.parse_module("p.rego", policy)

	some new_name, valid in {
		"x1": true,
		"allow_all": true,
		"_private": true,
		"Allow": true,
		"": false,
		"a b": false,
		"a.b": false,
		"1a": false,
		"_": false,
		"if": false,
		"package": false,
		"input": false,
	}

	result := rename.result with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 2, "character": 1}
		with input.params.newName as new_name
		with input.regal as module.regal
		with input.method as "textDocument/rename"

	_renamed(result, new_name, valid)
}

_renamed(result, new_name, true) if result.response == {"changes": {"file:///p.rego": {{
	"newText": new_name,
	"range": {"start": {"line": 2, "character": 0}, "end": {"line": 2, "character": 5}},
}}}}

# an invalid name is answered with an error only, never with a response too
_renamed(result, _, false) if {
	result.error
	not "response" in object.keys(result)
}

test_rename_package[from] if {
	policy_a := `package foo.bar

allow if input.a`
	policy_b := `package app

import data.foo.bar
import data.foo.bar as baz

x if bar.allow

y if baz.allow

z if data.foo.bar.allow`

	policies := {"file:///a.rego": policy_a, "file:///b.rego": policy_b}
	modules := {file: regal.parse_module(file, src) | some file, src in policies}

	some from, position in {
		"package line": ["file:///a.rego", 0, 13],
		"import": ["file:///b.rego", 2, 17],
		"aliased import": ["file:///b.rego", 3, 17],
	}

	module_at_position := modules[position[0]]
	resp := rename.result.response with data.workspace.parsed as modules
		with input.params.textDocument.uri as position[0]
		with input.params.position as {"line": position[1], "character": position[2]}
		with input.params.newName as "qux"
		with input.regal as module_at_position.regal
		with input.method as "textDocument/rename"

	# the alias, and the uses of it, are left as they are
	resp == {"changes": {
		"file:///a.rego": {
			{"newText": "qux", "range": {"start": {"line": 0, "character": 12}, "end": {"line": 0, "character": 15}}},
		},
		"file:///b.rego": {
			{"newText": "qux", "range": {"start": {"line": 2, "character": 16}, "end": {"line": 2, "character": 19}}},
			{"newText": "qux", "range": {"start": {"line": 3, "character": 16}, "end": {"line": 3, "character": 19}}},
			{"newText": "qux", "range": {"start": {"line": 5, "character": 5}, "end": {"line": 5, "character": 8}}},
			{"newText": "qux", "range": {"start": {"line": 9, "character": 14}, "end": {"line": 9, "character": 17}}},
		},
	}}
}

test_rename_package_with_sub_packages if {
	policies := {
		"file:///a.rego": "package p\n\nallow if input.a",
		"file:///b.rego": "package p.sub\n\nallow if input.b\n\nconf.a := 1",
		"file:///c.rego": "package p.sub.deep\n\nallow if input.c",
		"file:///d.rego": `package app

import data.p.sub
import data.p.sub as s
import data.p.sub.allow

a if sub.allow
b if s.allow
c if data.p.sub.allow
d := data.p.sub
e if data.p.sub.deep.allow
f := data["p"].sub
g if data.pp.allow
h if data.p.unknown
i if data.p.sub.unknown
j if data.p.sub.conf.unknown`,
		"file:///e.rego": "package pp\n\nallow if input.e",
	}
	modules := {file: regal.parse_module(file, src) | some file, src in policies}

	resp := rename.result.response with data.workspace.parsed as modules
		with input.params.textDocument.uri as "file:///a.rego"
		with input.params.position as {"line": 0, "character": 8}
		with input.params.newName as "q"
		with input.regal as modules["file:///a.rego"].regal
		with input.method as "textDocument/rename"

	resp == {"changes": {
		"file:///a.rego": {
			{"newText": "q", "range": {"start": {"line": 0, "character": 8}, "end": {"line": 0, "character": 9}}},
		},
		"file:///b.rego": {
			{"newText": "q", "range": {"start": {"line": 0, "character": 8}, "end": {"line": 0, "character": 9}}},
		},
		"file:///c.rego": {
			{"newText": "q", "range": {"start": {"line": 0, "character": 8}, "end": {"line": 0, "character": 9}}},
		},
		"file:///d.rego": {
			{"newText": "q", "range": {"start": {"line": 2, "character": 12}, "end": {"line": 2, "character": 13}}},
			{"newText": "q", "range": {"start": {"line": 3, "character": 12}, "end": {"line": 3, "character": 13}}},
			{"newText": "q", "range": {"start": {"line": 4, "character": 12}, "end": {"line": 4, "character": 13}}},
			{"newText": "q", "range": {"start": {"line": 8, "character": 10}, "end": {"line": 8, "character": 11}}},
			{"newText": "q", "range": {"start": {"line": 9, "character": 10}, "end": {"line": 9, "character": 11}}},
			{"newText": "q", "range": {"start": {"line": 10, "character": 10}, "end": {"line": 10, "character": 11}}},
			{"newText": "q", "range": {"start": {"line": 11, "character": 11}, "end": {"line": 11, "character": 12}}},
		},
	}}
}

test_rename_package_sub_package_through_parent_import if {
	policies := {
		"file:///a.rego": "package foo.bar\n\nallow if input.a",
		"file:///b.rego": "package foo.bar.sub\n\nallow if input.b",
		"file:///c.rego": `package app

import data.foo
import data.foo as f

x if foo.bar.sub.allow
y if f.bar.sub.allow
z := foo.bar.sub
q := foo["bar"].sub
r := data.foo["bar"].sub
u if foo.bar.unknown
v if foo.bar.sub.unknown`,
	}
	modules := {file: regal.parse_module(file, src) | some file, src in policies}

	resp := rename.result.response with data.workspace.parsed as modules
		with input.params.textDocument.uri as "file:///a.rego"
		with input.params.position as {"line": 0, "character": 13}
		with input.params.newName as "qux"
		with input.regal as modules["file:///a.rego"].regal
		with input.method as "textDocument/rename"

	resp == {"changes": {
		"file:///a.rego": {
			{"newText": "qux", "range": {"start": {"line": 0, "character": 12}, "end": {"line": 0, "character": 15}}},
		},
		"file:///b.rego": {
			{"newText": "qux", "range": {"start": {"line": 0, "character": 12}, "end": {"line": 0, "character": 15}}},
		},
		"file:///c.rego": {
			{"newText": "qux", "range": {"start": {"line": 5, "character": 9}, "end": {"line": 5, "character": 12}}},
			{"newText": "qux", "range": {"start": {"line": 6, "character": 7}, "end": {"line": 6, "character": 10}}},
			{"newText": "qux", "range": {"start": {"line": 7, "character": 9}, "end": {"line": 7, "character": 12}}},
			{"newText": "qux", "range": {"start": {"line": 8, "character": 10}, "end": {"line": 8, "character": 13}}},
			{"newText": "qux", "range": {"start": {"line": 9, "character": 15}, "end": {"line": 9, "character": 18}}},
		},
	}}
}

test_rename_package_with_quoted_name if {
	policies := {
		"file:///a.rego": "package foo[\"b-r\"]\n\nallow if input.a",
		"file:///b.rego": "package foo[\"b\\u002dr\"].sub\n\nimport data.foo[\"b-r\"] as b\n\nallow if b.allow",
	}
	modules := {file: regal.parse_module(file, src) | some file, src in policies}

	resp := rename.result.response with data.workspace.parsed as modules
		with input.params.textDocument.uri as "file:///a.rego"
		with input.params.position as {"line": 0, "character": 13}
		with input.params.newName as "bar"
		with input.regal as modules["file:///a.rego"].regal
		with input.method as "textDocument/rename"

	resp == {"changes": {
		"file:///a.rego": {
			{"newText": "bar", "range": {"start": {"line": 0, "character": 13}, "end": {"line": 0, "character": 16}}},
		},
		"file:///b.rego": {
			{"newText": "bar", "range": {"start": {"line": 0, "character": 13}, "end": {"line": 0, "character": 21}}},
			{"newText": "bar", "range": {"start": {"line": 2, "character": 17}, "end": {"line": 2, "character": 20}}},
		},
	}}
}

test_rename_import_not_supported[name] if {
	policy := `package p

import data.ext

x := ext.y`
	module := regal.parse_module("p.rego", policy)

	some name, position in {"path": [2, 14], "use": [4, 7]}

	resp := rename.result.response with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": position[0], "character": position[1]}
		with input.params.newName as "zap"
		with input.regal as module.regal
		with input.method as "textDocument/rename"

	resp == null
}

test_rename_invalid_new_name_is_an_error[new_name] if {
	policy := `package rules

allow if input.admin`
	module := regal.parse_module("p.rego", policy)

	some new_name, message in {
		"": `"" is not a valid identifier`,
		"a b": `"a b" is not a valid identifier`,
		"a.b": `"a.b" is not a valid identifier`,
		"1a": `"1a" is not a valid identifier`,
		"if": `"if" is reserved in Rego and can't be used as a name`,
		"input": `"input" is reserved in Rego and can't be used as a name`,
	}

	result := rename.result with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 2, "character": 1}
		with input.params.newName as new_name
		with input.regal as module.regal
		with input.method as "textDocument/rename"

	not "response" in object.keys(result)
	result.error == {"code": -32602, "message": message}
}

test_rename_valid_new_name_is_not_an_error if {
	policy := `package rules

allow if input.admin`
	module := regal.parse_module("p.rego", policy)

	result := rename.result with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 2, "character": 1}
		with input.params.newName as "allow_all"
		with input.regal as module.regal
		with input.method as "textDocument/rename"

	not result.error
}

test_rename_assign_var_leaves_vars_of_same_name_in_other_scopes if {
	policy := `package p

r := x if {
	x := input.a
	ys := [x | some x in input.xs]
	count(ys) > x
} else := x if {
	x := input.b
}`

	module := regal.parse_module("p.rego", policy)
	resp := rename.result.response with data.workspace.parsed["file:///p.rego"] as module
		with input.params.textDocument.uri as "file:///p.rego"
		with input.params.position as {"line": 3, "character": 1}
		with input.params.newName as "y"
		with input.regal as module.regal
		with input.method as "textDocument/rename"

	resp == {"changes": {"file:///p.rego": {
		{"newText": "y", "range": {"start": {"line": 2, "character": 5}, "end": {"line": 2, "character": 6}}},
		{"newText": "y", "range": {"start": {"line": 3, "character": 1}, "end": {"line": 3, "character": 2}}},
		{"newText": "y", "range": {"start": {"line": 5, "character": 13}, "end": {"line": 5, "character": 14}}},
	}}}
}
