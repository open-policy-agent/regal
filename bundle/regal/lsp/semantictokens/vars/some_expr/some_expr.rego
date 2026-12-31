# METADATA
# description: |
#   Helper package for semantictokens that returns variable references and declarations in 'some' keyword domains
# schemas:
#   - input:        schema.regal.lsp.common
#   - input.params: schema.regal.lsp.textdocument
package regal.lsp.semantictokens.vars.some_expr

import rego.v2

import data.regal.ast
import data.regal.util

# METADATA
# description: Get the module from workspace
module := data.workspace.parsed[input.params.textDocument.uri]

# METADATA
# description: Extract variable declarations from bare some keyword domain
result contains token if {
	modifiers := bits.lsh(1, 0)

	some rule_index
	declared_vars := ast.found.vars[rule_index]["some"]

	some var in declared_vars

	var_loc := util.to_location_object(var.location)

	token := {
		"line": var_loc.row - 1,
		"col": var_loc.col - 1,
		"length": var_loc.end.col - var_loc.col,
		"type": 1,
		"modifiers": modifiers,
	}
}

# METADATA
# description: Extract variable definitions from some-in keyword domain
result contains token if {
	modifiers := bits.lsh(1, 1)

	some rule_index
	declared_vars := ast.found.vars[rule_index].somein

	some var in declared_vars

	var_loc := util.to_location_object(var.location)

	token := {
		"line": var_loc.row - 1,
		"col": var_loc.col - 1,
		"length": var_loc.end.col - var_loc.col,
		"type": 1,
		"modifiers": modifiers,
	}
}

# METADATA
# description: Extract variable references in some keyword domains
result contains token if {
	modifiers := bits.lsh(1, 2)

	some var in _some_var_refs

	var_loc := util.to_location_object(var.location)

	token := {
		"line": var_loc.row - 1,
		"col": var_loc.col - 1,
		"length": var_loc.end.col - var_loc.col,
		"type": 1,
		"modifiers": modifiers,
	}
}

_some_var_refs contains var if {
	some rule_index, startpoint in _some_start_points
	some context in {"somein", "some"}

	declared_vars := ast.found.vars[rule_index][context]
	first_some_row := min(object.keys(startpoint))

	some row, expr
	_rule_exprs[rule_index][row][expr]
	row > first_some_row

	declared_var_names := {term.value | some term in declared_vars}

	some var in ast.find_term_vars(expr)

	var.value in declared_var_names
	not var in declared_vars
}

_some_start_points[rule_index][row] contains some_var if {
	some rule_index
	some context in {"somein", "some"}

	# regal ignore:prefer-some-in-iteration
	declared_vars := ast.found.vars[rule_index][context]

	some some_var in declared_vars
	row := to_number(substring(
		some_var.location, 0,
		indexof(some_var.location, ":"),
	))
}

_rule_exprs[rule_index][row] contains expr if {
	some rule_index
	expr := module.rules[rule_index].body[_]

	row := to_number(substring(expr.location, 0, indexof(
		expr.location,
		":",
	)))
}
