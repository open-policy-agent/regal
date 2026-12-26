package all_violations

import rego.v1

with_override if {
	input.foo with input as 0 with input.foo as true
}
