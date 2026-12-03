package regal.rules.idiomatic["use-strings-count_test"]

import rego.v2

import data.regal.ast
import data.regal.config

import data.regal.rules.idiomatic["use-strings-count"] as rule

test_fail_can_use_strings_count if {
	r := rule.report with input as ast.with_rego_v1(`x := count(indexof_n("foo", "o"))`)
		with config.capabilities as {"builtins": {"count": {}, "indexof_n": {}}}

	r == {{
		"category": "idiomatic",
		"description": "Use `strings.count`",
		"level": "error",
		"location": {
			"col": 6,
			"file": "policy.rego",
			"row": 5,
			"text": `x := count(indexof_n("foo", "o"))`,
			"end": {
				"col": 33,
				"row": 5,
			},
		},
		"related_resources": [{
			"description": "documentation",
			"ref": "https://www.openpolicyagent.org/projects/regal/rules/idiomatic/use-strings-count",
		}],
		"title": "use-strings-count",
	}}
}

test_has_notice_if_unmet_capability if {
	r := rule.notices with config.capabilities as {}

	r == {{
		"category": "idiomatic",
		"description": "Missing capability for built-in function `strings.count`",
		"level": "notice",
		"severity": "warning",
		"title": "use-strings-count",
	}}
}
