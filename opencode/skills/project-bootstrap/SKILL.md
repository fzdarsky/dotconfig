---
name: project-bootstrap
description: Bootstrap and scaffold a new greenfield repository (Go, Python, Bash, Containerfile, Makefile, and GitHub Actions CI). Use when initializing a new project, setting up build/lint toolchains, or creating CI/container pipelines from scratch.
---

# Greenfield Project Bootstrap Standards

Apply these standards **only** when initializing a new repository or when an existing project has no established build/CI conventions yet.

## Core Principles
- **Minimize dependencies:** Every library, container layer, and GitHub Action must earn its weight, attack surface, and maintenance cost. Prefer standard libraries and native CLI tools over wrapper actions.
- **Pin everything:** Pin all container base images (`FROM image@sha256:... # vX.Y.Z`) and GitHub Actions (`uses: owner/repo@<40-char-sha> # vX.Y.Z`) to immutable digests/SHAs with the human-readable version tag in a trailing comment. Include `.github/dependabot.yml` to keep pinned digests current.

## Makefile & Scripts
- Drive all local and CI tasks through a root `Makefile` using `gmake`-compatible syntax.
- Keep `Makefile` recipe targets to **one executable line** (plus an optional `@echo` status line). Delegate anything multi-step or conditional to standalone scripts in `scripts/`.
- Write portable Bash scripts (`#!/usr/bin/env bash`, `set -euo pipefail`) compatible with macOS Homebrew Bash 5.3+ and Linux Bash.

## Language & Linter Toolchains
Configure these exact tools in `Makefile` targets (`lint`, `test`, `build`) and CI:
- **Python:** `uv` (env/deps), `ruff` (lint + format), `pytest` + `pytest-cov` (tests/coverage), `pip-audit` (dependency vulnerability scan).
- **Go:** Standard library first, `golangci-lint` (lint), `gotestsum` (test runner), `goreleaser` (releases/cross-builds).
- **Bash (`scripts/*.sh`):** `shellcheck` (lint), `shfmt` (formatting).
- **Containers (`Containerfile`):** `podman` (build/manifest), `hadolint` (lint).

## Containers & Multi-Arch Images
- Use `Containerfile` (never `Dockerfile`) and Podman-native workflows.
- Always build multi-architecture manifest lists:
  1. Build per-architecture images tagged with `-arm64` and `-amd64` suffixes.
  2. Assemble and push the multi-arch manifest list (`podman manifest create` / `add` / `push`).
- Ensure build steps remain compatible with FIPS-enabled `amd64` Linux hosts (avoid MD5 checksums or non-FIPS crypto during builds).

## GitHub Actions CI
- Run native multi-arch matrix builds using explicit Ubuntu 26.04 runners (`ubuntu-26.04` for `amd64` and `ubuntu-26.04-arm` for `arm64`)—never `ubuntu-latest`.
- Invoke the same `Makefile` targets in CI (`make lint`, `make test`, `make build`) that developers run locally.

## Git & Artifact Versioning Conventions
- **Tags & commits:** Use Conventional Commits (`feat:`, `fix:`, `refactor:`, `ci:`, `docs:`, `chore:`) and annotated SemVer tags (`vX.Y.Z`, starting at `v0.1.0`). Do not add Node/npm commit-linting dependencies.
- **CI checkout depth:** Always configure `actions/checkout` with `fetch-depth: 0` so tag history is available for version derivation.
- **Single source of truth (`VERSION`):** Derive build versions from Git rather than hardcoding version strings in source files:
  - **Makefile / Go / OCI images:** Use `VERSION := $(shell git describe --tags --always --dirty)` (hyphen-delimited; never use `+` metadata in Podman/OCI image tags). Append `-arm64` / `-amd64` per-arch suffixes before assembling multi-arch manifests.
  - **Python (`uv` + `hatchling`):** Use `uv-dynamic-versioning` with `commit-prefix = "g"` to derive PEP 440 versions directly from `v*` Git tags, and read versions at runtime via `importlib.metadata.version()`.
  - **Nightly builds:** Tag scheduled builds as `<latest-tag>-nightly.<YYYYMMDD>-<short-sha>` (UTC date).

