package regal.rules.bugs["with-override_test"]

import rego.v2

import data.regal.ast
import data.regal.rules.bugs["with-override"] as rule

test_fail_repeated_target if {
	r := rule.report with input as ast.policy(`
	test_example if {
		inobj := input
			with input.x as "bar"
			with input.x as "baz"
	}
	`)

	count(r) == 1
	r[_].location.text == "\t\t\twith input.x as \"baz\""
}

test_fail_scalar_ancestor if {
	r := rule.report with input as ast.policy(`
	test_example if {
		inobj := input
			with input as "foo"
			with input.x as "bar"
	}
	`)

	count(r) == 1
	r[_].location.text == "\t\t\twith input.x as \"bar\""
}

test_fail_non_adjacent_repeat_with_unknown_value if {
	r := rule.report with input as ast.policy(`
	test_example if {
		input with input.x as value with input.y as 1 with input.x as 2
	}
	`)

	count(r) == 1
}

test_fail_nested_scalar_ancestors if {
	r := rule.report with input as ast.policy(`
	test_example if {
		input with input.x as false with input.x.y as 1
		input with input.x as null with input.x.y as 1
		input with input.x as 42 with input.x.y.z as 1
	}
	`)

	count(r) == 3
}

test_pass_merge_and_unknown_value if {
	r := rule.report with input as ast.policy(`
	test_example if {
		input with input as {"x": 1} with input.x as 2
		input with input as [] with input.x as 2
		input with input as value with input.x as 2
	}
	`)

	r == set()
}

test_pass_distinct_paths_and_chains if {
	r := rule.report with input as ast.policy(`
	test_example if {
		input with input.x as 1 with input.xy as 2
		input with input.x as 2
	}
	`)

	r == set()
}

test_fail_descendant_then_ancestor if {
	r := rule.report with input as ast.policy(`
	test_example if {
		input with input.x.y as "a" with input.x as "b"
	}
	`)

	count(r) == 1
}

test_fail_inside_comprehension if {
	r := rule.report with input as ast.policy(`
	test_example if {
		values := [v | v := input with input.x.y as {} with input.x as value]
	}
	`)

	count(r) == 1
}

test_pass_different_roots if {
	r := rule.report with input as ast.policy(`
	test_example if {
		input with data.foo as 1 with input.foo as 2
		input with input as 1 with data.input.x as 2
		input with data.input.x as 1 with input as 2
		input with input.foo.x as 1 with data.foo as 2
	}
	`)

	r == set()
}
