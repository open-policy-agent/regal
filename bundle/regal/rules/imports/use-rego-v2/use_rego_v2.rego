# METADATA
# description: Use `import rego.v2`
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/imports/use-rego-v2
package regal.rules.imports["use-rego-v2"]

import rego.v2

import data.regal.ast
import data.regal.capabilities
import data.regal.result

# METADATA
# description: Missing capability for `import rego.v2`
# custom:
#   severity: none
notices contains result.notice(rego.metadata.chain()) if not capabilities.has_rego_v2_import

report contains violation if {
	not ast.imports_has_path(ast.imports, ["rego", "v2"])

	violation := result.fail(rego.metadata.chain(), result.location(input.package))
}
