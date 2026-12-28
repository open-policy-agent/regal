# METADATA
# description: Use `some` to declare output variables
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/idiomatic/use-some-for-output-vars
package regal.rules.idiomatic["use-some-for-output-vars"]

import rego.v2

import data.regal.ast
import data.regal.result
import data.regal.util

report contains violation if {
	some rule_index, term
	ast.found.vars[rule_index].ref[term]

	not startswith(term.value, "$")
	not term.value in ast.imported_identifiers
	not term.value in ast.rule_names
	not {
		some kind in ["some", "somein"]
		some var in ast.found.vars[rule_index][kind]
		var.value == term.value
	}

	not ast.is_in_local_scope(rule_index, term.location, term.value)

	rule := input.rules[rule_index]

	walk(rule, [path, term.location])

	not _var_in_ref_head_declared(path[0], rule_index, term.value)
	not _var_in_comprehension_body(path, term.value, rule)

	violation := result.fail(rego.metadata.chain(), result.location(term))
}

_var_in_comprehension_body(path, value, rule) if {
	some parent_path in array.reverse(util.all_paths(path))

	node := object.get(rule, parent_path, {})

	node.type in {"arraycomprehension", "objectcomprehension", "setcomprehension"}

	walk(node.value.body, [_, term])

	term.type == "var"
	term.value == value
}

_var_in_ref_head_declared("head", rule_index, value) if ast.found.vars[rule_index]["some"][_].value == value
