package linter

import (
	"path/filepath"

	rio "github.com/open-policy-agent/regal/internal/io"
	regalmetrics "github.com/open-policy-agent/regal/internal/metrics"
	"github.com/open-policy-agent/regal/pkg/config"
)

// WorkspaceOptions are the options of WithWorkspace.
type WorkspaceOptions struct {
	// ConfigFile is the config file to use, instead of searching for one.
	ConfigFile string
	// SkipCustomRules leaves out the rules in the .regal directory, as when custom rules are given another way.
	SkipCustomRules bool
	Debug           bool
}

// WithWorkspace sets up the linter from the .regal directory and the user config found for searchPath.
// It also returns the user config and its path, which are empty if there is none.
func (l Linter) WithWorkspace(searchPath string, opts WorkspaceOptions) (Linter, *config.Config, string, error) {
	l.startTimer(regalmetrics.RegalConfigSearch)

	if searchPath != "" {
		if regalPath, err := config.FindRegalDirectoryPath(searchPath); err == nil {
			l = l.WithPathPrefix(filepath.Dir(regalPath))

			if rulesDir := filepath.Join(regalPath, "rules"); !opts.SkipCustomRules && rio.IsDir(rulesDir) {
				l = l.WithCustomRulesPaths(rulesDir)
			}
		}
	}

	l.stopTimer(regalmetrics.RegalConfigSearch)
	l.startTimer(regalmetrics.RegalConfigParse)

	userConfig, userConfigPath, err := config.LoadUser(opts.ConfigFile, searchPath, opts.Debug)

	l.stopTimer(regalmetrics.RegalConfigParse)

	if err != nil {
		return l, nil, userConfigPath, err
	}

	if userConfig != nil {
		l = l.WithUserConfig(userConfig)
	}

	return l, userConfig, userConfigPath, nil
}
