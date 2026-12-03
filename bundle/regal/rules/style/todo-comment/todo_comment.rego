# METADATA
# description: Avoid TODO and FIXME comments
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/style/todo-comment
package regal.rules.style["todo-comment"]

import rego.v2

import data.regal.ast
import data.regal.result

report contains violation if {
	some location in ast.comments_decoded

	regex.match(`(?i)^#\s*(todo|fixme)`, location.text)

	violation := result.fail(rego.metadata.chain(), result.with_text(location))
}
