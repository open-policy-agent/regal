# METADATA
# description: Use raw strings for regex patterns
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/idiomatic/non-raw-regex-pattern
package regal.rules.idiomatic["non-raw-regex-pattern"]

import rego.v2

import data.regal.ast
import data.regal.result
import data.regal.util

report contains violation if {
	some term in ast.regexp.found.literals

	startswith(util.to_location_object(term.location).text, `"`)

	violation := result.fail(rego.metadata.chain(), result.location(term))
}
