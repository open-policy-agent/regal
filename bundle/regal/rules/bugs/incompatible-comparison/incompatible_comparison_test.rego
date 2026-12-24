package regal.rules.bugs["incompatible-comparison_test"]

import rego.v2

import data.regal.ast
import data.regal.capabilities
import data.regal.config
import data.regal.rules.bugs["incompatible-comparison"] as rule

test_count_compared_with_array if {
	r := rule.report with input as ast.policy(`allow if {
		count(input.items) == []
	}`)
		with config.capabilities as capabilities.provided

	r == {{
		"category": "bugs",
		"description": "count returns number, compared with array",
		"level": "error",
		"location": {
			"col": 3,
			"row": 4,
			"end": {"col": 27, "row": 4},
			"file": "policy.rego",
			"text": "\t\tcount(input.items) == []",
		},
		"related_resources": [{
			"description": "documentation",
			"ref": "https://www.openpolicyagent.org/projects/regal/rules/bugs/incompatible-comparison",
		}],
		"title": "incompatible-comparison",
	}}
}

test_incompatible_types if {
	every expr in [
		`[] == count(input.items)`,
		`count(input.items) != "0"`,
		`lower(input.name) == 42`,
		`split(input.name, ".") == ""`,
	] {
		r := rule.report with input as ast.policy($"allow if {expr}")
			with config.capabilities as capabilities.provided

		count(r) == 1
	}
}

test_nested_comparisons if {
	every policy in [
		`empty := count(input.items) == []`,
		`nonempty(items) := count(items) != []`,
		`allow if { empty := count(input.items) == []; empty }`,
		`result := {"empty": count(input.items) == []}`,
	] {
		r := rule.report with input as ast.policy(policy)
			with config.capabilities as capabilities.provided

		count(r) == 1
	}
}

test_ignored_comparisons if {
	every expr in [
		`count(input.items) == 0`,
		`lower(input.name) == "alice"`,
		`split(input.name, ".") == []`,
		`count(input.items) == input.expected`,
		`count(input.items) = []`,
		`count(input.items) < []`,
		`unknown(input.items) == []`,
		`object.get(input, "items", null) == []`,
	] {
		r := rule.report with input as ast.policy($"allow if {expr}")
			with config.capabilities as capabilities.provided

		r == set()
	}
}

test_missing_or_ambiguous_result if {
	every decl in [{}, {"result": "any<number, string>"}] {
		r := rule.report with input as ast.policy("allow if count(input.items) == []")
			with config.capabilities as {"builtins": {"count": {"decl": decl}}}

		r == set()
	}
}
