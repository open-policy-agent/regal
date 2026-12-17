# METADATA
# description: Ambiguous metadata scope
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/idiomatic/ambiguous-scope
package regal.rules.idiomatic["ambiguous-scope"]

import rego.v2

import data.regal.ast
import data.regal.result
import data.regal.util

report contains violation if {
	some name, rules in ast.rules_by_name
	count(rules) > 1
	not startswith(name, "_") # don't report on internal rules

	rules_with_annotations := [rule |
		some rule in rules
		rule.annotations
	]

	# a single rule with a single annotation — that means it is also
	# has scope == rule as if it had a scope == document it would be seen
	# on each of the rules
	count(rules_with_annotations) == 1
	rule := rules_with_annotations[0]

	count(rule.annotations) == 1
	annotation := rule.annotations[0]

	# treat this as an exception for now — it's arguably an issue in itself
	# that an entrypoint can be scoped to "rule", as clearly that's not how
	# entrypoints work
	not annotation.entrypoint
	not { # explicit scope
		some i in numbers.range(
			util.to_location_object(annotation.location).row - 1,
			util.to_location_object(rule.head.location).row - 2,
		)
		startswith(input.regal.file.lines[i], "# scope:")
	}

	violation := result.fail(rego.metadata.chain(), result.location(annotation))
}
