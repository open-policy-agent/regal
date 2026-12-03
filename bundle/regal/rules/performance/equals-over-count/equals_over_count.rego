# METADATA
# description: Prefer direct use of `==`/`!=` over `count` to check for empty collections
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/performance/equals-over-count
package regal.rules.performance["equals-over-count"]

import rego.v2

import data.regal.ast
import data.regal.result

report contains violation if {
	some calls in ast.found.calls
	some call in calls

	# count(x) == 0
	# count(x) != 0
	# count(x) > 0
	call[0].value[0].value in {"equal", "neq", "gt"}
	call[1].type == "call"
	call[1].value[0].value[0].value == "count"
	call[2].value == 0

	violation := result.fail(rego.metadata.chain(), result.ranged_location_between(call[1], call[2]))
}
