package cmd

import (
	"context"
	"fmt"
	"os"

	"github.com/spf13/cobra"

	"github.com/open-policy-agent/regal/internal/mcp"
)

func init() {
	RootCommand.AddCommand(&cobra.Command{
		Use:   "mcp [path]",
		Short: "Run a Model Context Protocol (MCP) server over stdin/stdout",
		Long: "Runs a Model Context Protocol (MCP) server over stdin/stdout. Logs go to stderr. " +
			"The workspace is the path given, or else the current directory.",
		Args: cobra.MaximumNArgs(1),
		Run: func(_ *cobra.Command, args []string) {
			if err := mcp.Serve(context.Background(), os.Stdin, os.Stdout, getSearchPath(args)); err != nil {
				fmt.Fprintln(os.Stderr, err)
				os.Exit(1)
			}
		},
	})
}
