# METADATA
# description: Avoid repeating package path in rule names
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/style/rule-name-repeats-package
package regal.rules.style["rule-name-repeats-package"]

import rego.v2

import data.regal.ast
import data.regal.result
import data.regal.util

# METADATA
# description: reports any location where a rule name repeats the package name
report contains violation if {
	some i, rule in input.rules

	strings.any_prefix_match(ast.rule_names_ordered[i], _possible_offending_prefixes)

	violation := result.fail(rego.metadata.chain(), result.location(rule.head.ref[0]))
}

_possible_path_component_combinations contains combination if {
	num_package_path_components := count(ast.package_path)

	some end in numbers.range(1, num_package_path_components)

	combination := array.slice(ast.package_path, num_package_path_components - end, num_package_path_components)
}

_possible_offending_prefixes contains concat("_", combination) if {
	some combination in _possible_path_component_combinations
}

_possible_offending_prefixes contains concat("", formatted_combination) if {
	some combination in _possible_path_component_combinations

	count(combination) > 1

	formatted_combination := array.flatten([combination[0], [formatted |
		some word in util.rest(combination)

		formatted := regex.replace(word, `^[a-z]`, upper(substring(word, 0, 1)))
	]])
}
