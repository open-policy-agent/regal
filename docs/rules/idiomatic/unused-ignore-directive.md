# unused-ignore-directive

**Summary**: Ignore directive matches no violation

**Category**: Idiomatic

**Avoid**

```rego
package policy

# regal ignore: metasyntactic-variable, prefer-snake-case
foo.bar.baz := "foo bar bar"

# regal ignore: use-assignment-operator
pi := 3.14
```

**Prefer**

```rego
package policy

# regal ignore: metasyntactic-variable
foo.bar.baz := "foo bar bar"

pi := 3.14
```

## Rationale

Regal's [inline ignore directives](https://www.openpolicyagent.org/projects/regal/configuration/ignore-rules#inline-ignore-directives)
offer a simple but effective way to suppress specific linter rule violations at the location where Regal flagged them.
While the preferred approach normally is to address reported issues, there are legitimate cases where ignoring specific
violations is needed. A common issue with comments however is that code often changes around them without the comments
changing with them.

This rule helps detect inline ignore directives that doesn't correspond to any actual violation reported by the linter.
Sometimes this happens due to changes in the surrounding code, but could just as well be due to the project's
configuration having changed. While unused directives are harmless, they are also pointless, confusing and contribute to
code clutter.

A single directive may contain multiple rule identifiers, and Regal will specifically point out which ones are unused
when that is the case.

## Configuration Options

This linter rule provides the following [configuration options](https://www.openpolicyagent.org/projects/regal/configuration):

```yaml title=".regal/config.yaml or .regal.yaml"
rules:
  idiomatic:
    unused-ignore-directive:
      # one of "error", "warning", "ignore"
      level: error
```

## Related Resources

- Regal Docs: [unused-ignore-directive](https://www.openpolicyagent.org/projects/regal/rules/idiomatic/unused-ignore-directive)
- Regal Docs: [Inline Ignore Directives](https://www.openpolicyagent.org/projects/regal/configuration/ignore-rules#inline-ignore-directives)
- GitHub: [Source Code](https://github.com/open-policy-agent/regal/blob/main/bundle/regal/rules/idiomatic/unused-ignore-directive/unused_ignore_directive.rego)
