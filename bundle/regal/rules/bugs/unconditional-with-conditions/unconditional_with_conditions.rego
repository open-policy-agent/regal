# METADATA
# description: Rule defined unconditionally alongside conditional definitions
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/bugs/unconditional-with-conditions
package regal.rules.bugs["unconditional-with-conditions"]

import rego.v2

import data.regal.ast
import data.regal.result

report contains violation if {
	some definitions in _single_value_definitions

	# at least one definition decides its value based on conditions...
	definitions[true]

	# ...and at least one is defined unconditionally
	some rule in definitions[false]
	_unconditional(rule)

	violation := result.fail(rego.metadata.chain(), result.location(rule.head))
}

_single_value_definitions[name][_has_conditions(rule)] contains rule if {
	some name, rules in ast.rules_by_name
	some rule in rules

	# a head with a key and no value is multi-value
	rule.head.value

	not rule.default

	# skip dynamic ref heads, as `p[x] := v` generates a collection
	ast.static_ref(rule.head.ref)
}

# `body` is omitted from the AST rather than empty on a definition written
# without `if`. The default is what keeps such a definition in the group, rather
# than having the function be undefined for it and the whole entry dropped.
default _has_conditions(_) := false

_has_conditions(rule) if rule.body

# whether a definition without conditions answers for every input
_unconditional(rule) if {
	not rule.else

	# a non-constant value can itself be undefined, and the conditional
	# definitions are then not pointless at all: in
	#
	#   allow := input.override
	#   allow := false if not input.override
	#
	# the second definition is what answers when the first is undefined
	ast.is_constant(rule.head.value)

	not rule.head.args or {
		# a function definition only catches everything when every argument is a
		# distinct variable. `f("a") := 1` has no body, but applies only to the argument
		# "a", so it leaves the other definitions in the set doing real work. Repeating
		# a name — `f(x, x)` — is a constraint too, so the names must be distinct
		every arg in rule.head.args {
			arg.type == "var"
		}

		count({arg.value | some arg in rule.head.args}) == count(rule.head.args)
	}
}
