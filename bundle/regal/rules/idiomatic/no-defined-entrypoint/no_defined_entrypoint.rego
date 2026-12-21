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
#   note that this rule has no interest in where it finds documented
#   entrypoints, only that there is at least one, hence why we simply
#   aggregate nothing but `true` when we find one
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
	# if we don't find a single `true` in our aggregates, we have a violation
	not true in {agg | agg := input.aggregates_internal[_]["idiomatic/no-defined-entrypoint"][_]}

	violation := result.fail(rego.metadata.chain(), {})
}
