# METADATA
# description: Use in to check for membership
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/idiomatic/use-in-operator
package regal.rules.idiomatic["use-in-operator"]

import rego.v2

import data.regal.ast
import data.regal.result

report contains violation if {
	terms := ast.found.expressions[_][_].terms

	terms[0].value[0].value in {"eq", "equal"}

	non_loop_terms := [[i + 1, term] |
		some i, term in array.slice(terms, 1, 3)
		not {
			term.type == "ref"
			ast.is_wildcard(regal.last(term.value))
		}
	]
	count(non_loop_terms) == 1

	[pos, term] := non_loop_terms[0]

	term.type in {"array", "boolean", "object", "null", "number", "set", "string", "var"} or {
		term.type == "ref"
		ast.static_ref(term.value)
	}

	# Use the non-loop term position to determine the
	# location of the loop term (3 is the count of terms)
	violation := result.fail(rego.metadata.chain(), result.location(terms[3 - pos]))
}
