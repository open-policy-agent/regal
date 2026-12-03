# METADATA
# description: |
#   the code lens provider decides where code lenses should be placed in the given input file
# schemas:
#   - input:        schema.regal.lsp.common
#   - input.params: schema.regal.lsp.completion
package regal.lsp.codelens

import rego.v2

import data.regal.ast
import data.regal.result
import data.regal.util

import data.regal.lsp.client
import data.regal.lsp.util.range

# METADATA
# entrypoint: true
default result["response"] := null

result["response"] := lenses if input.regal.file.parse_errors == []

result["response"] := lenses if {
	input.regal.file.parse_errors != []
	count(input.regal.file.lines) == input.regal.file.successful_parse_count
}

# code lenses are displayed in the order they come back in the returned
# array, and 'evaluate' somehow feels better to the left of 'debug'
# METADATA
# description: contains code lenses determined for module
lenses := array.concat(
	util.to_array(_eval_lenses),
	util.to_array(_debug_lenses),
)

# METADATA
# description: Debug lens included in response only when client supports it
debug_supported if {
	client.init_options.enableDebugCodelens == true
	data.server.feature_flags.debug_provider == true
}

_module := data.workspace.parsed[input.params.textDocument.uri]

_eval_lenses contains {
	"range": range.from_location(result.location(_module.package).location),
	"command": {
		"title": "Evaluate",
		"command": "regal.eval",
		"arguments": [json.marshal({
			"target": input.params.textDocument.uri,
			"path": ast.ref_to_string(_module.package.path),
			"row": _module_loc.row,
		})],
	},
}

_eval_lenses contains _rule_lens(input.params.textDocument.uri, rule, "regal.eval", "Evaluate") if {
	some rule in _module.rules

	# can't evaluate functions
	not rule.head.args
}

_debug_lenses contains obj if {
	debug_supported

	obj := {
		"range": range.from_location(result.location(_module.package).location),
		"command": {
			"title": "Debug",
			"command": "regal.debug",
			"arguments": [json.marshal({
				"target": input.params.textDocument.uri,
				"path": ast.ref_to_string(_module.package.path),
				"row": _module_loc.row,
			})],
		},
	}
}

_debug_lenses contains obj if {
	debug_supported

	some rule in _module.rules

	# can't debug functions
	not rule.head.args

	# no need to add a debug lens for a rule like `pi := 3.14`
	not _unconditional_constant(rule)

	obj := _rule_lens(input.params.textDocument.uri, rule, "regal.debug", "Debug")
}

_rule_lens(file_uri, rule, command, title) := {
	"range": range.from_location(result.location(rule).location),
	"command": {
		"title": title,
		"command": command,
		"arguments": [json.marshal({
			"target": file_uri,
			"path": concat(".", [
				ast.ref_to_string(_module.package.path),
				ast.ref_static_to_string(rule.head.ref),
			]),
			"row": util.to_location_object(rule.head.location).row,
		})],
	},
}

_unconditional_constant(rule) if {
	not rule.body
	ast.is_constant(rule.head.value)
}

_module_loc := util.to_location_object(_module.package.location)
