# incompatible-comparison

**Summary**: Comparison with an incompatible built-in return type

**Category**: Bugs

**Avoid**
```rego
package policy

empty if count(input.items) == []
```

**Prefer**
```rego
package policy

empty if count(input.items) == 0
```

## Rationale

`count` returns a number. Even when `input.items` is an empty array, the result is `0`, so comparing it to `[]` fails.
The reverse mistake, `count(input.items) != []`, succeeds whenever the call returns a value.

This rule checks `==` and `!=` in either operand order when a built-in has a known return type and the other operand
is a literal. It skips calls with ambiguous return types, variables, unification and ordering comparisons.

## Configuration Options

This linter rule provides the following [configuration options](https://www.openpolicyagent.org/projects/regal/configuration):

```yaml title=".regal/config.yaml or .regal.yaml"
rules:
  bugs:
    incompatible-comparison:
      # one of "error", "warning", "ignore"
      level: error
```

## Related Resources

- GitHub: [Source Code](https://github.com/open-policy-agent/regal/blob/main/bundle/regal/rules/bugs/incompatible-comparison/incompatible_comparison.rego)
