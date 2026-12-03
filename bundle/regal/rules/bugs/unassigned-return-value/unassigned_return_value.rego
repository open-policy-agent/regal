# METADATA
# description: Non-boolean return value unassigned
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/bugs/unassigned-return-value
package regal.rules.bugs["unassigned-return-value"]

import rego.v2

import data.regal.ast
import data.regal.config
import data.regal.result

report contains violation if {
	some expr
	terms := ast.found.expressions[_][expr].terms

	not expr.interpolated
	not expr.negated

	terms[0].type == "ref"

	ref_name := ast.ref_to_string(terms[0].value)
	ref_name in ast.builtin_names

	# special case as the "result" of print is ""
	ref_name != "print"

	config.capabilities.builtins[ref_name].decl.result != "boolean"

	# no violation if the return value is declared as the last function argument
	# see the function-arg-return rule for *that* violation
	not ast.function_ret_in_args(ref_name, terms)

	violation := result.fail(rego.metadata.chain(), result.location(terms[0]))
}
