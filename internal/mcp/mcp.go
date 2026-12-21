// Package mcp implements a Model Context Protocol server over stdin and stdout. Requests are handled in Rego, in the
// bundle, and the response from Rego is written back as it is.
package mcp

import (
	"bufio"
	"context"
	"encoding/json/jsontext"
	"encoding/json/v2"
	"fmt"
	"io"
	"sync"

	"github.com/open-policy-agent/opa/v1/ast"

	"github.com/open-policy-agent/regal/internal/encoding/noast"
	"github.com/open-policy-agent/regal/internal/ogre"
	"github.com/open-policy-agent/regal/pkg/roast/rast"
)

type server struct {
	root  string
	query *ogre.Query
}

var query = sync.OnceValue(func() ast.Body { return ast.MustParseBody("result = data.regal.mcp.main.eval") })

// Serve speaks the MCP stdio transport, with one JSON-RPC message per line. Each request is handled by the Rego
// in data.regal.mcp.main, for the workspace at root.
func Serve(ctx context.Context, in io.Reader, out io.Writer, root string) error {
	q, err := ogre.New(query()).Prepare(ctx)
	if err != nil {
		return fmt.Errorf("failed to prepare the MCP query: %w", err)
	}

	s := &server{root: root, query: q}

	scanner := bufio.NewScanner(in)
	scanner.Buffer(make([]byte, 0, 64*1024), 16*1024*1024)

	enc := jsontext.NewEncoder(out, noast.Options)

	for scanner.Scan() {
		value := s.respond(ctx, scanner.Bytes())
		if value == nil {
			continue
		}

		if err := json.MarshalEncode(enc, value, noast.Options); err != nil {
			return err
		}
	}

	return scanner.Err()
}

// respond returns the response to a message, which is nil for a notification.
func (s *server) respond(ctx context.Context, message []byte) ast.Value {
	errorResponse := func(id *ast.Term, code int, text string) ast.Value {
		if id == nil {
			return nil // the request was a notification, which has no response, not even for an error
		}

		return ast.NewObject(
			rast.Item("jsonrpc", ast.InternedTerm("2.0")),
			rast.Item("id", id),
			rast.Item("error", ast.ObjectTerm(
				rast.Item("code", ast.IntNumberTerm(code)),
				rast.Item("message", ast.StringTerm(text)),
			)),
		)
	}

	var parsed ast.Value
	if err := json.Unmarshal(message, &parsed, noast.Options); err != nil {
		return errorResponse(ast.NullTerm(), -32700, "parse error")
	}

	request, ok := parsed.(ast.Object)
	if !ok {
		return errorResponse(ast.NullTerm(), -32600, "invalid request")
	}

	id := request.Get(ast.InternedTerm("id"))

	value, err := s.handle(ctx, request)

	switch {
	case err != nil:
		return errorResponse(id, -32603, err.Error())
	case value == nil:
		return errorResponse(id, -32602, "invalid params")
	}

	return value
}
