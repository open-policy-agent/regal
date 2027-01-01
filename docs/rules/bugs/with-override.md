# with-override

**Summary**: A later `with` overrides an earlier modifier in the same expression

**Category**: Bugs

**Automatically fixable**: No

**Avoid**
```rego
package policy

test_repeated_target if {
    inobj := input
        with input.x as "bar"
        with input.x as "baz"

    inobj.x == "baz"
}

test_scalar_parent if {
    inobj := input
        with input as "foo"
        with input.x as "bar"

    inobj == {"x": "bar"}
}

test_replace_parent if {
    inobj := input
        with input.x.y as "a"
        with input.x as "b"

    inobj.x == "b"
}
```

**Prefer**
```rego
package policy

test_repeated_target if {
    inobj := input with input.x as "baz"

    inobj.x == "baz"
}

test_scalar_parent if {
    inobj := input with input as {"x": "bar"}

    inobj == {"x": "bar"}
}

test_replace_parent if {
    inobj := input with input.x as "b"

    inobj.x == "b"
}
```

## Rationale

When two modifiers target the same path, only the last value takes effect.
In the second example, setting `input.x` requires an object, so the string
assigned to `input` is discarded. In the third example, replacing `input.x`
discards the earlier assignment to `input.x.y`, regardless of its value.

Regal flags the later modifier. When the parent comes first, Regal only reports
an override if the parent value is a literal string, number, boolean, or `null`.
It skips objects, arrays, and values of unknown type in this order.
Modifiers with different roots (`input` and `data`) never override each other.

Updating a field of an object can preserve other fields, as in this example:

```rego
inobj := input
    with input as {"x": 1, "y": 2}
    with input.x as 2
```

## Configuration Options

This linter rule provides the following configuration options:

```yaml
rules:
  bugs:
    with-override:
      # one of "error", "warning", "ignore"
      level: error
```

## Related Resources

- OPA Docs: [With Keyword](https://www.openpolicyagent.org/docs/policy-language/#with-keyword)
- GitHub: [Source Code](https://github.com/open-policy-agent/regal/blob/main/bundle/regal/rules/bugs/with-override/with_override.rego)

## Community

If you think you've found a problem with this rule or its documentation, would like to suggest improvements, new rules,
or just talk about Regal in general, please join us in the `#regal` channel in the OPA
[Slack](https://slack.openpolicyagent.org)!
