# METADATA
# description: Iteration in top-level assignment
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/bugs/top-level-iteration
package regal.rules.bugs["top-level-iteration"]

import rego.v2

import data.regal.ast
import data.regal.result

report contains violation if {
	some i
	input.rules[i].head.value.type == "ref"
	rule := input.rules[i]

	# skip if vars in the ref head
	every term in array.slice(rule.head.ref, 1, 100) {
		term.type != "var"
	}

	some term in array.slice(rule.head.value.value, 1, 100)

	term.type == "var"

	name := term.value
	name != "input"

	not name in ast.identifiers
	not name in ast.function_arg_names(rule)
	not {
		walk(rule.body, [_, node])
		node.type == "var"
		node.value == name
	}
	violation := result.fail(rego.metadata.chain(), result.location(rule.head))
}
