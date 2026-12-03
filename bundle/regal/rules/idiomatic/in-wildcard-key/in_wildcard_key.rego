# METADATA
# description: Unnecessary wildcard key
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/idiomatic/in-wildcard-key
package regal.rules.idiomatic["in-wildcard-key"]

import rego.v2

import data.regal.ast
import data.regal.result

# some _, v in input
report contains violation if {
	some symbols
	ast.found.symbols[_][symbols][0].type == "call"

	symbol := symbols[0]

	symbol.value[0].value[0].value == "internal"
	symbol.value[0].value[1].value == "member_3"

	startswith(symbol.value[1].value, "$")
	symbol.value[1].type == "var"

	violation := result.fail(rego.metadata.chain(), result.location(symbol.value[1]))
}
