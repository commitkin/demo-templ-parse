#!/bin/bash
set -euo pipefail
export GOWORK=off GOTOOLCHAIN=local GOENV=off
mkdir -p /work /output /inputs
cd /src/suite
go build -mod=readonly -o /tmp/suite .
cd /work
cp -R /src/consumer/{go.mod,go.sum,internal,replay-setup.sh} .
/tmp/suite prepare go.mod
export GOPROXY=off GOSUMDB=off
go version
go build ./internal/jstokenizer
go test -count=1 ./internal/jstokenizer
for version in base candidate; do
  rm -rf /work && mkdir /work && cd /work
  cp -R /src/$version/. .
  /tmp/suite build go.mod github.com/a-h/parse
  cp /output/change.zip /tmp/$version.zip
  sha256sum /tmp/$version.zip
done
export COMMITKIN_COMMAND='["go","test","./internal/jstokenizer"]'
export COMMITKIN_SETUP="sh replay-setup.sh"
for step in base candidate retry control; do
  rm -rf /work /tmp/commitkin-go-target && mkdir /work && cd /work
  cp -R /src/consumer/{go.mod,go.sum,internal,replay-setup.sh} .
  if [ "$step" = control ]; then cp /src/fixed.go internal/jstokenizer/utf8runeparser.go; fi
  if [ "$step" = base ]; then cp /tmp/base.zip /inputs/change.zip; else cp /tmp/candidate.zip /inputs/change.zip; fi
  {
    echo "Attempt: $step"
    go version
    sha256sum go.mod go.sum
    echo 'go test ./internal/jstokenizer (Commitkin Go suite)'
    rc=0; /tmp/suite test go.mod github.com/a-h/parse || rc=$?
    echo "suite exit $rc"
    go list -mod=readonly -m all
    echo 'go build ./internal/jstokenizer'
    brc=0; go build ./internal/jstokenizer || brc=$?
    echo "build exit $brc"
    case $step in base|control) test $rc = 0 && test $brc = 0 || exit 1;; *) test $rc = 1 && test $brc = 1 || exit 1;; esac
  } 2>&1 | tee /logs/$step.log
  if [ "$step" = base ]; then
    mv /tmp/{commentreader,jstokenizer}_test.go internal/jstokenizer/
    go test -count=1 ./internal/jstokenizer 2>&1 | tee /logs/excluded.log && exit 1
  fi
done
