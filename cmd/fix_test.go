package cmd

import (
	"io/fs"
	"maps"
	"os"
	"path/filepath"
	"slices"
	"testing"

	"github.com/open-policy-agent/regal/internal/test/assert"
	"github.com/open-policy-agent/regal/internal/test/must"
	"github.com/open-policy-agent/regal/internal/testutil"
)

func TestFixKeepsMovedPolicies(t *testing.T) {
	t.Parallel()

	for name, files := range map[string]map[string]string{
		"to where another file was": {"b/x.rego": "package c\n", "z/x.rego": "package b\n"},
		"to each other's directory": {"a/x.rego": "package b\n", "b/x.rego": "package a\n"},
		// on macOS and Windows, these are the same files before and after
		"to a directory of another case": {"Foo/Bar/x.rego": "package foo.bar\n", "Foo/y.rego": "package foo\n"},
	} {
		t.Run(name, func(t *testing.T) {
			t.Parallel()

			assertFixKeepsPolicies(t, policyDir(t, files))
		})
	}
}

func TestFixKeepsPoliciesMovedToWhereLinksWere(t *testing.T) {
	t.Parallel()

	dir := policyDir(t, map[string]string{
		"a/x.rego": "package c\n", "p/x.rego": "package a\n", "q/y.rego": "package b\n",
	})

	// a/x.rego and b/y.rego are the same file, so writing to one changes the other
	must.MkdirAll(t, filepath.Join(dir, "b"))
	must.Equal(t, nil, os.Link(filepath.Join(dir, "a", "x.rego"), filepath.Join(dir, "b", "y.rego")))

	assertFixKeepsPolicies(t, dir)
}

// On Windows, a directory can't be deleted while it's the working directory of any process.
func TestFixKeepsPoliciesWhenDirectoryIsInUse(t *testing.T) { //nolint:paralleltest // changes the working directory
	dir := policyDir(t, map[string]string{"a/x.rego": "package b\n", "c/y.rego": "package d\n"})

	t.Chdir(filepath.Join(dir, "a"))

	assertFixKeepsPolicies(t, dir)
}

func TestFixKeepsPoliciesWhenFileCannotBeWritten(t *testing.T) {
	t.Parallel()

	files := map[string]string{"a.rego": "package a\n", "b.rego": "package b\n", "b": "not a directory"}
	dir := policyDir(t, files)

	must.NotEqual(t, nil, fixDir(dir))

	got := readFiles(t, dir)
	for file, contents := range files {
		assert.Equal(t, contents, got[file], file)
	}
}

func assertFixKeepsPolicies(t *testing.T, dir string) {
	t.Helper()

	before := slices.Sorted(maps.Values(readFiles(t, dir)))

	must.Equal(t, nil, fixDir(dir))
	assert.SlicesEqual(t, before, slices.Sorted(maps.Values(readFiles(t, dir))))
}

func policyDir(t *testing.T, files map[string]string) string {
	t.Helper()

	dir := testutil.TempDirectoryOf(t, files)

	must.MkdirAll(t, filepath.Join(dir, ".regal"))

	return dir
}

func fixDir(dir string) error {
	params := &fixParams{conflictMode: "rename"}
	params.format = formatPretty
	params.outputFile = os.DevNull

	return fix([]string{dir}, params)
}

func readFiles(t *testing.T, dir string) map[string]string {
	t.Helper()

	files := make(map[string]string)

	must.Equal(t, nil, filepath.WalkDir(dir, func(path string, entry fs.DirEntry, err error) error {
		if err == nil && !entry.IsDir() {
			files[filepath.ToSlash(must.Return(filepath.Rel(dir, path))(t))] = must.ReadFile(t, path)
		}

		return err
	}))

	return files
}
