# METADATA
# description: Assignment can be deferred
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/performance/defer-assignment
package regal.rules.performance["defer-assignment"]

import rego.v2

import data.regal.ast
import data.regal.result

report contains violation if {
	some i, rule in input.rules
	some j, expr in rule.body

	next := rule.body[j + 1]
	not (next.terms.symbols or next.terms.domain or {
		next.terms[0].value[0].value in {"assign", "print", "walk"}
		next.terms[0].type == "ref"
	})

	[lhs, rhs] := ast.assignment_terms(expr.terms)

	not _ref_with_vars(rhs)
	every term in ast.find_term_vars(lhs) {
		not (ast.var_in_head(rule.head, term.value) or _var_in_expression(term.value, next))
	}

	violation := result.fail(rego.metadata.chain(), result.location(expr))
}

_ref_with_vars(node) if {
	node.type == "ref"
	array.slice(node.value, 1, 100)[_].type == "var"
}

_var_in_expression(value, expr) if {
	some where in ["terms", "with"]

	walk(expr[where], [_, node])

	node.value == value
	node.type == "var"
}
