# METADATA
# description: Unconditional assignment in rule body
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/style/unconditional-assignment
package regal.rules.style["unconditional-assignment"]

import rego.v2

import data.regal.result

report contains violation if {
	some rule in input.rules

	# There's going to be a few cases where more expressions
	# are in the body and it's still "unconditional", like e.g
	# a `print` call.. but let's keep it simple for now
	count(rule.body) == 1

	expr := rule.body[0]

	# `with` statements can't be moved to the rule head
	not expr.with
	not rule.else

	expr.terms[0].value[0].value in {"eq", "assign"}
	expr.terms[1].type == "var"

	some place in ["key", "value"]
	rule.head[place].value == expr.terms[1].value
	rule.head[place].type == "var"

	violation := result.fail(rego.metadata.chain(), result.infix_expr_location(expr.terms))
}
