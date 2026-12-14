set -eu
# Both parse revisions take []byte. These two test files still pass strings.
mv internal/jstokenizer/commentreader_test.go internal/jstokenizer/jstokenizer_test.go /tmp/
{
  go version
  go list -mod=readonly -f '{{.ImportPath}} {{.Dir}}' github.com/a-h/parse ./internal/jstokenizer
  go list -mod=readonly -m github.com/a-h/parse
  sha256sum /inputs/change.zip /tmp/commitkin-go-target/types.go go.sum internal/jstokenizer/*.go
} >&2
