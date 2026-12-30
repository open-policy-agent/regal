package fixes

import (
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/google/go-cmp/cmp"

	"github.com/open-policy-agent/regal/pkg/report"
)

func TestConstantCondition(t *testing.T) {
	t.Parallel()

	testCases := map[string]struct {
		contentAfterFix string
		fc              *FixCandidate
		fixExpected     bool
		runtimeOptions  *RuntimeOptions
	}{
		"no change": {
			fc:              &FixCandidate{Filename: "test.rego", Contents: "package test\n\nallow := true\n"},
			runtimeOptions:  &RuntimeOptions{},
			fixExpected:     false,
			contentAfterFix: "package test\n\nallow := true\n",
		},
		"no change because no location": {
			fc: &FixCandidate{
				Filename: "test.rego",
				Contents: `package test

allow if {
    true
    endswith(input.user.email, "@acmecorp.com")
}`,
			},
			runtimeOptions: &RuntimeOptions{},
			fixExpected:    false,
			contentAfterFix: `package test

allow if {
    true
    endswith(input.user.email, "@acmecorp.com")
}`,
		},
		"single change": {
			fc: &FixCandidate{
				Filename: "test.rego",
				Contents: `package test

allow if {
    true
    endswith(input.user.email, "@acmecorp.com")
}`,
			},
			runtimeOptions: &RuntimeOptions{
				Locations: []report.Location{
					{
						Row: 4, Column: 5, End: &report.Position{
							Row: 4, Column: 9,
						},
					},
				},
			},
			fixExpected: true,
			contentAfterFix: `package test

allow if {
` + "    " + `
    endswith(input.user.email, "@acmecorp.com")
}`,
		},
		"bad change": {
			fc: &FixCandidate{
				Filename: "test.rego",
				Contents: `package test

allow if {
    true
    endswith(input.user.email, "@acmecorp.com")
}`,
			},
			runtimeOptions: &RuntimeOptions{
				Locations: []report.Location{
					{
						Row: 4, Column: 1000, End: &report.Position{
							Row: 4, Column: 1004,
						},
					},
				},
			},
			fixExpected: false,
			contentAfterFix: `package test

allow if {
    true
    endswith(input.user.email, "@acmecorp.com")
}`,
		},
		"single line": {
			fc: &FixCandidate{
				Filename: "test.rego",
				Contents: `package test

allow if { true }`,
			},
			runtimeOptions: &RuntimeOptions{
				Locations: []report.Location{
					{
						Row: 3, Column: 12, End: &report.Position{
							Row: 3, Column: 16,
						},
					},
				},
			},
			fixExpected: true,
			contentAfterFix: `package test

allow if {  }`,
		},
		"multi line": {
			fc: &FixCandidate{
				Filename: "test.rego",
				Contents: `package test

allow if {
	{
		true
	} or 2
	input.x
}`,
			},
			runtimeOptions: &RuntimeOptions{
				Locations: []report.Location{
					{
						Row: 4, Column: 2, End: &report.Position{
							Row: 6, Column: 8,
						},
					},
				},
			},
			fixExpected:     true,
			contentAfterFix: "package test\n\nallow if {\n\t\n\tinput.x\n}",
		},
		"collapse logical expression to remaining operand": {
			fc: &FixCandidate{
				Filename: "test.rego",
				Contents: `package test

import future.keywords.and

allow if {
	input.a and 1
}`,
			},
			runtimeOptions: &RuntimeOptions{
				Locations: []report.Location{
					{
						Row: 6, Column: 9, End: &report.Position{
							Row: 6, Column: 15,
						},
					},
				},
			},
			fixExpected: true,
			contentAfterFix: `package test

import future.keywords.and

allow if {
	input.a
}`,
		},
		"many changes": {
			fc: &FixCandidate{
				Filename: "test.rego",
				Contents: `package test

allow if {
    true
    endswith(input.user.email, "@acmecorp.com")
    1 == 1
}`,
			},
			runtimeOptions: &RuntimeOptions{
				Locations: []report.Location{
					{
						Row: 4, Column: 5, End: &report.Position{
							Row: 4, Column: 9,
						},
					},
					{
						Row: 6, Column: 5, End: &report.Position{
							Row: 6, Column: 11,
						},
					},
				},
			},
			fixExpected: true,
			contentAfterFix: `package test

allow if {
` + "    " + `
    endswith(input.user.email, "@acmecorp.com")
` + "    " + `
}`,
		},
		"always false kept, always true removed": {
			fc: &FixCandidate{Filename: "test.rego", Contents: "package test\n\nallow if {\n\t1 == 1\n\tfalse\n}"},
			runtimeOptions: &RuntimeOptions{
				Locations: []report.Location{
					{Row: 4, Column: 2, End: &report.Position{Row: 4, Column: 8}},
					{Row: 5, Column: 2, End: &report.Position{Row: 5, Column: 7}},
				},
			},
			fixExpected:     true,
			contentAfterFix: "package test\n\nallow if {\n\t\n\tfalse\n}",
		},
		"no change because locations not in file": {
			fc: &FixCandidate{Filename: "test.rego", Contents: "package test\n\nallow if {\n\t1 == 1\n}"},
			runtimeOptions: &RuntimeOptions{
				Locations: []report.Location{
					{Row: 4, Column: 2},
					{Row: 0, Column: 2, End: &report.Position{Row: 4, Column: 8}},
					{Row: 4, Column: 0, End: &report.Position{Row: 4, Column: 8}},
					{Row: 4, Column: 9, End: &report.Position{Row: 4, Column: 8}},
					{Row: 4, Column: 2, End: &report.Position{Row: 2, Column: 1}},
					{Row: 4, Column: 2, End: &report.Position{Row: 6, Column: 8}},
					{Row: 4, Column: 2, End: &report.Position{Row: 4, Column: 0}},
					{Row: 4, Column: 2, End: &report.Position{Row: 4, Column: 9}},
				},
			},
			fixExpected:     false,
			contentAfterFix: "package test\n\nallow if {\n\t1 == 1\n}",
		},
	}
	for testName, tc := range testCases {
		t.Run(testName, func(t *testing.T) {
			t.Parallel()

			cc := ConstantCondition{}

			fixResults, err := cc.Fix(tc.fc, tc.runtimeOptions)
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}

			if !tc.fixExpected && len(fixResults) != 0 {
				t.Fatal("unexpected fix applied")
			}

			if !tc.fixExpected {
				return
			}

			if diff := cmp.Diff(fixResults[0].Contents, tc.contentAfterFix); tc.fixExpected && diff != "" {
				t.Fatalf("unexpected content:\n%s", diff)
			}
		})
	}
}

func TestConstantConditionAlwaysFalse(t *testing.T) {
	t.Parallel()

	testCases := []struct {
		condition   string
		fixExpected bool
	}{
		{condition: "false"},
		{condition: "1 == 2"},
		{condition: "1 != 1"},
		{condition: "1 > 2"},
		{condition: "1 >= 2"},
		{condition: "2 < 1"},
		{condition: "2 <= 1"},
		{condition: "false and true"},
		{condition: "{\n\tfalse\n} or 1 == 2"},
		{condition: "null", fixExpected: true},
		{condition: "1 < 2", fixExpected: true},
		{condition: "false or true", fixExpected: true},
	}
	for _, tc := range testCases {
		t.Run(tc.condition, func(t *testing.T) {
			t.Parallel()

			fixResults, err := (&ConstantCondition{}).Fix(conditionToFix(tc.condition))
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}

			if fixed := len(fixResults) != 0; fixed != tc.fixExpected {
				t.Errorf("expected fix applied: %v, got: %v", tc.fixExpected, fixed)
			}
		})
	}
}

func TestConstantConditionTemplateStringNotEvaluated(t *testing.T) {
	t.Parallel()

	server := httptest.NewServer(http.HandlerFunc(func(http.ResponseWriter, *http.Request) {
		t.Error("unexpected request")
	}))
	defer server.Close()

	fc, opts := conditionToFix(`$"{http.send({"method": "get", "url": "` + server.URL + `"})}"`)

	fixResults, err := (&ConstantCondition{}).Fix(fc, opts)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if len(fixResults) != 1 {
		t.Error("expected fix applied")
	}
}

func conditionToFix(condition string) (*FixCandidate, *RuntimeOptions) {
	lines := strings.Split(condition, "\n")
	end := report.Position{Row: 3 + len(lines), Column: len(lines[len(lines)-1]) + 1}

	return &FixCandidate{Filename: "test.rego", Contents: "package test\n\nallow if {\n" + condition + "; input.x\n}\n"},
		&RuntimeOptions{Locations: []report.Location{{Row: 4, Column: 1, End: &end}}}
}
