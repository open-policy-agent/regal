package regal.rules.performance["with-outside-test-context_test"]

import rego.v2

import data.regal.ast

import data.regal.rules.performance["with-outside-test-context"] as rule

test_fail_with_used_outside_test if {
	r := rule.report with input as ast.policy(`
	allow if {
		not foo.deny with input as {}
	}
	`)

	r == {{
		"category": "performance",
		"description": "`with` used outside of test context",
		"level": "error",
		"location": {
			"col": 16,
			"file": "policy.rego",
			"row": 5,
			"end": {
				"col": 20,
				"row": 5,
			},
			"text": "\t\tnot foo.deny with input as {}",
		},
		"related_resources": [{
			"description": "documentation",
			"ref": "https://www.openpolicyagent.org/projects/regal/rules/performance/with-outside-test-context",
		}],
		"title": "with-outside-test-context",
	}}
}

test_success_with_used_in_test if {
	r := rule.report with input as ast.policy("test_foo_deny if not foo.deny with input as {}")

	r == set()
}

test_success_with_used_in_todo_test if {
	r := rule.report with input as ast.policy("todo_test_foo_deny if not foo.deny with input as {}")

	r == set()
}
