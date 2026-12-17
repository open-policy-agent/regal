# METADATA
# description: Variable name shadows built-in
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/bugs/var-shadows-builtin
package regal.rules.bugs["var-shadows-builtin"]

import rego.v2

import data.regal.ast
import data.regal.config
import data.regal.result

report contains violation if {
	builtin_namespaces := ast.builtin_namespaces

	var := ast.found.vars[_][_][_]

	var.value in builtin_namespaces
	not var.value in config.rules.bugs["var-shadows-builtin"]["except-names"]

	violation := result.fail(rego.metadata.chain(), result.location(var))
}
