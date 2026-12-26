# Releasing HTTPD

The ecosystem-wide rules (id format, burned ids, `DELETE`, the
element-ownership wall, `LIST`) and the httpd FMID row with its install
record are in `~/repos/mvs/.workspace/context/smp.md`; `.github/workflows/release.yml` (mbt's `release3.yml`) publishes a tag as a
release. This file holds the release rules that are particular to httpd. Read it, and `smp.md`, before cutting a release.

## Release acceptance: the package the CI builds

Board decision of 2026-11-08, after mvsMF 1.4.1 and FTPD 1.3.4 were
published with guides that described a different install job than the one
in the package.

**The release is accepted on the package the CI builds, never on one built
locally.** `release.yml` runs mbt's reusable `release3.yml`, which installs
the newest mbt 3 release at the time of the run. That one switches to the
version `[toolchain] mbt` names and packages with it: the pin `"3.2"` means
3.2.x, even when a newer line has been released, so a new line takes a change
of the pin. A local mbt that satisfies the pin does not switch, so an older
3.2.x still builds a package of its own. That is how it went wrong twice,
under the pin `"3.0"`: the candidates were packaged locally by an mbt whose
install job still ran the `ACCEPT`; the published packages (mbt 3.0.1,
mvslovers/mbt#328) have an install job that ends after the `APPLY` and a
separate accept job, `httpd-<version>-accept.jcl` (job `HTTPDACC`: `GUARD`,
`ACCEPT`, `CLEANUP`), and nobody had compared the guides with them.

- What is measured for the release (first install, upgrade, removal, the
  guides, the release page) is the artefact of the release run
  (`gh release download vX.Y.Z -R mvslovers/httpd`, checksums against the
  assets) or a CI build of the same commit. A local `mbt package` is a
  development aid; its output is no evidence for a release, whichever mbt
  built it.
- The CI builds the package only in the release run today (`build3.yml`
  runs the build and the tests; mvslovers/mbt#369 asks for a package
  artifact). Until then the acceptance of the package happens after the
  tag, on the published assets, before the approved page text goes on the
  release page. Record on the release issue the mbt version from the log
  of the release run and the checksums of the files that were tested.
- Before anything is run, compare the package with the guides: the file
  list of the archive against the file tables of `docs/installation.md` (with its removal section), `ug-install.typ`, `ug-upgrade.typ` and `ug-remove.typ`, and the steps of
  each job (the comment header of every `.jcl` lists them) against the step
  tables and the upgrade and removal instructions. A difference is a stop:
  the release goes back to the board, and the page is not published as it
  is.
- A text that describes a job it was not measured with says so and names
  the package it was measured with.

## The DD name of the target library

From 4.7.0 SMP installs `HTTPD.LINKLIB` through the DD name `HTPLINK`
(`[smp] target_dd`). The releases up to 4.6.0 used the default, `LINKLIB`,
which the SMPAPP procedures use for `SYS1.LINKLIB` (httpd#555). SMP stores the
DD name with every module it installs, so the `DELETE` of a 4.6.0 level still
goes by `LINKLIB`:

```toml
[smp.predecessor]
LINKLIB = "HTTPD.LINKLIB"
```

mbt writes it as a `//HMASMP.LINKLIB` statement ahead of the others into the
`APPLY CHECK`, `APPLY` and `ACCEPT` steps (mbt 3.2.0 or later). **The table is
for the move of the DD name only and is removed after it.** It stays as long as
`delete` names a release installed through `LINKLIB` (4.6.0 or older) and goes
once the list names none. A patch release 4.7.1 whose `delete` names `THTP470`
and `THTP460` still needs it. The DD name itself does not change again.

Without the table the upgrade looks successful and is not: measured on MVS/CE
with stand-in members of the five module names in `SYS1.LINKLIB`, the `APPLY`
ended RC 04 with the usual `HMA2240` lines and had deleted all five there.
`HMA2240` names the DD, not the data set, so it is no check. Check the member
list of the library.
