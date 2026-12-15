# METADATA
# description: Test asserts nothing
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/testing/asserting-nothing
package regal.rules.testing["asserting-nothing"]

import rego.v2

import data.regal.ast
import data.regal.config
import data.regal.result

report contains violation if {
	some rule in ast.tests

	rule.head.value == true or {
		rule.head.value.type == "boolean"
		rule.head.value.value == true
	}

	not rule.else

	declarations := [declared |
		some expr in rule.body
		declared := _declared(expr.terms)
	]

	count(declarations) == count(rule.body)

	names := {var.value | some declared in declarations; walk(declared, [_, var]); var.type == "var"}

	_self_contained(rule.body, names, config.builtin_names, ast.identifiers)

	violation := result.fail(rego.metadata.chain(), result.location(rule.head))
}

_declared(terms) := [terms[1]] if ast.is_assignment(terms[0])

_declared(terms) := array.flatten([_symbol_vars(symbol) | some symbol in terms.symbols]) if terms.symbols

_symbol_vars(symbol) := [symbol] if symbol.type != "call"

_symbol_vars(symbol) := array.slice(symbol.value, 1, count(symbol.value) - 1) if symbol.type == "call"

_self_contained(body, declared, builtins, identifiers) if {
	operators := {operator | walk(body, [_, node]); operator := _operator(node)}

	every operator in operators {
		name := ast.ref_to_string(operator.value)

		name in builtins
		not name in identifiers
		not operator.value[0].value in identifiers
	}

	used := {var.value | walk(body, [_, var]); var.type == "var"; not ast.is_wildcard(var)}

	(used - declared) - {operator.value[0].value | some operator in operators} == set()
}

_operator(node) := node.value[0] if node.type == "call"

_operator(node) := node.terms[0] if is_array(node.terms)
