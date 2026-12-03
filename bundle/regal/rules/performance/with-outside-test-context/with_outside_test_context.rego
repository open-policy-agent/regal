# METADATA
# description: '`with` used outside of test context'
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/performance/with-outside-test-context
package regal.rules.performance["with-outside-test-context"]

import rego.v2

import data.regal.ast
import data.regal.result

report contains violation if {
	some i, rule in input.rules
	not startswith(trim_prefix(rule.head.ref[0].value, "todo_"), "test_")

	_with := ast.found.expressions[i][_].with[_]
	loc := result.location(_with)

	violation := result.fail(rego.metadata.chain(), object.union(loc, {"location": {"end": {
		# only highlight 'with' itself
		"row": loc.location.row,
		"col": loc.location.col + 4,
	}}}))
}
