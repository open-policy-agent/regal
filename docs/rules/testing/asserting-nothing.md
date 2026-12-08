# asserting-nothing

**Summary**: Test asserts nothing

**Category**: Testing

**Avoid**
```rego
package policy_test

# passes whatever the policy does
test_allow_for_each_role[role] if {
    some user in ["alice", "bob", "carol"]
    role := upper(user)
}
```

**Prefer**
```rego
package policy_test

import data.policy

test_allow_for_each_role[role] if {
    some role in ["admin", "editor"]
    policy.allow with input as {"user": {"roles": [role]}}
}
```

## Rationale

A test passes when its body is true. A body made up only of assignments and `some` declarations, working on values the
test itself defines, never looks at the policy under test, so the test passes or fails the same way whatever the policy
does. Such a test is often a test whose assertion got lost along the way, like a parameterized test where the check was
never written, and it looks like coverage while checking nothing.

## Limitations

Only the body of a test is inspected, and only tests with a body and a head value of `true` are checked. A test without
a body, like `test_x := true`, is not reported, and neither is a test with an `else` branch. To avoid false positives, a
test whose body refers to `input`, `data`, a rule or an import, or calls a function declared in the policy, is not
reported. One exception: a function that shares the name of a built-in function is only recognized when it is declared
in the same file as the test.

## Configuration Options

This linter rule provides the following [configuration options](https://www.openpolicyagent.org/projects/regal/configuration):

```yaml title=".regal/config.yaml or .regal.yaml"
rules:
  testing:
    asserting-nothing:
      # one of "error", "warning", "ignore"
      level: error
```

## Related Resources

- OPA Docs: [Policy Testing](https://www.openpolicyagent.org/docs/policy-testing/)
- GitHub: [Source Code](https://github.com/open-policy-agent/regal/blob/main/bundle/regal/rules/testing/asserting-nothing/asserting_nothing.rego)
