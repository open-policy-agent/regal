# use-rego-v2

**Summary**: Use `import rego.v2`

**Category**: Imports

**Automatically fixable**: Coming soon!

## Rationale

OPA [v1.22.0](https://github.com/open-policy-agent/opa/releases/#release-v1.22.0) introduced a new `rego.v2` import,
which allows policy authors to prepare for (and immediately benefit from!) language changes coming in a future OPA 2.0
release. Notable changes include:

- A new `or` keyword that makes it trivial to express logical `OR` directly inside of rule bodies
- A new `and` keyword to help express terse one-liner rules, or build complex nested logical expressions together
  with `or` and `not`
- Improved (and sometimes, backward-incompatible) semantics for the `not` keyword, fixing some outstanding issues with
  the keyword that couldn't previously be addressed without risk of breaking existing policies

Using `import rego.v2` ensures that these features are available in any package including the import, and that your
policies your policies use the `not` keyword with the semantics that `rego.v2` defines.

This rule flags all policies that don't include an `import rego.v2` statement.

See the OPA docs on the new [logical keywords](https://www.openpolicyagent.org/docs/policy-reference/keywords/logical)
and [improved negation semantics](https://www.openpolicyagent.org/docs/policy-reference/keywords/not#improved-negation-semantics)
to learn more!

### Capabilities

If you aren't yet using OPA v1.22.0 or later, it is recommended that you use the
[capabilities](https://www.openpolicyagent.org/projects/regal#capabilities) setting in your Regal configuration file to
tell Regal what version of OPA to target. This way you won't need to disable rules that require capabilities that aren't
in the version of OPA you're targeting, and allows for a smoother transition to newer versions of OPA when you're ready
for that. Another benefit of using capabilities is that Regal will include notices in the report when there are rules
that are disabled due to missing capabilities, kindly reminding you of them, but without having the command fail.

In the example below we're using the capabilities setting to target OPA v1.20.0 (where `import rego.v2` is not
available):

`.regal/config.yaml` or `.regal.yaml`

```yaml
capabilities:
  from:
    engine: opa
    version: v1.20.0
```

You can of course also disable the rule entirely in your configuration if you prefer.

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
