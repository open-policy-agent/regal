package regal.lsp.util.references

import rego.v2

import data.regal.lsp.util.find
import data.regal.lsp.util.range
import data.regal.util

# METADATA
# description: |
#   where the symbol at input.params.position is defined: the heads of the rules that the ref at the cursor refers
#   to, the import of a name, or the declaration of a variable
# scope: document
definitions contains {"uri": file, "range": range.parse(rule.head.ref[0].location)} if {
	some [file, rule] in _rules_of_paths(_ref_paths)
}

definitions contains {"uri": input.params.textDocument.uri, "range": range.parse(_import.path.location)} if {
	_rules_of_paths(_ref_paths) == set()
	not find.import_at_position
	not find.import_alias_at_position
}

definitions contains {"uri": input.params.textDocument.uri, "range": range.parse(decl.location)} if {
	[decl, rule_index] := find.definition_at_position
	[var, _] := find.var_at_position

	decl != var

	_hides_rule(var, rule_index)
}

# the paths of the ref at the cursor, or of the bare name there, like data.regal.ast.rule_names
_ref_paths contains _path_of(terms) if {
	some [_, terms, i] in _refs_at_cursor

	not _is_package_path(_path_of(array.slice(terms, 0, i + 1)))
}

# what a loop var iterates, when the cursor is on where the var is declared
_ref_paths contains path if {
	[var, _] := find.var_at_position

	walk(_cursor_rule, [_, expr])

	domain := _domain_declaring(expr.terms, var)

	path := _path_of(object.get({"ref": domain.value}, domain.type, [domain]))
}

_ref_paths contains path if {
	[var, rule_index] := find.var_at_position

	not _is_local(_module.rules[rule_index], var)
	var != _module.rules[rule_index].head.ref[0]

	path := _path_of([var])
	_is_known_path(path)
}

# a variable hides a rule of the same name, unless it is only declared by being used in a ref
_hides_rule(var, rule_index) if _is_local(_module.rules[rule_index], var)

_hides_rule(var, _) if not _rule_named(var)

_rule_named(var) if _is_known_path(_path_of([var]))

_domain_declaring(terms, var) := regal.last(terms.symbols[0].value) if {
	var in array.slice(terms.symbols[0].value, 1, count(terms.symbols[0].value) - 1)
}

_domain_declaring(terms, var) := terms.domain if {
	some key in ["key", "value"]
	terms[key] == var
}

# the rules of all modules with a head that is the path or a part of it, or that the path is a part of
_rules_of_paths(paths) := {[file, rule] |
	some path in paths
	some [file, rule, package_path, head_path] in _heads

	count(path) > count(package_path)
	_overlap(head_path, path)
}

_is_package_path(path) if {
	some module in data.workspace.parsed
	path in util.all_paths(_term_values(module.package.path))
}

_overlap(head_path, path) if path in util.all_paths(head_path)

_overlap(head_path, path) if head_path in util.all_paths(path)
