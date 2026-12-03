# use-rego-v2

**Summary**: ADD DESCRIPTION HERE

**Category**: IMPORTS

**Automatically fixable**: [Yes](https://www.openpolicyagent.org/projects/regal/fixing) / No

**Avoid**
```rego
package policy

# ... ADD CODE TO AVOID HERE
```

**Prefer**
```rego
package policy

# ... ADD CODE TO PREFER HERE
```

## Rationale

ADD RATIONALE HERE

## Configuration Options

This linter rule provides the following [configuration options](https://www.openpolicyagent.org/projects/regal/configuration):

```yaml title=".regal/config.yaml or .regal.yaml"
rules:
  imports:
    use-rego-v2:
      # one of "error", "warning", "ignore"
      level: error
```

## Related Resources

- GitHub: [Source Code](https://github.com/open-policy-agent/regal/blob/main/bundle/regal/rules/imports/use-rego-v2/use_rego_v2.rego)
