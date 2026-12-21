# Agent notes

Operational knowledge for this repo that is not obvious from the code.

## Verification commands

```bash
shellcheck scripts/*.sh *.sh                          # shell scripts
docker build --check -f docker/build-<flavor>.Dockerfile docker   # per Dockerfile
make -f scripts/<flavor>/rules -n binary </dev/null   # rules files parse as makefiles
```

Local end-to-end package build: `./build_in_container.sh <flavor> <hb-tag>`
(builds the flavor image locally, copies the resulting `.deb` files into the
current directory without touching unrelated files).

## Release process

Releases are built by dispatching the `build full release` workflow:

```bash
gh workflow run build-full.yml --ref main -f hb_tag=<version> -f deb_revision=1
```

Do not create git tags manually for releases: the release job creates the tag
itself at the commit the workflow ran on. A tag that exists without a matching
GitHub release used to break the cron automation; `cron-check-upstream` now
dispatches this workflow instead of pushing tags.

Package version scheme is `<upstream>-<revision>~<flavor>` (e.g.
`1.12.0-1~focal`). Any rebuild of the same upstream version must bump
`deb_revision`; reprepro cannot replace same-version packages and the publish
step skips duplicates.

## Packaging pitfalls already hit once

- `dh_dwz` must stay disabled (empty override in the rules files). dwz on
  bookworm and older cannot parse the DWARF5 loclists that the bundled rustc
  emits for libdovi ("loclistptr attribute, yet no .debug_loc section").
  Binaries are stripped and no dbgsym packages are produced, so dwz output
  would be discarded anyway.
- The CLI-only flavors (bullseye, focal) still need `libx11-dev` in their
  images even though GTK was dropped: `--enable-vaapi` links
  `-lX11 -lva -lva-drm -lva-x11`. GTK flavors receive it transitively. At
  runtime `--as-needed` drops X11 again, so no extra dependency results.
- bullseye/focal are single-binary packages, so debhelper installs straight
  into `debian/handbrake-cli` and `dh_install` must be redirected with an
  explicit `--destdir=debian/tmp` override.
- GitHub release asset names mangle `~` to `.`; `republish-release.yml`
  renames them back. APT publishing consumes workflow artifacts directly,
  where filenames still contain the real `~`.

## CI infrastructure

- `cache/` in the build workflows is a ccache directory only. It is
  content-addressed, so stale entries can never leak wrong compiler output;
  the cache only affects build speed.
- Docker images rebuild automatically on pushes that touch `docker/**` and
  publish to `ghcr.io/smeinecke/handbrake-custom-build:<flavor>`. Package
  builds consume the mutable flavor tags.
- The focal image pins meson via pip `--require-hashes`; focal's pip 20.0.2
  supports this but needs exact `package==version --hash=sha256:...` lines.
- All publishing jobs serialize on the `apt-repo-publish` concurrency group
  because concurrent pushes to the shared gh-pages branch race; the action
  only rebases and retries once, so overlapping publishes can still fail.

## gh-pages APT repository state

The repository is reprepro-managed on the gh-pages branch. There is a stale
`mantic` distribution entry in the reprepro config (leftover, not a supported
flavor); the publish action works around it with `--ignore=undefinedtarget`.
Removing it requires manual gh-pages surgery with the signing key.

Nothing syncs regular files from main to gh-pages automatically. In particular
`add-repository.sh` (the file users download per the README one-liner) and
`public.key` live on both branches and must be updated on gh-pages manually
when they change on main. The gh-pages copies of `scripts/`, `docker/` and
`.github/` are stale leftovers and serve no purpose.
