#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Parse the canonical VERSION/PATCHLEVEL/SUBLEVEL fields from a Linux Makefile.

read_kernel_makefile_field() {
  local key="$1" makefile="$2"
  awk -v key="$key" '$1 == key && $2 == "=" { print $3; exit }' "$makefile"
}

kernel_version_from_makefile() {
  local makefile="$1" major minor patch
  major="$(read_kernel_makefile_field VERSION "$makefile")"
  minor="$(read_kernel_makefile_field PATCHLEVEL "$makefile")"
  patch="$(read_kernel_makefile_field SUBLEVEL "$makefile")"
  if [[ ! "$major" =~ ^[0-9]+$ || ! "$minor" =~ ^[0-9]+$ || ! "$patch" =~ ^[0-9]+$ ]]; then
    echo "invalid or incomplete VERSION/PATCHLEVEL/SUBLEVEL fields in $makefile" >&2
    return 1
  fi
  printf '%s.%s.%s\n' "$major" "$minor" "$patch"
}

xanmod_version_from_makefile() {
  local makefile="$1" extra version
  extra="$(read_kernel_makefile_field EXTRAVERSION "$makefile")"
  version="$(printf '%s\n' "$extra" | sed -nE 's/.*xanmod([0-9]+).*/\1/p')"
  printf '%s\n' "${version:-1}"
}
