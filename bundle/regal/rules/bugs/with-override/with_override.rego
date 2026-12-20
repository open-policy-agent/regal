# METADATA
# description: A later `with` overrides an earlier modifier in the same expression
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/bugs/with-override
package regal.rules.bugs["with-override"]

import rego.v2

import data.regal.ast
import data.regal.result

report contains violation if {
	chain := ast.found.expressions[_][_].with
	some i, earlier in chain
	some j, later in chain
	i < j

	target := earlier.target.value
	next_target := later.target.value
	_overrides(target, next_target, earlier.value.type)

	violation := result.fail(rego.metadata.chain(), result.location(later))
}

_overrides(target, next_target, _) if {
	ast.ref_value_equal(next_target, array.slice(target, 0, count(next_target)))
}

_overrides(target, next_target, value_type) if {
	value_type in ast.scalar_types
	ast.ref_value_equal(target, array.slice(next_target, 0, count(target)))
}
