# METADATA
# description: Rule defined unconditionally alongside default definition
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/bugs/impossible-default
package regal.rules.bugs["impossible-default"]

import rego.v2

import data.regal.ast
import data.regal.result

report contains violation if {
	some name, rules in ast.rules_by_name
	count(rules) > 1

	some i, rule in rules
	rule.default == true
	simple_name := count(rule.head.ref) == 1

	some j, other in rules
	i != j
	not other.body
	not other.default
	not other.else
	simple_name or {
		every term in array.slice(other.head.ref, 1, 100) {
			term.type in {"string", "number", "boolean", "null"}
		}
	}
	not other.head.args or {
		every arg in other.head.args {
			arg.type == "var"
		}

		count({arg.value | some arg in other.head.args}) == count(other.head.args)
	}
	ast.is_constant(other.head.value)

	violation := result.fail(rego.metadata.chain(), result.location(rule))
}
