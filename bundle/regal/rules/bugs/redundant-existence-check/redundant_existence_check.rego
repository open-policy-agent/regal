# METADATA
# description: Redundant existence check
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/bugs/redundant-existence-check
package regal.rules.bugs["redundant-existence-check"]

import rego.v2

import data.regal.ast
import data.regal.result

# METADATA
# description: check rule bodies for redundant existence checks
report contains violation if {
	some rule_index, expr_index
	expr := _naked_ref_exprs[rule_index][expr_index]

	some adjacent in [-1, 1]
	some term in _body_exprs[rule_index][expr_index + adjacent].terms

	term.type == "ref"
	ast.is_terms_subset(expr.terms.value, term.value)

	violation := result.fail(rego.metadata.chain(), result.ranged_from_ref(expr.terms.value))
}

# METADATA
# description: |
#   check for redundant existence checks of function args in function bodies
#   note: this only scans "top level" expressions in the function body, and not
#   e.g. those nested inside of comprehensions, every bodies, etc.. while this
#   would certainly be possible, the cost does not justify the benefit, as it's
#   quite unlikely that existence checks are found there
report contains violation if {
	some rule in ast.functions

	arg_vars := {term.value |
		some term in rule.head.args
		term.type == "var"
	}

	some expr in rule.body

	not expr.negated
	expr.terms.type == "var"
	expr.terms.value in arg_vars

	violation := result.fail(rego.metadata.chain(), result.location(expr.terms))
}

# METADATA
# description: check for redundant existence checks in rule head
report contains violation if {
	some rule_index, exprs in _naked_ref_exprs
	some expr_index, expr in exprs
	some rule_head_terms in _head_ref_terms[rule_index]

	ast.is_terms_subset(expr.terms.value, rule_head_terms)

	violation := result.fail(rego.metadata.chain(), result.ranged_from_ref(expr.terms.value))
}

# all top-level expressions in the module's rule bodies
_body_exprs[rule_index][expr_index] := expr if {
	some rule_index, rule in input.rules
	not rule.else

	some expr_index, expr in rule.body
	not expr.with
	not expr.negated
}

# a "naked" ref expression is a lone reference being the only
# element in the expression, for example a line like `data.x.y`
_naked_ref_exprs[rule_index][expr_index] := expr if {
	some rule_index, exprs in _body_exprs
	some expr_index, expr in exprs

	expr.terms.type == "ref"
	ast.static_ref(expr.terms)
}

# collect direct rule head value references, e.g.
# `my_rule := input.x`
_head_ref_terms[rule_index] contains rule.head.value.value if {
	some rule_index, rule in input.rules

	rule.head.value.type == "ref"
}

# collect nested rule head key and value references, e.g.
# `my_rule := {"key": input.x.y}` or `report contains [data.a.b]`
_head_ref_terms[rule_index] contains node.value if {
	some rule_index, rule in input.rules
	some where in ["key", "value"]

	# costly walk with path expensive to try and backtrack our position
	# to determine if the ref is nested inside of a comprehension or an
	# interpolation, in which case we need to back off
	walk(rule.head[where].value, [path, node])

	node.type == "ref"
	regal.last(path) != "terms"

	every part in path {
		part != "body" # likely inside comprehension
		part != "parts" # template string
	}
}
