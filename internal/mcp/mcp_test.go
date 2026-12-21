package mcp_test

import (
	"bufio"
	"bytes"
	"fmt"
	"io"
	"path/filepath"
	"strings"
	"testing"

	"github.com/open-policy-agent/regal/internal/mcp"
	"github.com/open-policy-agent/regal/internal/test/assert"
	"github.com/open-policy-agent/regal/internal/test/must"
	"github.com/open-policy-agent/regal/internal/testutil"
	"github.com/open-policy-agent/regal/pkg/linter"
)

func TestServe(t *testing.T) {
	t.Parallel()

	dir := workspace(t)

	want, err := linter.NewLinter().WithInputPaths([]string{dir}).Lint(t.Context())
	if err != nil {
		t.Fatal(err)
	}

	responses := byID(serve(t, dir,
		`{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25"}}`,
		`{"jsonrpc":"2.0","method":"notifications/initialized"}`,
		`{"jsonrpc":"2.0","id":2,"method":"ping"}`,
		`{"jsonrpc":"2.0","id":3,"method":"tools/list"}`,
		fmt.Sprintf(`{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"rego_diagnostics",`+
			`"arguments":{"files":[%q]}}}`, dir),
		`{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"nope"}}`,
		`{"jsonrpc":"2.0","id":6,"method":"nope"}`,
	))

	if len(responses) != 6 {
		t.Fatalf("expected 6 responses, got %d: %v", len(responses), responses)
	}

	assert.StringContains(t, fmt.Sprint(responses["1"]["result"]), "serverInfo")

	tools := fmt.Sprint(responses["3"]["result"])
	assert.StringContains(t, tools, "rego_diagnostics")
	assert.StringContains(t, tools, "alwaysLoad")

	header := fmt.Sprintf("%d violations in %s", len(want.Violations), dir)
	assert.StringContains(t, fmt.Sprint(responses["4"]["result"]), header)

	for id, message := range map[string]string{"5": "unknown tool: nope", "6": "method not found: nope"} {
		assert.StringContains(t, fmt.Sprint(responses[id]["error"]), message)
	}
}

func TestServeRelativePathsAreRelativeToTheRoot(t *testing.T) {
	t.Parallel()

	responses := serve(t, workspace(t),
		call(1, "a.rego"),
	)

	assert.StringContains(t, fmt.Sprint(responses[0]["result"]), "violations in a.rego")
}

func TestServeFailureOfToolIsAResultWithIsError(t *testing.T) {
	t.Parallel()

	responses := serve(t, workspace(t),
		call(1, "nope.rego"),
	)

	if _, ok := responses[0]["error"]; ok {
		t.Fatalf("expected a result, not a protocol error: %v", responses[0])
	}

	result, _ := responses[0]["result"].(map[string]any)
	if isError, _ := result["isError"].(bool); !isError {
		t.Errorf("expected isError, got: %v", result)
	}
}

func TestServePathsOutsideTheRootAreAToolError(t *testing.T) {
	t.Parallel()

	root := workspace(t)
	outside := testutil.TempDirectoryOf(t, map[string]string{"c.rego": "package c\n"})

	responses := serve(t, root,
		call(1, "../x.rego"),
		call(2, filepath.Join(outside, "c.rego")),
		call(3, "a.rego"),
	)

	for i := range 2 {
		result, _ := responses[i]["result"].(map[string]any)

		assert.Equal(t, true, result["isError"], "isError")
		assert.StringContains(t, fmt.Sprint(result["content"]), "path is outside the workspace")
	}

	assert.StringContains(t, fmt.Sprint(responses[2]["result"]), "violations in a.rego")
}

func TestServeRequestsThatCanNotBeHandledGetAnError(t *testing.T) {
	t.Parallel()

	responses := serve(t, workspace(t),
		`not json`,
		`[1]`,
		`{"jsonrpc":"2.0","id":7,"method":"tools/call"}`,
	)

	if len(responses) != 3 {
		t.Fatalf("expected 3 responses, got: %v", responses)
	}

	for i, want := range []struct {
		id   any
		code float64
	}{{nil, -32700}, {nil, -32600}, {7.0, -32602}} {
		got, _ := responses[i]["error"].(map[string]any)
		if got["code"] != want.code || responses[i]["id"] != want.id {
			t.Errorf("expected code %v for id %v, got: %v", want.code, want.id, responses[i])
		}
	}
}

func TestServeReadsTheConfigAgainWhenItChanges(t *testing.T) {
	t.Parallel()

	dir := testutil.TempDirectoryOf(t, map[string]string{
		".regal/config.yaml": "rules:\n  style:\n    opa-fmt:\n      level: error\n",
		"a.rego":             "package a\n\nx := 1 # not formatted",
	})

	requests, responses := io.Pipe()
	replies, out := io.Pipe()

	go func() {
		_ = mcp.Serve(t.Context(), requests, out, dir)
		_ = out.Close()
	}()

	scanner := bufio.NewScanner(replies)
	ask := func(id int) string {
		fmt.Fprintln(responses, call(id, "a.rego"))
		scanner.Scan()

		return scanner.Text()
	}

	assert.StringContains(t, ask(1), "style/opa-fmt")

	ignoreFmt := []byte("rules:\n  style:\n    opa-fmt:\n      level: ignore\n")
	must.WriteFile(t, filepath.Join(dir, ".regal", "config.yaml"), ignoreFmt)

	if reply := ask(2); strings.Contains(reply, "style/opa-fmt") {
		t.Errorf("expected no formatting violation with the new config, got: %s", reply)
	}

	_ = responses.Close()
}

func call(id int, file string) string {
	return fmt.Sprintf(`{"jsonrpc":"2.0","id":%d,"method":"tools/call","params":{"name":"rego_diagnostics",`+
		`"arguments":{"files":[%q]}}}`, id, file)
}

func workspace(t *testing.T) string {
	t.Helper()

	return testutil.TempDirectoryOf(t, map[string]string{
		"a.rego": "package a\n\nimport data.nowhere.missing\n\nx := missing\ny := 1 # not formatted",
		"b.rego": "package b\n\nimport data.a\n\nz := a.x\n",
	})
}

func serve(t *testing.T, root string, requests ...string) []map[string]any {
	t.Helper()

	var out bytes.Buffer
	if err := mcp.Serve(t.Context(), strings.NewReader(strings.Join(requests, "\n")), &out, root); err != nil {
		t.Fatal(err)
	}

	var responses []map[string]any

	for line := range strings.SplitSeq(strings.TrimSpace(out.String()), "\n") {
		responses = append(responses, must.UnmarshalTo[map[string]any](t, line))
	}

	return responses
}

func byID(responses []map[string]any) map[string]map[string]any {
	indexed := make(map[string]map[string]any, len(responses))
	for _, response := range responses {
		indexed[fmt.Sprint(response["id"])] = response
	}

	return indexed
}
