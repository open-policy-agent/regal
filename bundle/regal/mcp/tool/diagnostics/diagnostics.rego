# METADATA
# description: |
#   Describes the violations found when linting for the MCP server, as text for a model.
#   The paths are what the model asked to lint, from the files argument of the tool call. The violations are the
#   ones that were found, which the server provides in input.regal.violations.
#   There is one line per violation, and the docs link of a rule is shown only the first time that it is seen.
# schemas:
#   - input: schema.regal.mcp.request
package regal.mcp.tool.diagnostics

default result := "No violations."

# METADATA
# entrypoint: true
result := $`{count(_violations)} violations in {concat(", ", paths)}

{concat("\n", sort(_lines))}

{concat("\n", sort(_docs_lines))}` if _violations != []

# METADATA
# title: rego_diagnostics
# description: |
#   Lints Rego files and returns violations, with a link to the docs for each rule.
#   After editing a file, pass just that file. If no files are given, the whole workspace is linted.
# custom:
#   input_schema:
#     type: object
#     properties:
#       files:
#         type: array
#         items:
#           type: string
#         description: files or directories to lint, absolute or relative to the root. Defaults to the whole root.
definition := {
	"name": object.get(annotations, "title", ""),
	"description": trim_space(object.get(annotations, "description", "")),
	"inputSchema": object.get(annotations, ["custom", "input_schema"], {}),
} if annotations := rego.metadata.rule()

# METADATA
# description: the files to lint, which are the whole workspace if the model gave none
# scope: document
paths := files if {
	files := object.get(input.params.arguments, "files", [])
	files != []
} else := [input.regal.environment.workspace_root_path]

_violations := input.regal.violations

_lines contains $"{loc}: {violation.category}/{violation.title} ({violation.level}): {violation.description}" if {
	some violation in _violations
	loc := _location(object.get(violation, "location", {}))
}

default _location(_) := "no location"

_location(location) := $"{location.file}:{location.row}:{location.col}" if location.file

_docs_lines contains $"docs: {violation.category}/{violation.title} {resource.ref}" if {
	some violation in _violations
	some resource in violation.related_resources
}
