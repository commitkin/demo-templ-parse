# Replaying the parse upgrade in templ

[Commitkin](https://www.commitkin.com) runs this focused consumer against [the producer PR](https://github.com/commitkin/demo-parse/pull/1). Both repositories are independent historical demos.

[templ #1489](https://github.com/a-h/templ/issues/1489) reports a compilation failure after upgrading parse past the version required by templ v0.3.1100. [#1514](https://github.com/a-h/templ/issues/1514) shows the same three diagnostics. The original dependency selection builds. The failure here concerns the JavaScript tokenizer package only.

## Source mapping

| Input | Original commit | Demo commit |
| --- | --- | --- |
| parse parent | f9176c93f20ce7b84a67f7da80f44aed17406c92 | f9eb3256f208b78b56a750f1f783ffc6182899b1 |
| [parse #17](https://github.com/a-h/parse/pull/17) | db2689052003533b5bbc7a7d45d7ee2ad845edd0 | 680d9d69f8fa0ff818dc8c4ddc68e25c0101db95 |
| [templ v0.3.1100](https://github.com/a-h/templ/tree/ed4e7663123ae9169ff5b378b055a99012ba5f5a/internal/jstokenizer) | ed4e7663123ae9169ff5b378b055a99012ba5f5a | 6315dd5cd32aa9102bd238c9b51cf68a5f410cb1 |

The producer commits copy the complete upstream trees. The consumer keeps the original license, root go.mod and complete internal/jstokenizer tree (4ba1e8c2f4d8e6069f5c7a1abc095109ad5c0c80). Running `go mod download all` added 12 checksum lines to go.sum. The root command excludes the separate fuzzing module. The workflow uses Go 1.27.5 on Linux amd64.

## What ran

Commitkin ran `go test ./internal/jstokenizer` with a fresh extraction of each producer ZIP. The [setup script](replay-setup.sh) sets aside commentreader_test.go and jstokenizer_test.go because the [parent already requires byte slices](evidence/excluded.log) where those tests pass strings. That leaves all five production files and both original tests in slashclassifier_test.go. Compilation fails before the tests can start on the candidate.

Go keeps the original requirement label v0.0.0-20250122154542-74294addb73e when replacing parse with a local path. The recorded directory, types.go digest, module archive and installed digest identify the source actually used. The runner checks the versions and checksums of the 27 other selected modules.

- [Production comparison](evidence/commitkin.log)
- [Separate local comparison including go build ./internal/jstokenizer](evidence/local-build.log)
- [Passing control](evidence/candidate-with-fix.log) using the very same candidate ZIP and only [utf8RuneParser.Match](evidence/fix.patch) from [templ #1490](https://github.com/a-h/templ/pull/1490) at e75f7a4366dedfad9c00e1eb7fb09250ee2af44e. No other changes from that PR were applied.

## Repeat locally

From the root of this demo, with the producer repository cloned alongside it as demo-parse and Commitkin as commitkin, run the following in Bash. The helper uses the same module ZIP packaging and installation checks as the hosted run.

```sh
set -eu
root=$(mktemp -d)
mkdir -p "$root"/{logs,base,candidate,consumer,suite}
git -C ../demo-parse archive f9eb3256f208b78b56a750f1f783ffc6182899b1 | tar xf - -C "$root/base"
git -C ../demo-parse archive 680d9d69f8fa0ff818dc8c4ddc68e25c0101db95 | tar xf - -C "$root/candidate"
git archive 6315dd5cd32aa9102bd238c9b51cf68a5f410cb1 | tar xf - -C "$root/consumer"
git -C ../commitkin archive 1cfc8da3c8c53b423c914d179f699041ed9c7ff3 runner | tar xf - -C "$root"
cp "$root"/runner/assets/gosuite/{module.go,tests.go,compiler.sh} "$root"/runner/{go.mod,go.sum} "$root/suite"
cp evidence/local.sh "$root"
patch -o "$root/fixed.go" "$root/consumer/internal/jstokenizer/utf8runeparser.go" < evidence/fix.patch
docker run --platform linux/amd64 --rm -v "$root:/src:ro" -v "$root/logs:/logs" \
  golang:1.27.5-bookworm@sha256:d4287285014a0f2664e06158c254c19ac707abbdc2120e66cf6a5b6b6d29ed8f bash /src/local.sh
```
