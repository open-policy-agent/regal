# METADATA
# description: |
#   Helper package for semantictokens that returns function argument references and declarations
# schemas:
#   - input:        schema.regal.lsp.common
#   - input.params: schema.regal.lsp.textdocument
package regal.lsp.semantictokens.vars.function_args

import rego.v2

import data.regal.ast
import data.regal.util

# METADATA
# description: Get the module from workspace
module := data.workspace.parsed[input.params.textDocument.uri]

# METADATA
# description: Extract function argument declarations
result contains token if {
	modifier := bits.lsh(1, 0)
	some rule in module.rules
	some arg in rule.head.args
	arg.type == "var"

	arg_loc := util.to_location_object(arg.location)

	token := {
		"line": arg_loc.row - 1,
		"col": arg_loc.col - 1,
		"length": arg_loc.end.col - arg_loc.col,
		"type": 1,
		"modifiers": modifier,
	}
}

# METADATA
# description: Extract variable references in function calls
result contains token if {
	modifier := bits.lsh(1, 2)
	some rule in module.rules
	some rule_index

	rule.head.args

	arg_names := ast.function_arg_names(rule)

	call := ast.found.calls[rule_index][_]
	some arg in array.slice(call, 1, 100)

	arg.type == "var"
	arg.value in arg_names

	arg_loc := util.to_location_object(arg.location)

	token := {
		"line": arg_loc.row - 1,
		"col": arg_loc.col - 1,
		"length": arg_loc.end.col - arg_loc.col,
		"type": 1,
		"modifiers": modifier,
	}
}

# METADATA
# description: Extract variable references in call expressions
result contains token if {
	modifier := bits.lsh(1, 2)
	some rule in module.rules
	arg_names := ast.function_arg_names(rule)
	walk(rule.body, [_, expr])

	some term in expr.terms
	term.type == "call"

	some arg in term.value
	arg.type == "var"

	arg.value in arg_names

	arg_loc := util.to_location_object(arg.location)

	token := {
		"line": arg_loc.row - 1,
		"col": arg_loc.col - 1,
		"length": arg_loc.end.col - arg_loc.col,
		"type": 1,
		"modifiers": modifier,
	}
}
