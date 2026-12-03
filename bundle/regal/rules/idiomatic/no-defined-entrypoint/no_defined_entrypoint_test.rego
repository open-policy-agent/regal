package regal.rules.idiomatic["no-defined-entrypoint_test"]

import rego.v2

import data.regal.rules.idiomatic["no-defined-entrypoint"] as rule

test_aggregate_entrypoints if {
	module := regal.parse_module("policy.rego", `
# METADATA
# entrypoint: true
package p

# METADATA
# entrypoint: true
allow := false`)

	aggregate := rule.aggregate with input as module
	aggregate == {true}
}

test_fail_no_entrypoint_defined if {
	violation := {{
		"category": "idiomatic",
		"description": "Missing entrypoint annotation",
		"level": "error",
		"related_resources": [{
			"description": "documentation",
			"ref": "https://www.openpolicyagent.org/projects/regal/rules/idiomatic/no-defined-entrypoint",
		}],
		"title": "no-defined-entrypoint",
	}}

	r1 := rule.aggregate_report with input.aggregates_internal as {}
	r1 == violation

	r2 := rule.aggregate_report with input.aggregates_internal as {"p.rego": {}}
	r2 == violation

	r3 := rule.aggregate_report with input.aggregates_internal as {"p.rego": {"other/rule": {true}}}
	r3 == violation
}

test_success_single_entrypoint_defined if {
	r := rule.aggregate_report with input.aggregates_internal as {
		"p.rego": {
			"idiomatic/no-defined-entrypoint": {true},
		},
	}

	r == set()
}

test_success_multiple_entrypoints_defined if {
	r := rule.aggregate_report with input.aggregates_internal as {
		"p.rego": {
			"idiomatic/no-defined-entrypoint": {true},
		},
		"q.rego": {
			"idiomatic/no-defined-entrypoint": {true},
		},
	}

	r == set()
}
