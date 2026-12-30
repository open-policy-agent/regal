package config

import (
	"bytes"
	"path/filepath"
	"slices"
	"strings"
	"testing"

	"go.yaml.in/yaml/v4"

	"github.com/open-policy-agent/opa/v1/ast"
	outil "github.com/open-policy-agent/opa/v1/util"
	"github.com/open-policy-agent/opa/v1/util/test"

	"github.com/open-policy-agent/regal/internal/io"
	"github.com/open-policy-agent/regal/internal/test/assert"
	"github.com/open-policy-agent/regal/internal/test/must"
	"github.com/open-policy-agent/regal/internal/testutil"
	"github.com/open-policy-agent/regal/internal/util"
)

func TestFindRegalDirectoryPath(t *testing.T) {
	t.Parallel()

	root := test.TempDirOf(t, "/foo/bar/baz/p.rego", "")
	must.MkdirAll(t, root, ".regal")
	dir := must.Return(FindRegalDirectoryPath(filepath.Join(root, "foo", "bar", "baz")))(t)
	assert.Equal(t, filepath.Join(root, ".regal"), dir)

	root = test.TempDirOf(t, "/foo/bar/baz/p.rego", "", "/foo/bar/bax.json", "")
	_, err := FindRegalDirectoryPath(filepath.Join(root, "foo", "bar", "baz"))
	assert.NotNil(t, err, "expected no config file found")
}

func TestFindConfig(t *testing.T) {
	t.Parallel()

	testCases := map[string]struct {
		FS           map[string]string
		Error        string
		ExpectedName string
	}{
		"no config file": {
			FS: map[string]string{
				"/foo/bar/baz/p.rego": "package p",
				"/foo/bar/bax.json":   "{}",
			},
		},
		".regal/config.yaml": {
			FS: map[string]string{
				"/foo/bar/baz/p.rego":         "package p",
				"/foo/bar/.regal/config.yaml": "{}",
			},
			ExpectedName: "/foo/bar/.regal/config.yaml",
		},
		".regal/ dir missing config file": {
			FS: map[string]string{
				"/foo/bar/baz/p.rego":   "package p",
				"/foo/bar/.regal/.keep": "me", // .keep file to ensure the dir is present
			},
		},
		".regal.yaml": {
			FS: map[string]string{
				"/foo/bar/baz/p.rego":  "package p",
				"/foo/bar/.regal.yaml": "{}",
			},
			ExpectedName: "/foo/bar/.regal.yaml",
		},
		".regal.yaml and .regal/config.yaml": {
			FS: map[string]string{
				"/foo/bar/baz/p.rego":         "package p",
				"/foo/bar/.regal.yaml":        "{}",
				"/foo/bar/.regal/config.yaml": "{}",
			},
			Error: "conflicting config files: both .regal directory and .regal.yaml found",
		},
		".regal.yaml with .regal/config.yaml at higher directory": {
			FS: map[string]string{
				"/foo/bar/baz/p.rego":  "package p",
				"/foo/bar/.regal.yaml": "{}",
				"/.regal/config.yaml":  "{}",
			},
			ExpectedName: "/foo/bar/.regal.yaml",
		},
		".regal/config.yaml with .regal.yaml at higher directory": {
			FS: map[string]string{
				"/foo/bar/baz/p.rego":         "package p",
				"/foo/bar/.regal/config.yaml": "{}",
				"/.regal.yaml":                "{}",
			},
			ExpectedName: "/foo/bar/.regal/config.yaml",
		},
		".regal/ dir without config file with .regal.yaml at higher directory": {
			FS: map[string]string{
				"/foo/bar/baz/p.rego":   "package p",
				"/foo/bar/.regal/.keep": "me",
				"/.regal.yaml":          "{}",
			},
			ExpectedName: "/.regal.yaml",
		},
	}

	for testName, testData := range testCases {
		t.Run(testName, func(t *testing.T) {
			t.Parallel()

			root := test.TempDir(t, testData.FS)

			configPath, err := Find(filepath.Join(root, "foo", "bar", "baz"), false)
			if testData.Error != "" {
				testutil.ErrMustContain(err, testData.Error)(t)
			} else if err != nil {
				t.Fatalf("expected no error, got %s", err)
			}

			got, exp := strings.TrimPrefix(configPath, root), filepath.FromSlash(testData.ExpectedName)
			if got != exp {
				t.Fatalf("expected config file %q, got %q", exp, got)
			}
		})
	}
}

func TestFindBundleRootDirectories(t *testing.T) {
	t.Parallel()

	cfg := `project:
  roots:
  - foo/bar
  - baz
`
	root := test.TempDir(t, map[string]string{
		"/.regal/config.yaml":       cfg,         // root from config
		"/.regal/rules/policy.rego": "package p", // custom rules directory
		"/bundle/.manifest":         "{}",        // bundle from .manifest
		"/foo/bar/baz/policy.rego":  "package p", // foo/bar from config
		"/baz":                      "",          // baz from config
	})
	locations := must.Return(findBundleRootDirectories(root))(t)
	assert.Equal(t, 5, len(locations), "locations")

	expected := outil.Map([]string{"", ".regal/rules", "baz", "bundle", "foo/bar"}, util.FilepathJoiner(root))
	assert.SlicesEqual(t, expected, locations, "bundle root directories")
}

func TestFindBundleRootDirectoriesWithStandaloneConfig(t *testing.T) {
	t.Parallel()

	cfg := `project:
  roots:
  - foo/bar
  - baz
`
	root := test.TempDir(t, map[string]string{
		"/.regal.yaml":             cfg,         // root from config
		"/bundle/.manifest":        "{}",        // bundle from .manifest
		"/foo/bar/baz/policy.rego": "package p", // foo/bar from config
		"/baz":                     "",          // baz from config
	})
	locations := must.Return(findBundleRootDirectories(root))(t)
	assert.Equal(t, 4, len(locations), "locations")

	expected := outil.Map([]string{"", "baz", "bundle", "foo/bar"}, util.FilepathJoiner(root))
	assert.SlicesEqual(t, expected, locations, "bundle root directories")
}

func TestMarshalConfig(t *testing.T) {
	t.Parallel()

	conf := Config{
		// ignore is empty and so should not be marshalled
		Ignore: Ignore{Files: []string{}},
		Rules: map[string]Category{
			"testing": {
				"foo": Rule{
					Level:  "error",
					Ignore: &Ignore{Files: []string{"foo.rego"}},
					Extra: ExtraAttributes{
						"bar":    "baz",
						"ignore": "this should be removed by the marshaller",
						"level":  "also removed",
					},
				},
			},
		},
	}

	bs := must.Return(yaml.Dump(conf))(t)
	expect := `rules:
  testing:
    foo:
      level: error
      ignore:
        files:
        - foo.rego
      bar: baz
`

	assert.Equal(t, expect, outil.ByteSliceToString(bs), "marshalled config")
}

func TestMarshalConfigWithDefaultRuleConfigs(t *testing.T) {
	t.Parallel()

	conf := Config{
		Defaults: Defaults{
			Global:     Default{Level: "warn"},
			Categories: map[string]Default{"bugs": {Level: "error"}},
		},
		Rules: map[string]Category{
			"bugs": {
				"bug1": Rule{},
				"bug2": Rule{Level: "ignore"},
			},
			"foo": {
				"foo1": Rule{Level: "ignore"},
			},
		},
	}

	buf := new(bytes.Buffer)
	enc, _ := yaml.NewDumper(buf, yaml.WithCompactSeqIndent(false))

	must.Equal(t, nil, enc.Dump(conf))

	expect := `rules:
  default:
    level: warn
  bugs:
    default:
      level: error
    bug1:
      level: error
    bug2:
      level: ignore
  foo:
    foo1:
      level: ignore
`

	assert.Equal(t, expect, buf.String(), "marshalled config")
}

func TestUnmarshalMarshalConfigWithDefaultRuleConfigs(t *testing.T) {
	t.Parallel()

	bs := []byte(`
rules:
  default:
    level: ignore
  bugs:
    default:
      level: error
    constant-condition:
      level: ignore
  testing:
    print-or-trace-call:
      level: error`)

	originalConfig := testutil.MustUnmarshalYAML[Config](t, bs)

	assert.KeyMissing(t, originalConfig.Rules["bugs"], "default")
	assert.Equal(t, "ignore", originalConfig.Defaults.Global.Level, "global default level")
	assert.Equal(t, "error", originalConfig.Defaults.Categories["bugs"].Level, "bugs default level")
	assert.Equal(t, "error", originalConfig.Rules["testing"]["print-or-trace-call"].Level, "print-or-trace-call level")

	originalConfig.Capabilities = nil

	marshaled := must.Return(yaml.Dump(originalConfig))(t)

	roundTrippedConfig := testutil.MustUnmarshalYAML[Config](t, marshaled)

	assert.Equal(t, "ignore", roundTrippedConfig.Defaults.Global.Level, "global default level post round trip")
	assert.Equal(t, "error", roundTrippedConfig.Defaults.Categories["bugs"].Level, "bugs default level post round trip")
}

func TestUnmarshalMarshalConfigWithDefaultRuleConfigsTmp(t *testing.T) {
	t.Parallel()

	bs := []byte(`
rules:
  bugs:
    default:
      level: error`)

	originalConfig := testutil.MustUnmarshalYAML[Config](t, bs)

	assert.KeyMissing(t, originalConfig.Rules["bugs"], "default")
	assert.Equal(t, "error", originalConfig.Defaults.Categories["bugs"].Level, "bugs default level")
}

func TestUnmarshalConfig(t *testing.T) {
	t.Parallel()

	bs := []byte(`rules:
  testing:
    foo:
      bar: baz
      ignore:
        files:
          - foo.rego
      level: error
capabilities:
  from:
    engine: opa
    version: v0.45.0
  plus:
    builtins:
      - name: ldap.query
        type: function
        decl:
          args:
            - type: string
        result:
          type: object
  minus:
    builtins:
      - name: http.send`)

	conf := testutil.MustUnmarshalYAML[Config](t, bs)
	fooRule := conf.Rules["testing"]["foo"]

	assert.Equal(t, "error", fooRule.Level, "rule level")
	must.NotEqual(t, nil, fooRule.Ignore, "rule attribute")

	assert.Equal(t, 1, len(fooRule.Ignore.Files), "rule ignore files")
	assert.Equal(t, "foo.rego", fooRule.Ignore.Files[0], "rule ignore file")

	assert.Equal(t, "baz", fooRule.Extra["bar"], "extra attribute")
	assert.Equal(t, nil, fooRule.Extra["ignore"], "extra attribute 'ignore'")
	assert.Equal(t, nil, fooRule.Extra["level"], "extra attribute 'level'")

	assert.Equal(t, 183, len(conf.Capabilities.Builtins), "number of builtins in capabilities set")

	expBuiltins := util.NewSet("regex.match", "ldap.query")
	actBuiltins := util.NewSetFromKeys(conf.Capabilities.Builtins)

	assert.True(t, expBuiltins.Equal(expBuiltins.Intersect(actBuiltins)), "expected builtins %s", expBuiltins)
	assert.False(t, actBuiltins.Contains("http.send"), "http.send should be removed")
}

func TestUnmarshalConfigWithBuiltinsFile(t *testing.T) {
	t.Parallel()

	bs := []byte(`rules: {}
capabilities:
  from:
    file: "./fixtures/caps.json"`)

	conf := testutil.MustUnmarshalYAML[Config](t, bs)

	assert.Equal(t, 1, len(conf.Capabilities.Builtins), "number of builtins in capabilities set")
	assert.True(t, slices.Contains(outil.Keys(conf.Capabilities.Builtins), "wow"), "builtin 'wow' not found")
}

func TestUnmarshalConfigDefaultCapabilities(t *testing.T) {
	t.Parallel()

	conf := testutil.MustUnmarshalYAML[Config](t, []byte("rules: {}\n"))
	caps := io.Capabilities()

	assert.Equal(t, len(caps.Builtins), len(conf.Capabilities.Builtins), "number of builtins")

	// choose the first built-ins to check for to keep the test fast
	expectedBuiltins := []string{caps.Builtins[0].Name, caps.Builtins[1].Name}

	for _, expectedBuiltin := range expectedBuiltins {
		if !slices.Contains(outil.Keys(conf.Capabilities.Builtins), expectedBuiltin) {
			t.Errorf("expected builtin %s to be found", expectedBuiltin)
		}
	}
}

func TestUnmarshalConfigWithNumericOPAVersion(t *testing.T) {
	t.Parallel()

	bs := []byte(`
capabilities:
  from:
    engine: opa
    version: 68
`)

	testutil.ErrMustContain(yaml.Load(bs, &Config{}), "capabilities: from.version must be a string")(t)
}

func TestUnmarshalConfigWithMissingVPrefixOPAVersion(t *testing.T) {
	t.Parallel()

	bs := []byte(`
capabilities:
  from:
    engine: opa
    version: 0.68.0
`)

	testutil.ErrMustContain(
		yaml.Load(bs, &Config{}), "capabilities: from.version must be a valid OPA version (with a 'v' prefix)")(t)
}

func TestUnmarshalProjectRootsAsStringOrObject(t *testing.T) {
	t.Parallel()

	bs := []byte(`project:
  roots:
    - foo/bar
    - baz
    - path: bar/baz
    - path: v1
      rego-version: 1
`)

	conf := testutil.MustUnmarshalYAML[Config](t, bs)
	expRoots := []Root{{Path: "foo/bar"}, {Path: "baz"}, {Path: "bar/baz"}, {Path: "v1", RegoVersion: new(1)}}
	roots := *conf.Project.Roots

	assert.Equal(t, len(expRoots), len(roots), "number of project roots")

	for i, expRoot := range expRoots {
		assert.Equal(t, expRoot.Path, roots[i].Path, "root path")

		if expRoot.RegoVersion != nil {
			assert.DereferenceEqual(t, *expRoot.RegoVersion, roots[i].RegoVersion, "root rego version")
		}
	}
}

func TestAllRegoVersions(t *testing.T) {
	t.Parallel()

	testCases := map[string]struct {
		Config   string
		FS       map[string]string
		Expected map[string]ast.RegoVersion
	}{
		"values from config": {
			Config: `project:
  rego-version: 0
  roots:
    - path: foo
      rego-version: 1
`,
			FS: map[string]string{"bar/baz/.manifest": `{"rego_version": 1}`},
			Expected: map[string]ast.RegoVersion{
				"":                            ast.RegoV0,
				filepath.FromSlash("bar/baz"): ast.RegoV1,
				"foo":                         ast.RegoV1,
			},
		},
		"no config": {
			Config:   "",
			FS:       map[string]string{"bar/baz/.manifest": `{"rego_version": 1}`},
			Expected: map[string]ast.RegoVersion{},
		},
	}

	for testName, testData := range testCases {
		t.Run(testName, func(t *testing.T) {
			t.Parallel()

			var conf *Config
			if testData.Config != "" {
				conf = testutil.MustUnmarshalYAML[*Config](t, []byte(testData.Config))
			}

			root := test.TempDir(t, testData.FS)
			versions := must.Return(AllRegoVersions(root, conf))(t)
			assert.MapsEqual(t, testData.Expected, versions)
		})
	}
}
