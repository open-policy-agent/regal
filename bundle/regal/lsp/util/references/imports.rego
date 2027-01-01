package regal.lsp.util.references

import rego.v2

import data.regal.ast
import data.regal.lsp.util.find
import data.regal.lsp.util.range

# METADATA
# description: |
#   References to the import at the cursor within the same file, i.e. every use of its identifier.
#   When renaming, only that of an alias, as an import without one is named by its path.
_import_refs contains ref if {
	_renamed_alias_range or not _renaming
	not _rule_target

	_import.path.value[0].value in {"input", "data"}
	identifier := ast.imported_identifier(_import)

	some rule in _module.rules

	some var in _uses_of(rule, identifier)
	not _is_local(rule, var)

	ref := {
		"uri": input.params.textDocument.uri,
		"range": range.parse(var.location),
		"kind": kind_read,
	}
}

_import_refs contains ref if {
	not _renaming
	not _rule_target

	_include_declaration

	ref := {
		"uri": input.params.textDocument.uri,
		"range": range.parse(_import.path.location),
		"kind": kind_write,
	}
}

_import_refs contains ref if {
	not _rule_target

	ref := {
		"uri": input.params.textDocument.uri,
		"range": _renamed_alias_range,
		"kind": kind_write,
	}
}

_renamed_alias_range := find.alias_range(_import) if {
	_renaming

	not find.import_at_position
}

_uses_of(rule, name) := [var |
	some var in _named_vars(rule, name)
	var != rule.head.ref[0]
]

_named_vars(rule, name) := [var |
	walk(rule, [_, var])

	[var.type, var.value] == ["var", name]
]

_import := find.import_at_position

_import := find.import_alias_at_position

_import := min(_used_imports_of(var)) if [var, _] := find.var_at_position

_used_imports_of(term) := {imp |
	_cursor_rule
	not _is_local(_cursor_rule, term)

	some imp in _module.imports
	imp.path.value[0].value in {"input", "data"}
	ast.imported_identifier(imp) == term.value
}
