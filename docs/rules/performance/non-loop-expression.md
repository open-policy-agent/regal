# non-loop-expression

**Summary**: Non-loop expression in loop

**Category**: Performance

**Avoid**

```rego
package policy

allow if {
    some email in input.emails
    "admin" in input.roles # <- this is not required in the loop
    endswith(email, "@example.com")
}
```

**Prefer**

```rego
package policy

allow if {
    "admin" in input.roles # <- moved out of the loop
    some email in input.emails
    endswith(email, "@example.com")
}
```

## Rationale

Expressions in loops are evaluated in each iteration of the loop. Expressions
that do not depend on the loop variable should be moved out of the loop to
save computation time.

'Loops' in Rego refers to anywhere a rule branches, for example:

- `some foo, bar in data.baz`
- `foo := data.baz[_]` (prefer using `some`)
- `walk(data.baz, [path, value])`
- ...

A call nested in an expression that needs the loop variable is also reported, if
the arguments of the call are only constants and paths in `input` and `data`:

**Avoid**

```rego
package policy

allow if {
    some x in input.items
    s := concat("", [x, lower(input.suffix)]) # <- lower(input.suffix) does not depend on x
    s == "foobar"
}
```

**Prefer**

```rego
package policy

allow if {
    suffix := lower(input.suffix) # <- moved out of the loop
    some x in input.items
    s := concat("", [x, suffix])
    s == "foobar"
}
```

## Exceptions

Nested calls in negated expressions, comprehensions, template strings, and in
expressions using `with` are not reported, as lifting them out could change the result.

This rule cannot yet detect the following cases.

Nested calls that use a variable, even if it is assigned before the loop, and
nested calls in `every`, in the operands of `and` and `or`, or in the collection
of a nested `some .. in`:

```rego
package policy

allow if {
    prefix := input.prefix
    some user in input.users
    some role in split(input.roles, ",") # <- the split call is not required in the user loop
    role == concat("", [lower(prefix), user.name]) # <- neither is the lower call
}
```

Expressions overly nested in more than one loop:

```rego
package policy

allow if {
    some role in data.roles
    #                                    <--- Should be Here
    some permission in data.permissions[role]
    startswith(role, "admin-") # <- this is not required in the permission loop
    operation.permission == permission
}
```

Expressions nested within comprehensions:

```rego
package policy

allow if {
    roles := {role |
        prefix := data.prefix
        #                          <--- Should be Here
        some role in data.roles
        prefix != "" # <- this is not required in the role loop
        startswith(role, prefix)
    }
}
```

## Configuration Options

This linter rule provides the following [configuration options](https://www.openpolicyagent.org/projects/regal/configuration):

```yaml title=".regal/config.yaml or .regal.yaml"
rules:
  performance:
    non-loop-expression:
      # one of "error", "warning", "ignore"
      level: error
```

## Related Resources

- Regal Docs: [defer-assignment](https://www.openpolicyagent.org/projects/regal/rules/performance/defer-assignment)
- GitHub: [Source Code](https://github.com/open-policy-agent/regal/blob/main/bundle/regal/rules/performance/non-loop-expression/non_loop_expression.rego)
