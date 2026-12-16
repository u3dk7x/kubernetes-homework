# usage: . docs/run.sh ; run FILE cmd...   -> prints "$ cmd" + output, appends to docs/outputs/FILE
run() { local f="docs/outputs/$1"; shift; { echo "\$ $*"; eval "$@" 2>&1; echo; } | tee -a "$f"; }
