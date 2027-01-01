package regal.lsp.util.references

import rego.v2

import data.regal.ast
import data.regal.lsp.util.find
import data.regal.lsp.util.range
import data.regal.util

# METADATA
# description: |
#   References to the rule or function at the cursor, by bare name, full path or through an import.
#   A rule with more terms in its head, like found.vars[x], is found by the full path of its head.
#   When declarations are included, its heads in any file of the package are returned too.
# scope: document
rule_refs contains ref if {
	_rule_target

	name := regal.last(_rule_target)

	some file, module in _scope
	_rule_path(module.package.path, name) == _rule_target

	some rule in module.rules

	some var in _named_vars(rule, name)
	not _is_local(rule, var)
	_include_declaration or var != rule.head.ref[0]

	var == rule.head.ref[0] or not _imports_name(object.get(module, "imports", []), name)

	ref := {
		"uri": file,
		"range": range.parse(var.location),
		"kind": _kind_write_if(var == rule.head.ref[0]),
	}
}

# a rule with a longer path, like found.vars, is found by the static prefix of its heads and of the refs using it
rule_refs contains ref if {
	_rule_target

	some file, module in _scope
	package_path := _term_values(module.package.path)
	count(_rule_target) > count(package_path) + 1

	some rule in module.rules
	some [terms, is_head] in _ref_terms(rule)

	array.slice(_ref_path(package_path, terms), 0, count(_rule_target)) == _rule_target
	is_head or not _is_local(rule, terms[0])
	is_head or not _imports_name(object.get(module, "imports", []), terms[0].value)
	_include_declaration or not is_head

	ref := {
		"uri": file,
		"range": _name_range(terms[(count(_rule_target) - count(package_path)) - 1]),
		"kind": _kind_write_if(is_head),
	}
}

# the full path can be used from anywhere, the name is the term following the pkg
rule_refs contains ref if {
	_rule_target

	some [file, term, _] in _full_path_uses(_rule_target)

	ref := {
		"uri": file,
		"range": _name_range(term),
		"kind": kind_read,
	}
}

# a rule can be used through the import of its package, the name is the term following the import
rule_refs contains ref if {
	_rule_target

	some file, module in _scope
	some imp in module.imports

	# skips the rules of modules that cannot use the target through this import
	imp_path := _term_values(imp.path.value)
	count(imp_path) < count(_rule_target)
	array.slice(_rule_target, 0, count(imp_path)) == imp_path

	ident := ast.imported_identifier(imp)

	some rule in module.rules

	some node in ["head", "body", "else"]
	walk(rule[node], [_, value])

	value.type == "ref"
	value.value[0].value == ident
	not _is_local(rule, value.value[0])
	array.slice(_through_import(imp_path, value.value), 0, count(_rule_target)) == _rule_target

	ref := {
		"uri": file,
		"range": _name_range(value.value[count(_rule_target) - count(imp_path)]),
		"kind": kind_read,
	}
}

# a rule can be imported directly, the name is the last term of the import path
rule_refs contains ref if {
	_rule_target

	some file, module in _scope
	some imp in module.imports
	_term_values(imp.path.value) == _rule_target

	ref := {
		"uri": file,
		"range": range.parse(regal.last(imp.path.value).location),
		"kind": kind_read,
	}
}

rule_refs contains ref if {
	_rule_target

	some file, module in _scope
	some imp in module.imports
	_term_values(imp.path.value) == _rule_target
	not _renaming or not imp.alias

	ident := ast.imported_identifier(imp)

	some rule in module.rules

	some var in _uses_of(rule, ident)
	not _is_local(rule, var)

	ref := {
		"uri": file,
		"range": range.parse(var.location),
		"kind": kind_read,
	}
}

# on a var
_rule_target := path if {
	[var, rule_index] := find.var_at_position

	not _is_local(_module.rules[rule_index], var)

	var == _module.rules[rule_index].head.ref[0] or not _imports_name(object.get(_module, "imports", []), var.value)

	path := _rule_path(_module.package.path, var.value)
	_is_known_path(path)
}

_rule_target := path if {
	not find.var_at_position

	[rule, _] := find.rule_at_position

	some i, term in rule.head.ref
	i > 0
	range.contains_position(range.parse(term.location), input.params.position)

	path := _ref_path(_term_values(_module.package.path), array.slice(rule.head.ref, 0, i + 1))
	_is_known_path(path)
}

_rule_target := path if {
	some [_, terms, i] in _refs_at_cursor

	through_cursor := array.slice(terms, 0, i + 1)
	ast.static_prefix(through_cursor) == through_cursor

	path := _path_of(through_cursor)
	_is_known_path(path)
}

# on a use of a rule that is imported directly, like allow after import data.pkg.allow
_rule_target := path if {
	[var, rule_index] := find.var_at_position

	not _is_local(_module.rules[rule_index], var)
	var != _module.rules[rule_index].head.ref[0]

	some imp in _module.imports
	ast.imported_identifier(imp) == var.value
	not _renaming or not imp.alias

	path := _term_values(imp.path.value)
	_is_known_path(path)
}

_imports_name(imports, name) if {
	some imp in imports
	ast.imported_identifier(imp) == name
}

# refs with a name under the cursor, as [rule, ref terms, index of the name]
_refs_at_cursor contains [rule, ref.value, i] if {
	not find.var_at_position

	[rule, _] := find.rule_at_position

	walk(rule, [_, ref])

	ref.type == "ref"

	some i, term in ref.value
	i > 0
	range.contains_position(range.parse(term.location), input.params.position)
}

# true if a rule with this full path is defined in the workspace
_is_known_path(path) if {
	some [_, _, package_path, head_path] in _heads

	count(path) > count(package_path)
	array.slice(head_path, 0, count(path)) == path
}

_heads contains [file, rule, package_path, _ref_path(package_path, rule.head.ref)] if {
	some file, module in data.workspace.parsed

	package_path := _term_values(module.package.path)

	some rule in module.rules
}

_full_path_uses(path) := {[file, value.value[count(path) - 1], static] |
	some file, module in _scope
	some rule in module.rules
	some node in ["head", "body", "else"]

	walk(rule[node], [_, value])

	value.type == "ref"

	static := _term_values(ast.static_prefix(value.value))
	array.slice(static, 0, count(path)) == path
}

# the full path of a rule, as the values of its package path followed by its name
_rule_path(package_path, name) := array.flatten([_term_values(package_path), name])

_term_values(terms) := [term.value | some term in terms]

# the full path of a ref, as far as it is static, resolved from data, an import, or the package
_path_of(terms) := _term_values(ast.static_prefix(terms)) if terms[0].value == "data"

_path_of(terms) := _through_import(_term_values(imp.path.value), terms) if imp := min(_used_imports_of(terms[0]))

_path_of(terms) := _ref_path(_term_values(_module.package.path), terms) if {
	not terms[0].value in {"data", "input"}
	_used_imports_of(terms[0]) == set()

	_cursor_rule
	not _is_local(_cursor_rule, terms[0])
}

# the full path of a ref starting with an import name, as far as the ref is static
_through_import(imp_path, ref_terms) := array.concat(imp_path, [term.value |
	some term in util.rest(ast.static_prefix(ref_terms))
])

# true if the var is bound by a local declaration in a scope that it is in, which hides any rule, import or package
_is_local(rule, var) if ast.declarations_in_scope(rule, var) != set()

_ref_path(package_path, terms) := array.concat(package_path, _term_values(ast.static_prefix(terms)))

_ref_terms(rule) := {[rule.head.ref, true]} | {[value.value, false] |
	some node in ["head", "body", "else"]
	walk(rule[node], [_, value])

	value.type == "ref"
	value.value[0].type == "var"
}

# a name written as ["name"] has a range that includes the quotes, which a rename must not replace
_name_range(term) := {
	"start": {"line": term_range.start.line, "character": term_range.start.character + 1},
	"end": {"line": term_range.end.line, "character": term_range.end.character - 1},
} if {
	term_range := range.parse(term.location)
	term_range.end.character - term_range.start.character == count(term.value) + 2
} else := range.parse(term.location)
