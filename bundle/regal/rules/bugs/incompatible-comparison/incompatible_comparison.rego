# METADATA
# description: Comparison with an incompatible built-in return type
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/bugs/incompatible-comparison
package regal.rules.bugs["incompatible-comparison"]

import rego.v2

import data.regal.ast
import data.regal.config
import data.regal.result

_concrete_types := ast.scalar_types | {"array", "object", "set"}

report contains violation if {
	some calls in ast.found.calls
	some terms in calls

	terms[0].value[0].value in {"equal", "neq"}
	count(terms[0].value) == 1

	some i in [1, 2]
	call := terms[i]
	call.type == "call"
	literal := terms[3 - i]
	literal.type in _concrete_types

	ref_name := ast.ref_to_string(call.value[0].value)
	ref_name in ast.builtin_names

	# Collection declarations include element types, e.g. array[string].
	declared := config.capabilities.builtins[ref_name].decl.result
	return_type := regex.split(`[\[<]`, declared)[0]
	return_type in _concrete_types
	return_type != literal.type

	message := $"{ref_name} returns {return_type}, compared with {literal.type}"
	location := result.ranged_location_between(terms[1], terms[2])
	violation := result.fail(rego.metadata.chain(), object.union(location, {"description": message}))
}
