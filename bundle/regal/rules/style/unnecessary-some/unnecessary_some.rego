# METADATA
# description: Unnecessary use of `some`
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/style/unnecessary-some
package regal.rules.style["unnecessary-some"]

import rego.v2

import data.regal.ast
import data.regal.result

report contains violation if {
	# No need to traverse rules here if we're not importing `in`
	ast.imports_keyword(ast.imports, "in")

	scalars := ast.scalar_types
	symbols := ast.found.symbols[_][_]

	symbols[0].type == "call"

	symbol := symbols[0].value

	symbol[0].value[0].value == "internal"
	symbol[1].type in scalars

	symbol[0].value[1].value == "member_2" or {
		symbol[0].value[1].value == "member_3"
		symbol[2].type in scalars
	}

	violation := result.fail(rego.metadata.chain(), result.location(symbols))
}
