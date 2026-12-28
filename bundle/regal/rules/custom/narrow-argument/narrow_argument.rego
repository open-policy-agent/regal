# METADATA
# description: Function argument can be narrowed
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/custom/narrow-argument
package regal.rules.custom["narrow-argument"]

import rego.v2

import data.regal.ast
import data.regal.config
import data.regal.result
import data.regal.util

report contains violation if {
	some name, arg
	refs := _args_refs[name][arg]

	narrowed := _narrow(refs)
	indices := _args_indices[name]

	not _arg_used_whole(indices, arg)

	location := result.location(_first_named_arg_location(indices, arg))
	violation := result.fail(rego.metadata.chain(), object.union(
		location,
		{"description": _message(count(refs), arg, narrowed)},
	))
}

_message(1, arg, name) := $"Argument {arg} only referenced as {name}, value passed can be narrowed"

_message(position, arg, name) := message if {
	position > 1
	message := $"Argument {arg} always referenced by a common prefix, value passed can be narrowed to {name}"
}

_narrow(refs) := ast.ref_to_string(_to_terms(arr)) if {
	count(refs) == 1

	arr := util.any_set_item(refs)

	count(arr) > 1
	not _nested(arr)
}

_narrow(refs) := ast.ref_to_string(_to_terms(prefix)) if {
	count(refs) > 1

	prefix := util.longest_prefix(refs)

	count(prefix) > 1
	not _nested(prefix)
}

_first_named_arg_location(indices, name) := [arg.location |
	some rule_index in indices
	some arg in input.rules[rule_index].head.args

	arg.value == name
	arg.type == "var"
][0]

# the argument is used whole when its var appears in the head or body of the rule,
# other than as the head of a ref, which is what `x.y` or `x[y]` parse to
_arg_used_whole(indices, name) if {
	some i in indices

	walk(input.rules[i], [path, node])

	node.type == "var"
	node.value == name

	array.slice(path, 0, 2) != ["head", "args"]
	not _ref_head(input.rules[i], path)
}

_ref_head(rule, path) if {
	array.slice(path, count(path) - 2, count(path)) == ["value", 0]
	object.get(rule, array.slice(path, 0, count(path) - 2), {}).type == "ref"
}

_args_refs[name][arg] contains ref if {
	some name, arg
	ref := _functions[name][_].args_refs[arg][_]
}

_args_indices[name] contains _functions[name][_].rule_index if some name

_functions[name] contains {"rule_index": i, "args_refs": args_refs} if {
	some i
	args := input.rules[i].head.args

	variable_args := {arg.value |
		some arg in args
		arg.type == "var"
		not startswith(arg.value, "$")
		not arg.value in config.rules.custom["narrow-argument"]["exclude-args"]
	}

	# we don't care for functions without named variable arguments
	variable_args != []

	args_refs := {arg: ref_vals |
		arg := ast.found.refs[i][_].value[0].value
		arg in variable_args
		ref_vals := {vals |
			some j
			ast.found.refs[i][j].value[0].value == arg

			ref := ast.found.refs[i][j].value
			vals := [term.value | some term in array.slice(ref, 0, _first_var_pos(ref))]
		}
	}

	name := ast.ref_to_string(input.rules[i].head.ref)
}

_first_var_pos(ref) := pos if {
	pos := [i |
		some i, term in ref
		term.type == "var"
		i > 0
	][0]
} else := count(ref)

_to_terms(arr) := [{"type": type, "value": item} |
	some item in arr
	type := type_name(item)
	type in {"number", "string"}
]

_nested(arr) if {
	some item in arr
	not type_name(item) in ast.scalar_types
}

_var_outside_args(i, args) if {
	some name in args
	ast.var_in_head(input.rules[i].head, name) or {
		walk(input.rules[i].body, [_, node])
		node.type == "var"
		node.value == name
	}
}
