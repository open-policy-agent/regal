package regal.rules.imports["use-rego-v2_test"]

import rego.v2

import data.regal.ast
import data.regal.capabilities
import data.regal.config

import data.regal.rules.imports["use-rego-v2"] as rule

test_fail_missing_rego_v2_import if {
	r := rule.report with input as ast.policy(`foo if not foo`)
		with config.capabilities as capabilities.provided

	r == {{
		"category": "imports",
		"description": "Use `import rego.v2`",
		"related_resources": [{
			"description": "documentation",
			"ref": "https://www.openpolicyagent.org/projects/regal/rules/imports/use-rego-v2",
		}],
		"title": "use-rego-v2",
		"location": {
			"col": 1,
			"end": {
				"col": 8,
				"row": 1,
			},
			"file": "policy.rego",
			"row": 1,
			"text": "package policy",
		},
		"level": "error",
	}}
}

test_success_rego_v2_import if {
	r := rule.report with input as ast.policy(`import rego.v2
	foo if {
		not bar
	}`)
		with config.capabilities as capabilities.provided
	r == set()
}
