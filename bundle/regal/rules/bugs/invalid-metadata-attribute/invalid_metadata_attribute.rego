# METADATA
# description: Invalid attribute in metadata annotation
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/bugs/invalid-metadata-attribute
package regal.rules.bugs["invalid-metadata-attribute"]

import rego.v2

import data.regal.ast
import data.regal.result

report contains violation if {
	some block in ast.comments.blocks

	regex.match(`^#\s*METADATA`, block[0].text)

	some attribute, _ in yaml.unmarshal(concat("\n", [trim_prefix(entry.text, "#") |
		some entry in array.slice(block, 1, 100)
	]))

	not attribute in ast.comments.metadata_attributes

	violation := result.fail(rego.metadata.chain(), result.with_text([line |
		some line in block
		startswith(line.text, $"# {attribute}:")
	][0]))
}
