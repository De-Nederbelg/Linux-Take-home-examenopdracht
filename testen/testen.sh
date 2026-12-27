#!/bin/bash

set -o nounset
# Ga na of er argumenten zijn of niet; zoniet onderbreek je het script.
if [ ${#} -eq 0 ]; then
  echo "Script wordt gestopt - er wordt minstens één parameter verwacht."
  exit 1
fi

