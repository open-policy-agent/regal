# METADATA
# description: Prefer value in rule head
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/custom/prefer-value-in-head
package regal.rules.custom["prefer-value-in-head"]

import rego.v2

import data.regal.ast
import data.regal.config
import data.regal.result
import data.regal.util

report contains violation if {
	some rule in input.rules

	terms := regal.last(rule.body).terms

	terms[0].value[0].value in {"eq", "assign"}
	terms[1].type == "var"

	# var to inline — can be either the rule head key or value
	head_var_name := [rule.head[attribute].value |
		some attribute in ["value", "key"]

		rule.head[attribute].type == "var"
	][0]

	terms[1].value == head_var_name
	not {
		config.rules.custom["prefer-value-in-head"]["only-scalars"] == true
		not terms[2].type in _scalar_types
	}
	not terms[1].value in config.rules.custom["prefer-value-in-head"]["except-var-names"]
	_within_max_line_length(rule, head_var_name, terms[2].location)

	violation := result.fail(rego.metadata.chain(), result.location(terms[2]))
}

_within_max_line_length(rule, head_var_name, new_value_loc) if {
	row := util.to_location_row(rule.head.location)
	loc := util.to_location_object(new_value_loc)
	len := loc.end.col - loc.col

	(count(input.regal.file.lines[row - 1]) - count(head_var_name)) + len <= _max_line_length
}

default _max_line_length := 120

_max_line_length := config.rules.custom["prefer-value-in-head"]["max-line-length"]

_scalar_types contains type if some type in ast.scalar_types
_scalar_types contains "templatestring" if config.rules.custom["prefer-value-in-head"]["include-interpolated"] == true
