# METADATA
# description: Common functions for finding AST elements at a given position
# schemas:
#   - input: schema.regal.lsp.common
package regal.lsp.util.find

import rego.v2

import data.regal.ast
import data.regal.lsp.util.range
import data.regal.util

# METADATA
# description: |
#   find the function argument at the given position, if any, either where it is declared
#   or where it is used in the rule
# schemas:
#   - input.params: schema.regal.lsp.textdocumentposition
arg_at_position := [term, rule_index] if {
	[var, rule_index] := var_at_position

	not startswith(var.value, "$")

	args := data.workspace.parsed[input.params.textDocument.uri].rules[rule_index].head.args

	walk(args, [_, term])

	term.value == var.value
	term.type == "var"
}

# METADATA
# description: find the variable at input.params.position, and the index of its rule, if any
# schemas:
#   - input.params: schema.regal.lsp.textdocumentposition
var_at_position := [var, rule_index] if {
	[rule, rule_index] := rule_at_position

	walk(rule, [_, var])

	var.type == "var"
	range.contains_position(range.parse(var.location), input.params.position)
}

# METADATA
# description: find the variable declared by assignment at input.params.position, if any
# schemas:
#   - input.params: schema.regal.lsp.textdocumentposition
assign_var_at_position := [var, rule_index] if {
	[var, rule_index] := var_at_position

	not startswith(var.value, "$")

	ast.found.vars[rule_index].assign[_].value == var.value
}

# METADATA
# description: find the rule at input.params.position if any
# schemas:
#   - input.params: schema.regal.lsp.textdocumentposition
rule_at_position := [rule, rule_index] if {
	some rule_index, rule in data.workspace.parsed[input.params.textDocument.uri].rules

	range.contains_position(range.parse(rule.location), input.params.position)
}

# METADATA
# description: find the package whose name is at input.params.position, if any
# schemas:
#   - input.params: schema.regal.lsp.textdocumentposition
package_at_position := pkg if {
	pkg := data.workspace.parsed[input.params.textDocument.uri].package

	range.contains_position(range.spanning(pkg.path), input.params.position)
}

# METADATA
# description: find the import statement at input.params.position, if any
# schemas:
#   - input.params: schema.regal.lsp.textdocumentposition
import_at_position := imp if {
	some imp in data.workspace.parsed[input.params.textDocument.uri].imports

	range.contains_position(range.parse(imp.path.location), input.params.position)
}

# METADATA
# description: |
#   find the import statement at input.params.position, if the position is on its alias.
# schemas:
#   - input.params: schema.regal.lsp.textdocumentposition
import_alias_at_position := imp if {
	some imp in data.workspace.parsed[input.params.textDocument.uri].imports

	range.contains_position(alias_range(imp), input.params.position)
}

# METADATA
# description: |
#   the range of the alias of an import in the current file, if it has one.
#   The alias has no location in the AST, so it is found in the text following the import path.
alias_range(imp) := {
	"start": {"line": path_end.line, "character": start},
	"end": {"line": path_end.line, "character": start + count(imp.alias)},
} if {
	path_end := range.parse(imp.path.location).end

	rest := substring(input.regal.file.lines[path_end.line], path_end.character, -1)
	start := path_end.character + count(regex.find_n(`^\s+as\s+`, rest, 1)[0])
}

# METADATA
# description: |
#   find the declaration of the variable at the given position, and the index of its rule, if any. This is the
#   variable itself where it is declared, or else the nearest declaration before it, or the first one after it.
# schemas:
#   - input.params: schema.regal.lsp.textdocumentposition
declaration_at_position := [ast.declaration_of(rule, var), rule_index] if {
	[var, rule_index] := var_at_position

	rule := data.workspace.parsed[input.params.textDocument.uri].rules[rule_index]
}

# METADATA
# description: |
#   find where the variable at the given position gets its value, and the index of its rule, if any.
#   This is the declaration, except for `some var` or a variable with none, where it is the first use in scope.
# schemas:
#   - input.params: schema.regal.lsp.textdocumentposition
definition_at_position := [declaration, rule_index] if {
	[declaration, rule_index] := declaration_at_position

	not declaration in ast.found.vars[rule_index].some
} else := [min(referenced)[2], rule_index] if {
	[var, rule_index] := var_at_position

	[rule, _] := rule_at_position
	declared_by := _declared_by(rule, var)
	from := _from(rule, var)

	referenced := [[pos[0], pos[1], term] |
		some kind in ["ref", "term", "assign"]
		some term in ast.found.vars[rule_index][kind]
		term.value == var.value
		_declared_by(rule, term) == declared_by
		not _in_other_comprehension(rule_index, term.location, var.location)

		pos := _start(term.location)
		pos >= from
	]
}

# METADATA
# description: |
#   find the `some`-declared variable the variable at the given position is declared by, if any.
# schemas:
#   - input.params: schema.regal.lsp.textdocumentposition
some_var_at_position := [var, rule_index] if {
	[var, rule_index] := declaration_at_position

	some kind in ["some", "somein"]
	var in ast.found.vars[rule_index][kind]
}

# METADATA
# description: |
#   find the `every`-declared variable the variable at the given position is declared by, if any.
# schemas:
#   - input.params: schema.regal.lsp.textdocumentposition
every_var_at_position := [var, every_terms] if {
	[var, rule_index] := declaration_at_position

	some every_terms in ast.found.every[rule_index]
	some kind in ["key", "value"]
	var == every_terms[kind]
}

# METADATA
# description: |
#   find the variable declared inside a comprehension that the variable at the given position is declared by,
#   if any.
# schemas:
#   - input.params: schema.regal.lsp.textdocumentposition
comprehension_var_at_position := [var, comp] if {
	[var, rule_index] := declaration_at_position

	some comp in ast.found.comprehensions[rule_index]
	var in _comp_declared_vars(comp.value.body)
}

_comp_declared_vars(body) := [term |
	some expr in body
	some symbol in expr.terms.symbols
	some term in array.slice(symbol.value, 1, 100)
	term.type == "var"
	not startswith(term.value, "$")
]

default _declared_by(_, _) := null

_declared_by(rule, var) := ast.declaration_of(rule, var)

default _from(_, _) := [0, 0]

_from(rule, var) := _start(ast.declaration_of(rule, var).location)

_start(location) := [pos.line, pos.character] if pos := range.parse(location).start

_in_other_comprehension(rule_index, use_location, var_location) if {
	some comp in ast.found.comprehensions[rule_index]

	comp_location := util.to_location_no_text(comp.location)
	util.contains_location(comp_location, util.to_location_no_text(use_location))
	not util.contains_location(comp_location, util.to_location_no_text(var_location))
}
