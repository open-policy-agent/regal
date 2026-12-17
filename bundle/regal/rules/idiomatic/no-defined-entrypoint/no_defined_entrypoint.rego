# METADATA
# description: Missing entrypoint annotation
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/idiomatic/no-defined-entrypoint
package regal.rules.idiomatic["no-defined-entrypoint"]

import rego.v2

import data.regal.result

# METADATA
# description: |
#   collects `entrypoint: true` annotations from any given module
# scope: document
aggregate contains true if {
	some annotation in input.package.annotations
	annotation.entrypoint == true
} or {
	some rule in input.rules
	some annotation in rule.annotations
	annotation.entrypoint == true
}

# METADATA
# schemas:
#   - input: schema.regal.aggregate
aggregate_report contains violation if {
	not true in {agg | agg := input.aggregates_internal[_]["idiomatic/no-defined-entrypoint"][_]}

	violation := result.fail(rego.metadata.chain(), {})
}
