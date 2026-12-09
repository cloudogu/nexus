#!/bin/bash

set -o errexit
set -o nounset
set -o pipefail

echo "executing post upgrade"

doguctl config upgrade_running "false"
