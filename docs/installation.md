# HTTPD Installation Guide

This guide installs HTTPD on an MVS 3.8j system (TK4-, TK5, MVS/CE, or a custom
Hercules build) from the release distribution archive.

The installation is managed by **SMP Release 4** — the SMP that ships with
MVS 3.8j, not SMP/E. That means the system keeps a record of what was
installed, a supported way to replace it with the next release (see
[Upgrading from 4.0.x](#12a-upgrading-from-40x) if that is where you are
coming from) and a supported way back out (see
[Removing HTTPD](#12-removing-httpd)).

## Getting help

**Report problems as a GitHub issue:**
<https://github.com/mvslovers/httpd/issues>

That is the only place bug reports are tracked. Please include the two build
stamps HTTPD writes at startup (`HTTPD000I` and `HTTPD005I`, see
[step 10](#10-start-and-verify)) — they identify the exact build — plus the
console messages and, for an install problem, the job output.

**Questions and general support** are on Discord:
<https://discord.gg/gaUAFKGCR>

## The manuals

This guide is the README of the installation package. It installs, upgrades and
removes HTTPD. For everything else there are two manuals: the _HTTPD User's
Guide_ (ML07-0001) and the _HTTPD Reference_ (ML07-0002). They are attached to
each release from 4.5.0 on as `ml07-0001-<edition>.pdf` and
`ml07-0002-<edition>.pdf`, and their sources are in `docs/books` in the
repository. The configuration keywords, the messages, the writing of server
modules, the SMF records and the migration from HTTPD 3.x, which used to be
separate pages under `docs/`, are in these manuals; the pages that remain here
only say where.

---

One placeholder is used throughout:

| | |
|---|---|
| `<version>` | the release, e.g. `4.7.1` — it appears in every shipped file name |

It is already filled in inside the shipped jobs; you only need it to recognise
which file is which.

**The dataset names carry no version.** `HTTPD.LINKLIB` is `HTTPD.LINKLIB` in
every release, so there is one installation on the system and no working out
which release a name belongs to. Up to and including 4.0.2 they were versioned
— `HTTPD.V4R0M2.LINKLIB` — and two releases could sit side by side; 4.1.0 ends
that.

**On TK5 Update 6 this is a first installation, not an upgrade.** Update 6
comes with HTTPD 4.5.1, but SMP did not install it and does not know it, so the
upgrade rules below do not apply. Follow [TK5 Update 6](#tk5-update-6).

**Upgrading from 4.7.0 or from 4.6.0 needs nothing uninstalled first.** This
release is HTTPD 4.7.1. Its SYSMOD (FMID `THTP471`) deletes both `THTP470` and
`THTP460`, so SMP deletes the modules of either level from `HTTPD.LINKLIB` and
copies the new ones into it during the same APPLY, and ownership of each module
moves with them. A 4.6.0 system does not install 4.7.0 first.

**From 4.7.0** UFSD, the webroot disk, your procedure, your Parmlib member and
your RAKF definitions stay as they are, and so do your server modules. Upload the
two XMIT files (step 3), stop HTTPD (step 5), skip step 4, submit the install job
(step 6), start and try the server (step 10), then submit the accept job
([step 10a](#10a-accept-the-sysmod)).

**What changes for a client with 4.7.1.** HTTPD now waits for the whole body of a
`POST` that has a `Content-Type` header and a `Content-Length` of 1 to 3999
bytes; 4.7.0 and earlier read it once and passed on what had arrived. If no new
byte arrives for `CLIENT_TIMEOUT` seconds (default 10), or the body is not
complete after three times that, the request is answered with
`408 Request Timeout` and no module runs. Raise `CLIENT_TIMEOUT` if a client needs
longer to send its body.

**From 4.6.0 the upgrade includes UFSD: HTTPD 4.7 works with UFSD 2.0 only**, and
HTTPD 4.6.0 and earlier do not work with it
([UFSD is optional](#ufsd-is-optional-and-what-it-costs-you-is-static-files)). The
next paragraphs, down to "Coming from an older release", are for this upgrade.

**Check your server modules before you start.** HTTPLUA and HTTPREXX, the server
modules for Lua and REXX, read their scripts through the session that HTTPD gives
them. Under HTTPD 4.7 they need a build for UFSD 2.0. They are not part of the
HTTPD package, so the upgrade does not replace them. If you use HTTPLUA, have its
build for UFSD 2.0 ready before you stop the servers, and replace HTTPLUA
together with HTTPD. That build comes with HTTPLUA 1.0.0. No published level of
HTTPREXX runs under HTTPD 4.7: the pre-release 1.0.0-dev is built for UFSD
1.x. If you use HTTPREXX, do not start the upgrade: stay on HTTPD 4.6.0 with
UFSD 1.5.x until HTTPREXX 1.0.0 is out.

The order:

1. Upload the two XMIT files (step 3) while the servers still run. mvsMF ends
   with HTTPD, so it is no upload path after point 2.
2. Stop HTTPD (step 5), then every other program that uses UFSD, then UFSD.
   FTPD may stay up: it needs UFSD only for the files of UFSD, so you can send
   the jobs of this upgrade through it. Without FTPD, submit them from TSO.
3. Upgrade UFSD to 2.0 by the "Upgrading to UFSD 2.0.0" chapter of the UFSD
   User's Guide. That includes the conversion of the webroot disk (step 9).
4. Skip step 4, because the libraries are already there, and submit the install
   job (step 6).
5. Start UFSD, then HTTPD, and try the server (step 10).
6. Submit the accept job, which is a job of its own
   ([step 10a](#10a-accept-the-sysmod)).

Every other program that uses UFSD needs a level that is built for UFSD 2.0.
mvsMF is one: it runs in the task of HTTPD. With HTTPD 4.7.0 and UFSD 2.0, the
data set requests of mvsMF 1.4.1 worked in the run, and its file requests
failed: a list of a directory with status 404, the read of a file with 500.
The file requests come back with mvsMF 1.6.0, which is built for UFSD 2.0.

HTTPLUA is such a program too. Replace it together with HTTPD.

**Coming from an older release, go through the releases in turn.** This release
deletes `THTP470` and `THTP460` and nothing else. A SYSMOD that does not own a module cannot
replace it: SMP selects none of them, copies nothing, and every step still ends
`RC 00`. So bring the system to 4.6.0 first, with the packages of the releases
and with UFSD 1.5.x, and then upgrade as above. A 4.5.0 or 4.5.1 system
installs the 4.6.0 package; a 4.4.0 system goes through 4.5.0, a 4.3.0 system
through 4.4.0 and 4.5.0, a 4.2.0 system through 4.3.0, 4.4.0 and 4.5.0, and a
4.1.0 system through 4.2.0, 4.3.0, 4.4.0 and 4.5.0, in the same way, and then
4.6.0. The rule was run with a skip from 4.4.0 straight to 4.5.1: on a system at
4.4.0 the package of 4.5.1 ended `RC 00` in every step with no `HMA2380` line at
all, and the banner still showed 4.4.0. A 4.0.x system starts with 4.1.0, the
release that crosses from `THTP400` and the one move to the unversioned dataset
names — [section 12a](#12a-upgrading-from-40x) has that order, done with the
**4.1.0** package — then 4.2.0, 4.3.0, 4.4.0, 4.5.0 and 4.6.0, then this
release.

The jobs of HTTPD never touch the webroot disk: it holds your content, not
ours. A disk that 4.6.0 served has to be converted for UFSD 2.0. See step 9.

**Does `HTTPD.LINKLIB` already exist on a system that has no HTTPD from SMP?**
Then the allocation job in step 4 does not do what you want, and it can even end
with RC 0. The library has to be moved out of the way first. That is the case
on TK5, which ships an HTTPD in `HTTPD.LINKLIB` (4.5.1 with
[Update 6](#tk5-update-6), 3.3 with earlier levels such as Update 5), and on a
system where somebody filled one by hand. Read
[step 4](#a-library-that-smp-does-not-own) before you submit anything.

> **SECURITY — before you start the new server, check every route in your
> Parmlib member for an `AUTH=`.**
>
> SMP never touches your PARMLIB, so an upgrade starts the new server on the
> member you wrote for the old one. **A route without `AUTH=` is public**, and
> so is every path no route claims — there is no global login policy to fall
> back on any more. A member written against a release that had one can carry
> routes that were protected by it and are now open to anyone who can reach the
> port:
>
> ```
> MOD=MVSMF /zosmf/*                   <- public: no AUTH=
> MOD=MVSMF /zosmf/*  AUTH=TOKEN       <- gated
> ```
>
> Open the member and read it line by line: every `MOD=` and `LOC=` line has an
> `AUTH=`, and `AUTH=NONE` stands only where the route is public on purpose.
> Then ask for a gated route without a credential — it must answer `401`
> (`AUTH=BASIC` and `AUTH=TOKEN`) or the HTML login page (`AUTH=FORM`), never
> the content. [Step 7](#editing-httpprm0) has the modes.
>
> Do not take a `401` from `/zosmf/*` as proof that the HTTPD gate is closed.
> mvsMF refuses a request that carries no credential on its own account, so
> the route answers `401` with or without `AUTH=`. A display module and a
> static `LOC=` prefix have no such second check.

---

## 1. What is in the archive

**Check the download before you unpack the archive.** From HTTPD 4.6.0 on, the
file `SHA256SUMS` of a release holds the checksum of every other file of the
release. Download it into the same directory as the other files and run there:

```sh
sha256sum -c SHA256SUMS                    # if you downloaded every file
sha256sum -c --ignore-missing SHA256SUMS   # if you downloaded only some
```

Each checked file is answered with `OK`. Download a file that is answered with
`FAILED` again. The files inside the archive have no lines of their own: the
checksum of the archive covers them. `sha256sum` is part of GNU coreutils, as on
Linux.

| File | What it is |
|------|------------|
| `README.md` | this guide |
| `httpd-<version>-load.xmit` | the five load modules, as a TSO RECEIVE-ready XMIT |
| `httpd-<version>-samplib.xmit` | the sample library: STC procedure and configuration pattern |
| `httpd-<version>-alloc.jcl` | job `HTTPDALC`: allocates the datasets SMP installs into — **run once**, for a first installation only |
| `httpd-<version>-inst.jcl` | job `HTTPDINS`: receives everything and applies it. **It ends after the APPLY** — the function is applied and not accepted ([step 6](#6-install)) |
| `httpd-<version>-accept.jcl` | job `HTTPDACC`: accepts the function and scratches the staging library. You submit it when you have tried the product ([step 10a](#10a-accept-the-sysmod)) |
| `httpd-webroot.img` | the document root as a UFS disk image of format 2, which needs UFSD 2.0 — outside SMP, see [step 9](#9-the-webroot-disk) |

The load library holds five modules:

| Module | What it is |
|--------|------------|
| `HTTPD` | the server itself — the only one a started task names |
| `HTTPDSRV` | display module: server control blocks (`/.dsrv`) |
| `HTTPDM` | display module: arbitrary storage (`/.dm`) |
| `HTTPDMTT` | display module: Master Trace Table, i.e. the console log (`/.dmtt`) |
| `ABEND0C1` | a deliberate-abend diagnostic used to exercise storage reclaim |

**Only `HTTPD` runs unless you ask for the others.** Since 4.0.0 no module is
reachable unless a `MOD=` line in the configuration member names it, so the four
above are inert on a fresh install. That is deliberate: `/.dm` and `/.dmtt` hand
out arbitrary storage and the console log, and `ABEND0C1` abends on purpose.
See [step 7](#7-install-the-procedure-and-the-configuration).

> **The four are diagnostic, debugging and development tools.** They ship so
> that a problem on a live system can be looked at without a private build —
> reading a control block beats guessing at one, and `/.dmtt` is often the
> fastest way to the console log. They are not production endpoints: a server
> whose job is hosting an API has no business offering an arbitrary-storage
> reader alongside it, and each of them needs an `AUTH=` of its own the moment
> you route to it. Every 4.x release up to and including this one delivers
> them.
>
> Nothing depends on them. `HTTPD` is the only module the started task names,
> and a server that never routed to the other four behaves the same without
> them.

The sample library holds three members: `HTTPD` (the started task procedure),
`HTTPPRM0` (the configuration pattern) and `HTTPWEBR` (a job that allocates the
dataset the webroot image is uploaded to).

Where everything ends up:

```
HTTPD.LINKLIB     the load modules -- point STEPLIB here
HTTPD.SAMPLIB     the patterns you copy from in step 7
HTTPD.AHTTPLOD    SMP's distribution library, filled by the accept job
HTTPD.WEBROOT.UFS the document root, if you upload the shipped one (step 9)
```

The last one is not SMP's: it is a filesystem image, and it holds site content
that an `APPLY` must never touch. Step 9 is where it comes from.

---

## 2. Prerequisites

- **MVS 3.8j** on Hercules, up and IPLed, with SMP 4 usable (the `SMPREC` and
  `SMPAPP` procedures and the `SYS1.SMP*` datasets — present on TK4-/TK5 and
  MVS/CE as shipped).
- **RAKF** — see [Authorisation](#authorisation) below. HTTPD does not start
  without either RAKF or an APF list entry, and no configuration option turns
  that off.
- **UFSD 2.0.0 or later**, only if you want to serve static files — see below.
  The archive ships a document root for it as a disk image (step 9).
- **mvsMF**, only if you want the REST API the shipped configuration routes to
  — see below.
- A userid authorised to submit jobs, to update a PROCLIB in the started-task
  concatenation, and to update a PARMLIB.
- A way to upload a **binary** file to the host — see step 3.
- Roughly 15 cylinders of DASD: 10 for the two libraries the allocation job
  creates, the rest for the two TSO RECEIVE targets. One of those, the staging
  library, is scratched again by the last step of the accept job.

### UFSD is optional, and what it costs you is static files

HTTPD serves static content from the **UFSD filesystem and nowhere else** — the
DD-based document root of 3.3.x is gone (4.0.0). `DOCROOT` names a UFS path, so
without the UFSD started task there is nothing to serve statically.

Nothing about the *install* needs it: the SYSMOD declares no prerequisite and
`libufs` is linked statically into the load modules. HTTPD does not contact
UFSD when it starts and does not check that UFSD runs: it only creates the
control block of its file system. It asks UFSD for a session when a request
first needs the file system and gives it back when the request is done. When it
gets none, HTTPD writes `HTTPD043W` (see below), the request is answered `503`,
and the next request asks again.

The server starts, listens, and every `MOD=` route is dispatched as usual. What
fails is whatever needs the file system: static file requests, and the calls a
module makes into it (the USS file services of mvsMF, for one). A module that
does not use the file system is not affected. A CGI-only HTTPD is an ordinary
deployment.

**`HTTPD044W` does not say that UFSD is down.** The message

```
HTTPD044W UNABLE TO INITIALIZE FILE SYSTEM
```

appears only when HTTPD cannot create that control block, which is a failed
storage request. A server that wrote it has no file system handle, and every
request for a file gets `404`. A start without UFSD prints no message about it.

**Without UFSD, the first file request writes `HTTPD043W`.** When HTTPD gets no
session from UFSD, it writes

```
HTTPD043W UFSD NOT REACHABLE OR A DIFFERENT LEVEL, FILES UNAVAILABLE
```

at most once in 60 seconds, and the request gets `503 Service Unavailable` with
the body `503 file system not available: UFSD not reachable or a different
level`, not `404`. The text names no cause, because UFSD that does not run and
UFSD of the other line (see below) look alike from HTTPD. The next request asks
for a session again, so files are served as soon as UFSD runs, without a restart
of HTTPD. If every request for a file gets `503`, check that UFSD runs and that
it is a UFSD 2.0. The same holds when UFSD is stopped or restarted while HTTPD
runs, on a connection that stays open too. If every request gets `404`, look for
`HTTPD046E` on the console and check that the image is mounted at the `DOCROOT`
(step 9). A server started with `UFS=0` has no file system handle and keeps the
`404`.

**HTTPD 4.7 needs UFSD 2.0.0 or later, of the 2.x line.** A release candidate
of 2.0.0 is below that minimum. UFSD 1.x does not work with it, and the other
way round: this HTTPD gets no session from a UFSD 1.x, and HTTPD 4.6.0 or
earlier gets none from a UFSD 2.0. The build for UFSD 1.5.x is HTTPD 4.6.0.
The SYSMOD does not carry this as a prerequisite (SMP4 `REQ` means one exact
level), so the level is yours to check. The range is the `[dependencies]` entry
of `mbt.toml`.

Note that `HTTPD001I` reads `READY - SERVING /www` with or without UFSD: it
names the **configured** document root, not a working filesystem, so it is no
proof that files are served. On a deployment that will never have UFSD, `UFS=0`
in the configuration member skips the creation of the control block; the server
then serves no file at all.

With UFSD there, the archive has a document root ready for it —
`httpd-webroot.img`, a formatted filesystem holding the welcome page, which
[step 9](#9-the-webroot-disk) uploads and mounts.

Install HTTPD now and add UFSD later if you want it:
<https://github.com/mvslovers/ufsd/releases>, with its own guide at
[ufsd/docs/installation.md](https://github.com/mvslovers/ufsd/blob/main/docs/installation.md).

Note that UFSD has to be **running**, not just installed — it is a started task
HTTPD talks to across address spaces.

### mvsMF is what the shipped configuration expects

`HTTPPRM0` ships with four active routes, all of them to **mvsMF** — the
z/OSMF-compatible REST API, which is a separate product:

```
MOD=MVSMF /zosmf/info                    AUTH=NONE
MOD=MVSMF /zosmf/services/authenticate   AUTH=NONE
MOD=MVSMF /zosmf/restconsoles/*          AUTH=TOKEN RES=FACILITY:MVSMF.CONSOLE
MOD=MVSMF /zosmf/*                       AUTH=TOKEN
```

The first two carry `AUTH=NONE` on purpose: they are not gated by HTTPD
because mvsMF decides for them. **Neither is anonymous.** Without a credential
`/zosmf/info` answers `401` like every other mvsMF path — there is no
anonymous reachability probe — and the token login endpoint has to be reached
even when the login fails, so that it can answer with the z/OSMF-shaped `401`.
The catch-all behind them is where the datasets, jobs and files live, and it is
gated by HTTPD as well. First match wins, so the order matters. mvsMF's own
installation guide has its side of this.

The third line is the **console service**. It issues operator commands, such as
stopping a started task or varying a device. So the console gets a route of its
own that also needs READ on the RAKF resource `FACILITY MVSMF.CONSOLE` — define
it in step 8.

`RES=` on an mvsMF route needs mvsMF 1.4.0 or later. From that level on, mvsMF
checks READ on `FACILITY MVSMF.CONSOLE` itself, under the user's own identity,
and refuses every user (`500`, category 4) until the profile is defined.

HTTPD's check comes first and answers `403` to a user without READ. Keep the
route and its `RES=`. The route has to stand **before** `/zosmf/*`: listed after
the catch-all it is never reached, and nothing warns you.

If mvsMF is not installed, HTTPD starts and those routes register normally — the
program is not looked for until a request first matches. The failure then shows
up per request as

```
HTTPD908E EXTERNAL PROGRAM MVSMF was not found
```

Comment the four lines out, or install mvsMF:
<https://github.com/mvslovers/mvsmf/releases>. Its load library has to be in the
STC's STEPLIB concatenation — HTTPD dispatches a module through the MVS LINK
SVC, which searches the task's own libraries.

#### mvsMF's jobs API and the JES2 DDs

The same mechanism decides more than where the module is found. A module runs
**in HTTPD's task**, so every ddname it opens has to be allocated by the STC
procedure — a CGI has no allocations of its own.

mvsMF's jobs API reads the JES2 checkpoint and spool. Up to mvsMF 1.3.0 it
opens them by DD name, so the procedure has to allocate them:

```
//HASPCKPT DD  DISP=SHR,DSN=SYS1.HASPCKPT,UNIT=3350,VOL=SER=MVS000
//HASPACE1 DD  DISP=SHR,DSN=SYS1.HASPACE,UNIT=3350,VOL=SER=SPOOL1
```

**Check `UNIT` and `VOL=SER` against your own JES2 procedure** before the first
start — they are site values, not constants, and the ones above are only what
the pattern has always carried.

With mvsMF 1.4.0 and later the two DDs are optional: its jobs API allocates the
JES2 checkpoint and spool data sets itself when the procedure has no DD for
them, and a DD in the procedure still wins. The exception is a JES2 whose
`$DSNPRFX` is not `SYS1` — there the DDs stay mandatory, because the allocation
only looks for the `SYS1` names. The procedure shipped with this release
(`samplib/httpd`) carries both DDs as comment lines. Uncomment them if you run
mvsMF 1.3.0 or earlier or a `$DSNPRFX` other than `SYS1`; leaving them active
elsewhere is harmless.

Where the DDs are needed (mvsMF 1.3.0 or earlier, or a `$DSNPRFX` other than
`SYS1`) and missing, the server starts normally and everything else works. The
jobs API does not — and it does not fail uniformly:

| request | answer |
|---|---|
| job list (`GET /zosmf/restjobs/jobs`) | `500`, `REASON_INCORRECT_JES_VSAM_HANDLE` |
| anything resolving one job by name and id, including spool retrieval | **`404` job not found** |

The 404 is the one to know about. `find_job_by_name_and_id()` returns NULL
whether JES2 is unreachable or the job genuinely is not there, and its callers
report the second. A client is told the job does not exist while it does — so
read the console, not the status code:

```
IEC130I HASPCKPT DD STATEMENT MISSING
Unable to open checkpoint dataset DD:HASPCKPT
MVSMF201E UNABLE TO OPEN THE JES2 CHECKPOINT AND SPOOL DATA SETS
```

Job submit is unaffected; it dynallocs its own INTRDR.

If you serve no JES2 traffic at all, the DDs can go. Nothing else in HTTPD opens
them.

### RAKF is required for logins

HTTPD has no user database of its own. Every login — the HTML form, HTTP Basic,
and the token endpoint — is verified by RAKF (RACINIT, SVC 244), and a `RES=`
route option is checked against a RAKF profile under the logged-in user's
identity. **On a system without RAKF nobody can log in.**

A server whose routes are all `AUTH=NONE` never authenticates anybody and does
not need RAKF for that — but it still needs it for authorisation, below.

The setup — the `HTTPD` user and its group — is step 8.

### Authorisation

HTTPD is link-edited `AC(1)` and needs to be APF-authorised: without it the LINK
SVC that dispatches every module and the RACF services behind every login are
both unavailable.

It obtains authorisation itself at startup, which goes through **SVC 244 — and
that comes from RAKF**. The clean alternative is to add **every library that
the `STEPLIB` of the procedure names** to the APF list in
`SYS1.PARMLIB(IEAAPF00)`: `HTTPD.LINKLIB`, and with it each library
concatenated to it, for example `MVSMF.LINKLIB` of mvsMF. A `STEPLIB` with one
library that is not in the list is not authorised at all. On MVS 3.8j the APF list is only read
at IPL, but the library name carries no version (since 4.1.0): the entry is
added once, costs one IPL, and stays right for every later release. An entry
is the data set name and the volume, so keep the library on that volume. An
entry whose data set no longer exists on that volume stays valid for any data
set created later under that name on that volume: remove a stale entry at the
next IPL.

An entry covers the whole library, not only HTTPD: any program that is stored
there with `AC(1)` runs authorised. Let only users whom you trust write to the
libraries in the list.

With RAKF 2 the SVC 244 is asked for under the user `HTTPD`, so that user's
group needs READ on `FACILITY SVC244` (step 8).

**With neither, HTTPD does not start.** Unlike FTPD, which warns and keeps
running, HTTPD treats this as fatal:

```
HTTPD012E HTTPD UNABLE TO DYNAMICALLY OBTAIN APF AUTHORIZATION
```

and `main()` returns the failing setup's return code without starting a
listener. Resolve this before step 5 — an install that completes cleanly will
still not start.

The two routes are not equivalent in one respect that matters if you ever have
to debug HTTPD. An **APF entry** authorises the job step *before* program fetch,
so MVS loads HTTPD into subpool 252 **key 0** — authorised code must not be
patchable by problem-key code. **SVC 244** sets `JSCBAUTH` *after* the fetch and
cannot relabel storage that is already allocated, so the module stays key 8.
HTTPD runs problem state key 8 either way, which means that under an APF entry
it must never store into its own module storage. It does not, as of 4.0.0: the
server block is `main()`'s automatic storage, and the state that used to be
file-scope — the codepage pair, the saved STC ACEE, the Basic realm — lives
there with it (issue #197).

You do not have to work out which route you got: HTTPD says so at startup, on
the line after the version banner.

```
HTTPD002I AUTHORIZED BY LIBRARY (MODULE KEY 0)     APF list entry
HTTPD002I AUTHORIZED BY SVC (MODULE KEY 8)         SVC 244, from RAKF
```

The key is inferred from the route rather than measured — an authorised job step
has its module fetched key 0, an unauthorised one key 8, and SVC 244 arrives too
late to change either. Neither line is a warning: both routes end in an
authorised started task, and which one you want is a site decision. Quote the
line in a bug report — it decides the storage key HTTPD's own module runs in.

### Authors of server modules: the HTTPD level

A server module that calls `http_new_session()` learns **why** a call failed only
from HTTPD 4.5.0: `-2` RACF refused the logon, `-3` no free session slot, `-4`
out of storage or RACF could not be asked. An earlier HTTPD returns `-1` for every
failure. A module that must also run on an earlier HTTPD treats `-1` as a generic
error, not as "not authenticated". The function vector has no run-time test for
the entry; see [server-modules.md](https://github.com/mvslovers/httpd/blob/main/docs/server-modules.md) for the values and the
duty to call `http_logout()`. The SYSMOD declares no requirement for this: it is
a note for the module author, not a prerequisite.

---

## 3. Upload the two XMIT files

Both `.xmit` files are EBCDIC NETDATA streams. Upload them **in binary** — no
ASCII/EBCDIC translation, no CRLF conversion — into sequential datasets with
`RECFM=FB LRECL=80 BLKSIZE=3120`.

**The dataset names are yours to choose.** The install job names them on its
own `RECEIVE` commands, so nothing depends on what you call them; you will
enter them once in step 6. This guide uses `IBMUSER.HTTPD.LOAD.XMIT` and
`IBMUSER.HTTPD.SAMP.XMIT`.

Whether you have to allocate them first depends on the upload path: **FTPD**
and **IND$FILE** create the dataset from the attributes you supply, mvsMF and
most other FTP servers need it to exist. Where a method says *pre-allocate*,
allocate both as `DSORG=PS, RECFM=FB, LRECL=80, BLKSIZE=3120` — 50 tracks
primary for the load XMIT (roughly 800 KB), 5 for the sample library, secondary
about 10% of each. Method b) below shows this with zowe; TSO or ISPF 3.2 does
the same job.

The third file that has to reach the host, `httpd-webroot.img`, is **not** one of
these: it is a filesystem image with its own record format, it is not received
by anything, and it is only needed once the server runs. It has its own step —
[step 9](#9-the-webroot-disk) — and nothing here applies to it.

Pick **one** method:

### a) FTP — mvslovers/ftpd (no pre-allocation)

FTPD creates the datasets from the attributes it is given (default port 2121):

```
ftp -P 2121 your-mvs-host
> binary
> put httpd-<version>-load.xmit    'IBMUSER.HTTPD.LOAD.XMIT'
> put httpd-<version>-samplib.xmit 'IBMUSER.HTTPD.SAMP.XMIT'
> quit
```

This is also the upload path to prefer when you are **upgrading**: the HTTPD you
are replacing is the one serving mvsMF, so uploading through mvsMF means
uploading through the thing you are about to stop.

### b) mvsMF (z/OSMF-compatible REST API), via zowe

Only when a *different* server is up, or you are not replacing this one. It
requires the datasets to **exist first**, so allocate them, here with zowe
itself:

```
zowe files create ps "IBMUSER.HTTPD.LOAD.XMIT" \
     --recfm FB --lrecl 80 --blksize 3120 --size 50TRK
zowe files create ps "IBMUSER.HTTPD.SAMP.XMIT" \
     --recfm FB --lrecl 80 --blksize 3120 --size 5TRK
```

then upload:

```
zowe zos-files upload file-to-data-set httpd-<version>-load.xmit \
     "IBMUSER.HTTPD.LOAD.XMIT" --binary
zowe zos-files upload file-to-data-set httpd-<version>-samplib.xmit \
     "IBMUSER.HTTPD.SAMP.XMIT" --binary
```

`--size` sets the primary allocation and gives you a secondary of about 10% of
it. The values above are for a 3390 and leave room to spare — the load XMIT is
roughly 800 KB, the sample library about 22 KB. On a smaller device, or if
you hit an `SB37`, raise them.

### c) Another FTP server (pre-allocate)

*Pre-allocate* both datasets, then transfer **binary** into them — a plain
`binary` + `put`. Any `SITE` keywords for dataset attributes vary between
MVS 3.8j TCP/IP stacks (they are **not** the z/OS syntax); pre-allocating makes
them unnecessary.

### d) IND$FILE (3270 emulator)

No pre-allocation needed. Use your emulator's file transfer in **binary** mode
(no ASCII/CRLF translation) with `RECFM=FB LRECL=80 BLKSIZE=3120`. The exact
option syntax is client-dependent — consult its file-transfer documentation.
[Step 9](#9-the-webroot-disk) walks an IND$FILE upload through in full, for the
webroot image; the same emulator handling applies here.

---

## 4. Allocate the product datasets

Submit `httpd-<version>-alloc.jcl` once, for a first installation, after you
have named the volumes.

It creates `HTTPD.LINKLIB` and `HTTPD.AHTTPLOD` and nothing else.
The libraries the next step receives into are deliberately **not** allocated
here: TSO RECEIVE creates its own target and refuses to merge into an existing
dataset.

**Name the volumes.** Every library is allocated on a volume you name, never on
whatever `SYSDA` happens to pick. The job is a procedure, `SMPALLOC`, with two
parameters:

| Parameter | Volume of | Default |
|-----------|-----------|---------|
| `TGTVOL` | `HTTPD.LINKLIB`, the target library SMP installs into | `MVSRES` |
| `DLBVOL` | `HTTPD.AHTTPLOD`, the distribution library the accept job fills | `SMP000` |

The defaults are the volumes of an MVS/CE system, as the header of the job says;
on MVS/CE the job ran with them, both steps RC 0. **On TK5 write `TGTVOL=TK5RES` and `DLBVOL=TK5DLB`**,
on the `EXEC ALLOC` statement at the end of the job:

```
//ALLOC   EXEC SMPALLOC,TGTVOL=TK5RES,DLBVOL=TK5DLB,COND=(0,NE,CHECK)
```

Leave the `COND` as it is. On any other system use the volumes you want the
libraries on. A volume that is not mounted does not fail the job, it holds it:
the console shows `IEF238D … REPLY DEVICE NAME OR 'CANCEL'`. Reply `CANCEL`,
correct the volume and submit the job again (the header of the job says so;
that case was not run here). If the system already has an `IEAAPF00` entry for
`HTTPD.LINKLIB`, set `TGTVOL` to the volume that entry names, as
[Authorisation](#authorisation) explains.

The job runs two steps:

| Step | What it does |
|------|--------------|
| `CHECK` | looks in the catalog for both libraries. It ends RC 0 when neither exists and RC 8 when either does |
| `ALLOC` | allocates the two libraries. Runs only when `CHECK` ended RC 0 |

**A good run.** On a system without HTTPD libraries `CHECK` prints
`IDC3012I ENTRY HTTPD.LINKLIB NOT FOUND` and the same for `HTTPD.AHTTPLOD`:
that is the answer the job wants, and the step ends `COND CODE 0000`. `ALLOC`
ends `COND CODE 0000` too, and its `IEF285I` lines show both libraries
`CATALOGED`, on the volumes you named (`TK5RES` and `TK5DLB` in the run on TK5).

**A second run does nothing.** When either library is already catalogued,
`CHECK` lists it and ends `COND CODE 0008`, `ALLOC` is skipped
(`IEF202I … STEP WAS NOT RUN BECAUSE OF CONDITION CODES`) and nothing is
allocated. The job ends with RC 8, which is the correct answer on a system
that has the libraries; see the upgrade note below.

> **Run this once.** There is no DELETE step in it, on purpose. After the
> accept job, `HTTPD.AHTTPLOD` holds SMP's accepted copy of the modules; a
> re-run that scratched it would leave the SMP inventory reporting an install
> that is no longer on the system, and nothing would say so. To start over, cut
> the FMID out of the inventory first — see
> [Removing HTTPD](#12-removing-httpd). It is `UCLIN`, not `REJECT`: an
> accepted function SYSMOD refuses both `RESTORE` and `REJECT`.
>
> **Skip this step entirely when upgrading from 4.1.0 or later.** The names no
> longer change between releases, so `HTTPD.LINKLIB` and `HTTPD.AHTTPLOD` are
> already allocated and already hold the previous release — which is exactly
> what the APPLY expects to find and replace. The `CHECK` step ending RC 8 is
> that situation, not an error to work around.
>
> **Coming from 4.0.x**, install 4.1.0 first, following
> [section 12a](#12a-upgrading-from-40x) — that is where this step runs. Then
> upgrade to 4.2.0, 4.3.0, 4.4.0, 4.5.0, 4.6.0 and this release, skipping it each
> time.

### A library that SMP does not own

The job allocates `HTTPD.LINKLIB` and `HTTPD.AHTTPLOD` new, and it does not do
that over a name that is already catalogued. A system can have such a library
without an SMP installation behind it:

- TK5 Update 6 comes with HTTPD 4.5.1 in `HTTPD.LINKLIB`. It has more that you
  keep; [TK5 Update 6](#tk5-update-6) below says what.
- Earlier levels of TK5, such as Update 5, ship HTTPD 3.3 in `HTTPD.LINKLIB`.
- On MVS/CE somebody may have filled `HTTPD.LINKLIB` by hand, with the `HTTPD`
  module and whatever was copied in beside it (an mvsMF module, for one).

SMP owns none of the members of such a library, and a SYSMOD cannot replace
what it does not own. This guide installs only into a library the allocation
job created, so the existing one is moved out of the way first and the install
then runs as on a first installation. The old library stays on the disk until
the new server has started, which is also your way back.

**The `CHECK` step stops the job when it finds such a library.** It ends
RC 8, lists the catalogued library and `ALLOC` does not run, so nothing is
allocated and nothing is half-created. That is the signal to follow the points
below. (Before the `CHECK` step existed, the job ended `COND CODE 0000` on a
name that was already catalogued and left an uncatalogued copy of the new
library on the volume, with only an `IEF287I … NOT CATLGD 2` line in the job
log. If you ran such a job, scratch that stray copy on the volume the
following `IEF287I` line names, with ISPF 3.4 and that volume serial, before you
continue. Both libraries carry the same name, so scratch only on that volume:
a delete through the catalog would remove the old library, not the stray one.)

1. **Stop the server that uses the library**, whatever its procedure is
   called. A library in use cannot be renamed: the rename
   job starts and then waits, without ending, until the server is gone.
2. **List the members** (ISPF 3.4) and write
   down everything that is not one of HTTPD's own modules. You deal with it in
   the last point.
3. **Rename the library** with IDCAMS. It changes the catalog entry and the
   entry on the volume together:

   ```jcl
   //HTTPDREN JOB (SYS),'HTTPD RENAME',
   //             CLASS=A,MSGCLASS=H,MSGLEVEL=(1,1),
   //             REGION=4096K
   //RENAME   EXEC PGM=IDCAMS
   //SYSPRINT DD  SYSOUT=*
   //SYSIN    DD  *
     ALTER HTTPD.LINKLIB NEWNAME(HTTPD.OLD.LINKLIB)
   /*
   ```

   Expect `IDC0531I ENTRY HTTPD.LINKLIB ALTERED` and `COND CODE 0000`, and
   check it in ISPF 3.4: `HTTPD.OLD.LINKLIB` is listed and `HTTPD.LINKLIB` is
   gone. The procedure of the old server still
   names `HTTPD.LINKLIB` in its `STEPLIB`; point it at the new name if the old
   server is to stay startable, and leave it alone if it is not.
4. **Look at the APF list** (`SYS1.PARMLIB(IEAAPF00)`) for `HTTPD.LINKLIB`;
   [Authorisation](#authorisation) says why it matters, and that every other
   library of the `STEPLIB` needs an entry too. An entry is a data set
   name *and a volume*, and it authorises whichever data set carries that name
   on that volume. If there is one, allocate the new library on the volume it
   names: put that volume in `TGTVOL` of the allocation job
   ([step 4](#4-allocate-the-product-datasets)). Without that the new library may
   land on another volume, the entry no longer matches it, and HTTPD falls back to SVC 244 (`HTTPD002I`
   says which route it got). Moving the entry to the new volume instead costs an
   IPL, because the list is read only then. An entry whose data set no longer
   exists on its volume stays valid for any data set created later under that
   name on that volume, so remove a stale entry at the next IPL.
5. **Install** as on a first installation: steps 3, 4 and 6, and the accept job
   ([step 10a](#10a-accept-the-sysmod)) once the new server runs. The `DELOLD`
   step of the install job scratches `HTTPD.HTTPLOAD` and `HTTPD.SAMPLIB`; if
   you keep something of your own under either name, rename it the same way
   first.
6. **Start the new server and read its banner** (step 10), then deal with what
   was not HTTPD's. A module of another product is best installed again by that
   product's own guide; `IEBCOPY` from `HTTPD.OLD.LINKLIB` will do if all you
   need is the server running. Scratch `HTTPD.OLD.LINKLIB` only when everything
   runs from the new library.

### TK5 Update 6

TK5 Update 6 comes with HTTPD 4.5.1 installed, **outside SMP**: a `LIST CDS`
finds neither the SYSMOD `THTP451` nor a load module `HTTPD`. Installing a
package on it is a **first installation, not an upgrade**. You install the
release you want directly, without the releases in between. The steps below
were run on a throwaway TK5 Update 6 system with a package built from the
development source of 4.6.0. The rename, the allocation job, the install job,
the start and the accept job were run again with a test package of 4.7.0.

**Upgrade UFSD to 2.0 first.** HTTPD 4.7 works with UFSD 2.0 only, and
Update 6 comes with UFSD 1.5.2. Follow "TK5 Update 6" in the "Upgrading to UFSD
2.0.0" chapter of the UFSD User's Guide. It stops HTTPD and converts the webroot
disk.

**The file requests of mvsMF stop working with this upgrade.** Update 6 comes
with mvsMF 1.4.1. With HTTPD 4.7.0 and UFSD 2.0, its data set and job requests
work, but a list of a directory answers with status 404 and the read of a file
with 500. The file requests come back with mvsMF 1.6.0, which is built for
UFSD 2.0. If you cannot do without them, stay on UFSD 1.5.2 until you have it.

| On the system | What you do |
|---|---|
| `HTTPD.LINKLIB`, the five load modules | rename it to `HTTPD.OLD.LINKLIB` |
| `HTTPD.SAMPLIB` | nothing: the install job replaces it |
| `SYS2.PROCLIB(HTTPD)` | **keep it**, see point 6 |
| `SYS2.SYSINLIB(HTTPPRM0)`, the configuration | keep it |
| RAKF: the user `HTTPD` and the profile `MVSMF.CONSOLE` | keep them, skip step 8. If you never set a password for `HTTPD` yourself, set one now (step 8) |
| `HTTPD.WEBROOT.UFS`, mounted by UFSD at `/www` | it is of format 1: the UFSD 2.0 upgrade converts it (step 9) |
| `MVSMF.LINKLIB` | leave it: it is mvsMF's library |

1. Upload the two XMIT files ([step 3](#3-upload-the-two-xmit-files)). FTPD
   stays up while HTTPD is stopped; mvsMF runs inside HTTPD and does not.
2. Stop HTTPD with `/P HTTPD` and wait for `$HASP395 HTTPD ENDED`. A running
   HTTPD holds `HTTPD.LINKLIB`, and the allocation job waits with `IEF099I`.
3. Rename the library with the job of point 3 above.
4. Submit the allocation job with `TGTVOL=TK5RES` and `DLBVOL=TK5DLB`
   ([step 4](#4-allocate-the-product-datasets)). `CHECK` and `ALLOC` end RC 0.
   Without the rename, `CHECK` ends RC 8 and nothing is allocated.
5. Submit the install job ([step 6](#6-install)); change only the two dataset
   names on the `RECEIVE` commands. Every step ends `COND CODE 0000`, the APPLY
   included, with five `HMA2380` lines and no `HMA2240`. The step `DELOLD`
   deletes the `HTTPD.SAMPLIB` of Update 6 and the job receives a new one; if
   you changed a member in it, rename `HTTPD.SAMPLIB` first.
6. **Do not copy the sample procedure over `SYS2.PROCLIB(HTTPD)`.** The
   procedure of Update 6 has mvsMF's library in its `STEPLIB` and takes the
   configuration from `SYS2.SYSINLIB` (the comment lines are left out here):

   ```
   //HTTPD    PROC M=HTTPPRM0,
   //            D='SYS2.SYSINLIB',
   //            STCUSER=HTTPD,
   //            STCGRP=USER
   //HTTPD    EXEC PGM=HTTPD,REGION=8M,TIME=1440,
   //            PARM='STCUSER=&STCUSER STCGROUP=&STCGRP'
   //STEPLIB  DD  DISP=SHR,DSN=HTTPD.LINKLIB
   //         DD  DISP=SHR,DSN=MVSMF.LINKLIB
   ```

   The `STCGRP=USER` of that procedure only changes the group that the message
   `HTTPD004I` shows; the server runs in the group of the entry of the user
   `HTTPD` (step 8).

   The sample has neither the library of mvsMF nor that Parmlib data set.
   Started as it is, it ends with
   `IEF453I ... JOB FAILED - JCL ERROR`, because TK5 has no `SYS2.PARMLIB`. With
   `D='SYS2.SYSINLIB'` it starts, but without mvsMF: a request under `/zosmf/`
   gets `503`, and the console shows
   `HTTPD908E EXTERNAL PROGRAM MVSMF was not found`. The procedure that is on
   the system works unchanged with the new library.
7. Start HTTPD with `/S HTTPD`. `HTTPD000I` names the new release
   ([step 10](#10-start-and-verify)).
8. Accept the SYSMOD when you have tried the server
   ([step 10a](#10a-accept-the-sysmod)).

Update 6 has no APF entry for HTTPD, so point 4 above does not apply and
`HTTPD002I` says `AUTHORIZED BY SVC`. Its RAKF is 2.1.1: what this guide says
about RAKF 1.2.x on TK5 is for TK5 before Update 6.

**The way back.** The old server works with UFSD 1.x only: on UFSD 2.0 it
answers a page with status 404. So going back to it with its files means going
back to UFSD 1.5.2 too (see the UFSD User's Guide). As long as
`HTTPD.OLD.LINKLIB` exists, you can run the old server again: stop HTTPD,
rename `HTTPD.LINKLIB` to `HTTPD.NEW.LINKLIB` and `HTTPD.OLD.LINKLIB` to
`HTTPD.LINKLIB`, and start it when UFSD 1.5.2 runs again. SMP still records the
new release then, so rename the libraries back before you run another SMP job
for HTTPD.

---

## 5. Stop a running HTTPD

Relevant when you are upgrading, and on a system that runs an HTTPD that SMP
does not know ([TK5 Update 6](#tk5-update-6)). Since 4.1.0 it is **not
optional**.
The APPLY deletes the old modules from `HTTPD.LINKLIB` and writes the new ones
there — the one library, the same one a running HTTPD has its modules loaded
from, because the names no longer carry a version. Up to 4.0.2 each release had
its own library and an older server could keep running through the install;
that is no longer true.

```
/P HTTPD
```

Two things worth knowing before you do:

- **HTTPD refuses to start a second instance on a port already served**
  (`HTTPD037E`), so a forgotten `/P` becomes a refused start rather than a
  confusing half-working one. That check is keyed by port, so a deliberate
  second server on another port still starts — which is a good way to try a new
  build without touching the running one.
- If mvsMF is your upload or console channel, stopping HTTPD takes it with it.
  Have another way in (FTPD, TSO, the Hercules console) before you stop the
  server.

**`/P HTTPD` returns at once; the server does not end at once.** With clients
still connected, the workers are waited for one by one, and the address space
needs about 45 to 50 seconds to end (measured with six keep-alive clients). Wait
for `$HASP395 HTTPD ENDED` before you submit the install job, because the APPLY
writes into the library the old server still has open, and before any `/S HTTPD`
([restarting](#restarting), step 10).

---

## 6. Install

Open `httpd-<version>-inst.jcl` and replace the two placeholder dataset names
with what you uploaded in step 3:

```
  RECEIVE INDSN('CHANGE.ME.HTTPLOAD') -     <- IBMUSER.HTTPD.LOAD.XMIT
  RECEIVE INDSN('CHANGE.ME.SAMPLIB') -      <- IBMUSER.HTTPD.SAMP.XMIT
```

On TK5 those are the only lines you have to change. **On MVS/CE, name the
volume**: add a `VOLUME()` operand to both of these `RECEIVE` commands (steps
`RECV1` and `RECV2`) — `PUB000` on a stock MVS/CE, or another volume of yours.
TSO RECEIVE creates its target itself and has to find a volume to put it on;
whether it finds one depends on the system, and an explicit volume costs
nothing where it would have found one anyway. For the load library:

```
  RECEIVE INDSN('IBMUSER.HTTPD.LOAD.XMIT') -
    DATASET('HTTPD.HTTPLOAD') -
    VOLUME('PUB000')
```

Submit it.

**The install job ends after the APPLY.** It runs six steps, each conditional on
the one before, so it stops at the first failure rather than building on it:

| Step | What it does |
|------|--------------|
| `DELOLD` | scratches the RECEIVE targets, so the job can be re-run |
| `RECV1` | load XMIT → `HTTPD.HTTPLOAD` (a staging library) |
| `RECV2` | samplib XMIT → `HTTPD.SAMPLIB` |
| `RECV` | receives the SYSMOD into the SMP inventory |
| `APPLYCHK` | dry run — `APPLY` only proceeds if this ends RC 0 |
| `APPLY` | deletes the previous release's modules from `HTTPD.LINKLIB`, then copies the five new ones in |

The SYSMOD travels inline in the job — there is no third file to upload.

The step that makes this level the one SMP keeps, the ACCEPT, is **not** in
this job. It is `httpd-<version>-accept.jcl`, a job of its own that you submit
when you have tried the product ([step 10a](#10a-accept-the-sysmod)). Until then
the function is applied and not accepted, and the staging library
`HTTPD.HTTPLOAD` is still on the disk.

**What a good run looks like.** Every step `COND CODE 0000`, and in the SMP
output (these lines are from an upgrade from 4.6.0 to 4.7.0; yours name
`THTP471`, and on an upgrade from 4.7.0 the `HMA2240` line names `HTPLINK`, not
`LINKLIB`):

```
HMA3930    SYSMOD THTP470 SUCCESSFULLY RECEIVED
HMA2240    SUCCESSFULLY DELETED LMOD HTTPD ON LINKLIB LIBRARY
HMA2380    COPY SUCCESSFUL - MOD=HTTPD - LMOD=HTTPD - LIBRARY=HTPLINK - SYSMOD=THTP470 - RETURN CODE=00
```

**Two DD names for one library.** From 4.7.0 on, SMP installs `HTTPD.LINKLIB`
through the DD name `HTPLINK`. Releases up to 4.6.0 used `LINKLIB`, and SMP
keeps the DD name with every module it installs, so the delete of the 4.6.0
modules still goes by `LINKLIB`. The jobs therefore carry both
`//HMASMP.LINKLIB` and `//HMASMP.HTPLINK`, both naming `HTTPD.LINKLIB`.
**Do not take the `LINKLIB` statement out.** Without it the `LINKLIB` of the SMP
procedure applies, which is `SYS1.LINKLIB`: on an upgrade SMP then deletes the
members of those five names there, with the same `HMA2240` lines and the same
return code as a good run. On an MVS/CE test system with stand-in members of
those names in `SYS1.LINKLIB`, all five were gone afterwards.

There is one `HMA2380` line **per module** — five of them, each on a single
line. A run that copies fewer has lost one, and the `APPLY` still ends
successfully, so count them. The `HMA2240` lines (also one per module) appear
only when a previous release was there to delete; on a first install there are
none.

> **On an upgrade the `APPLY` ends `COND CODE 0004`, and that is correct.** The
> deleted level has no `SMPSCDS` backup entry and never will, so SMP reports
> `HMA2461 … NOT FOUND ON SMPSCDS LIBRARY` *after* `HMA2270 … SUCCESSFULLY
> COMPLETED`. The install job ends there, and the accept job's `GUARD` does not
> look at the return code, so it is unaffected ([step 10a](#10a-accept-the-sysmod)).
> A first install ends RC 00 throughout.

**What the system looks like between the two jobs.** The function is `REC APP`:
received and applied, not accepted.

| | After the install job | After the accept job |
|---|---|---|
| `HTTPD.LINKLIB` | the five new modules | the same |
| `HTTPD.AHTTPLOD` | empty on a first installation; on an upgrade it still holds the **previous** release | the new release's modules |
| `HTTPD.HTTPLOAD` (staging) | there | scratched |
| `HTTPD.SAMPLIB` | there | there |
| `LIST CDS SYSMOD(THTP471)` | `STATUS = REC APP` | `STATUS = REC APP ACC` |
| `LIST ACDS SYSMOD(THTP471)` | not found | `STATUS = REC APP ACC RGN` |
| `RESTORE` | works on a first installation, refused on an upgrade | refused |
| `REJECT` | do not: it removes the SYSMOD from the SMP library of received SYSMODs and the accept job then fails | refused |

This is the state in which you try the product (steps 7 to 10); what you can and cannot do to take the function out again here is in [section 12](#applied-not-accepted-before-the-accept-job). `HTTPD.SAMPLIB`
and the procedure you copy from it do not depend on the accept job, and neither
does a running server.

**Then list the target library, and treat that as the actual result.** It is
the only check that distinguishes a real install from a silent one: SMP reports
the library by **ddname**, and a ddname says nothing about which dataset was
behind it, while a SYSMOD that does not own a module copies nothing and leaves
every condition code reading success. The sign of that case is the missing
`HMA2380` lines, not a `NOT SEL` in the element summary: on an upgrade a good
`APPLY` prints `NOT SEL` too, on a second line under each module, beside the
level it deleted. ISPF 3.4 lists the library, or:

```jcl
//LIST    EXEC PGM=IEHLIST
//SYSPRINT DD  SYSOUT=*
//DD1      DD  UNIT=SYSDA,VOL=SER=your-volume,DISP=SHR
//SYSIN    DD  *
 LISTPDS DSNAME=HTTPD.LINKLIB,VOL=SYSDA=your-volume
/*
```

`your-volume` is the volume the library is on. The `DD1` statement is
required: without it `IEHLIST` ends `IEH106I UNAVAILABLE DEVICE TYPE OR VOLUME
I.D. SPECIFIED`, whatever the `VOL=` operand says. That message also comes
back when the device type in `VOL=type=volser` does not match the volume.
`SYSDA=` worked on TK5 and on MVS/CE; `SYSALLDA=` did not on TK5. If your
system does not know `SYSDA`, write the volume's real device type instead
(`3350`, `3380` or `3390`), for example `VOL=3390=your-volume`.

The directory lists the five members `HTTPD`, `HTTPDSRV`, `HTTPDM`,
`HTTPDMTT` and `ABEND0C1`, and any module that was copied in beside them
(`MVSMF` is the usual one). `IEHLIST` prints each member's attributes only as
hex, so it does not show the `AC(1)` authorisation code; `AMBLIST` below
does.

SMP **copies** these modules rather than re-binding them, which is why the
`AC(1)` authorisation code on `HTTPD` and every module's custom entry point are
exactly what the build produced. `AMBLIST LISTLOAD OUTPUT=MODLIST` on `HTTPD`
reports `APFCODE 00000001` with `RENT`/`REUS` intact, so the library only needs
to be APF-authorised — the module already carries what it needs.

---

## 7. Install the procedure and the configuration

SMP does not touch your PROCLIB or PARMLIB, and that is deliberate: **the
product owns the patterns, your system owns the copies.** If SMP owned the
running procedure, every change you made to it would be silently replaced by
the next update. So this step is yours, and it is the one place where you have
to read what you are copying.

Copy from `HTTPD.SAMPLIB`:

| Member | Copy to | Adjust |
|--------|---------|--------|
| `HTTPD` | a PROCLIB in the started-task concatenation | usually not — `STEPLIB` already names this release's LINKLIB. Add mvsMF's library to it if you use mvsMF |
| `HTTPPRM0` | a PARMLIB | **yes — see below** |

`SYS2.PROCLIB` is the usual home for the procedure.

The third member, `HTTPWEBR`, is not copied anywhere: it is a job you submit
straight from the sample library when you get to [step 9](#9-the-webroot-disk).

### Which PARMLIB

**On TK5 Update 6 the procedure and the member are there already** (the member
is in `SYS2.SYSINLIB`); keep both ([TK5 Update 6](#tk5-update-6)).

The shipped procedure defaults to `D='SYS2.PARMLIB'`. **On TK5 that dataset
does not exist** — put the member in `SYS1.PARMLIB` and either edit `D=` in
your copy of the procedure, or override it when starting:

```
/S HTTPD,D='SYS1.PARMLIB'
```

On MVS/CE, `SYS2.PARMLIB` exists and the default is fine. `M=` selects the
member (default `HTTPPRM0`), so a second configuration can live alongside the
first.

### The STC identity — `STCUSER` and `STCGRP`

The shipped procedure logs the server on as the user `HTTPD` at startup, and
names the group `STARTED`:

```
//            STCUSER=HTTPD,
//            STCGRP=STARTED
//HTTPD    EXEC PGM=HTTPD,REGION=8M,TIME=1440,
//            PARM='STCUSER=&STCUSER STCGROUP=&STCGRP'
```

RAKF has no started-procedures table: it decides only *that* a caller is an STC,
never *which* one, and hands every started task the same `STC/STCGROUP` account
— which on a stock profile set holds **ALTER on every dataset on the system**.
So HTTPD replaces it with a dedicated identity of its own (issue #177). Define
that userid in step 8.

Two traps if you write your own procedure:

- The START symbolic is `STCGRP` while the keyword the program parses is
  `STCGROUP=` — a JCL symbolic parameter name is at most seven characters.
- `__start()` splits the PARM into `argv` on **blanks, not commas**. Joining the
  two keywords with a comma hands the whole string to `STCUSER=`, and the group
  is then silently wrong.

If the logon fails the server **continues** on the inherited identity and says
so with `HTTPD004W`, so a profile typo is not an outage — but it is also not
what you asked for. Watch for that message where you expect `HTTPD004I`.

The server runs in the group of the entry of the user, not in the group that the
procedure names (step 8).

### The region — `REGION=`

The shipped procedure runs the server with `REGION=8M`. A mixed load of 6
parallel requests across all module types ran clean in it.

**Keep this value. If module requests fail for lack of storage, lower
`MAXTASK`.** Every request that runs a server
module takes one contiguous block of storage for the C stack of that module:
262,328 bytes for a module that sets no stack size of its own, 131,120 bytes
for HTTPLUA 1.0.0 (an earlier build sets none), and about 64 KB for mvsMF.
Up to `MAXTASK` of them run at once, each on a worker thread with a stack of
64 KB of its own. Against the 4.4.0 release candidate and a build of HTTPREXX
with the default stack, 60 REXX requests with 9 at a time failed in
some runs with `REGION=8M`.

Do not set a larger region as the cure. Earlier editions of this book advised
`REGION=16M`. With that value the whole server was seen to end with abend S40D
under load, and all requests in progress were lost. `REGION=8M` is not a
guarantee against a shortage of storage either.

The numbers, the table of what each part costs and the full recommendation are
in the _HTTPD Reference_ (ML07-0002), chapter "The Started Task and the
Package", section "The region".
The symptom of a region that is too small is under *Troubleshooting* at the end
of this guide.

### The DD statements — do not add SYSPRINT, SYSTERM or SYSIN

HTTPD writes its own STDOUT/STDERR and reads STDIN through private DDs
(`HTTPDOUT`, `HTTPDERR`, `HTTPDIN`) so that a module cannot scribble into the
JES datasets an operator reads. The three conventional names are **refused**,
before `main()` runs:

```
HTTPD014E SYSPRINT DD NOT ALLOWED, HTTPD USES HTTPDOUT FOR STDOUT
HTTPD015E SYSTERM DD NOT ALLOWED, HTTPD USES HTTPDERR FOR STDERR
HTTPD016E SYSIN DD NOT ALLOWED, HTTPD USES HTTPDIN FOR STDIN
```

The shipped procedure already has the right set. Leave it alone unless you know
why you are changing it.

### Editing HTTPPRM0

Every keyword in the shipped member is commented out, so a member copied
unchanged runs on the built-in defaults — **port 8080, document root `/www`** —
plus the four active `MOD=MVSMF` route lines. Four things are worth a look
before the first start:

```
PORT=8080
DOCROOT=/www
REALM=MVS Development System
MOD=MVSMF /zosmf/*    AUTH=TOKEN
```

- `PORT` is 8080 by default. Nothing on a stock MVS 3.8j contends for it.
- `DOCROOT` is a **UFS path**, and it must exist in a mounted UFSD filesystem.
  Without UFSD, leave it and expect `503` for every file (step 2).
- `REALM` defaults to the system's SMF ID — unambiguous, but meaningless to a
  user. It is what a browser shows in its Basic credential dialog.
- The `MOD=MVSMF` lines are the ones to review first. Comment them out if you
  have no mvsMF.

**Read the auth model before you publish anything.** Authentication is declared
per route and nowhere else — there is no server-wide login keyword, and the
`LOGIN` keyword of earlier versions is retired:

```
MOD=MVSMF /zosmf/*      AUTH=TOKEN    program route, gated
LOC=/admin/*            AUTH=BASIC    static prefix, gated
LOC=/*                  AUTH=NONE     static prefix, public on purpose
```

- **A route without `AUTH=` is public**, and so is any path no route claims at
  all. There is no global default left to fall back on.
- The modes are `NONE`, `FORM` (HTML login form), `BASIC` (401 +
  `WWW-Authenticate`) and `TOKEN` (a bare 401 for API clients that handle it
  themselves). A value that is none of these refuses the route and the server
  **does not start** — `HTTPD411E` then `HTTPD420E`. That is on purpose: a
  policy silently weakened is worse than a server that will not start.
- `AUTH=` does not select which credentials are accepted. Every route accepts
  all of them, because they are resolved before the route is matched. It selects
  *whether* a login is needed and *how* a missing one is challenged.
- A member still carrying `LOGIN=ALL` / `CGI` / `GET` / `HEAD` / `POST` is a
  **fatal** configuration error (`HTTPD048E`), because ignoring it would publish
  every route without an `AUTH=` of its own. `LOGIN=NONE` was the default and is
  merely warned about (`HTTPD048W`). Convert to `AUTH=` per route, then delete
  the line.

The display modules deserve their own warning. `MOD=HTTPDM /.dm` with no `AUTH=`
hands anyone who can reach the port arbitrary storage reads, and `/.dmtt` hands
them the console log. They are debugging tools (step 1) — enable them while you
are diagnosing something, and gate them whenever you do:

```
MOD=HTTPDSRV  /.dsrv    AUTH=FORM
MOD=HTTPDM    /.dm      AUTH=BASIC
MOD=HTTPDMTT  /.dmtt    AUTH=BASIC
```

A `#` or `*` in the first column comments a line out. The full keyword reference
is [configuration.md](https://github.com/mvslovers/httpd/blob/main/docs/configuration.md).

---

## 8. Set up RAKF

**On TK5 Update 6 skip this step:** the user `HTTPD` and the profile
`MVSMF.CONSOLE` are there. One thing is left to do there: set your own password
for `HTTPD` with `ALTUSER HTTPD PASSWORD(password)`, run by a user with the
SPECIAL authority, then `S RAKFUSER`. The system delivers the user with a
password that you did not choose (item 1 below says why that matters).

Without this, HTTPD cannot authorise itself and does not start (step 2), and no
client can log in.

**Use the RAKF commands, not an editor.** From RAKF 2.0.0 on, you change users
and profiles with the TSO commands `ADDUSER`, `ALTUSER`, `CONNECT`, `DELUSER`,
`ADDSD`, `RDEFINE`, `PERMIT` and `RDELETE`, and you show them with `LISTUSER`
and `LISTP`. Edit the members `USERS` and `PROFILES` of `SYS1.SECURE.CNTL` by
hand only with an older RAKF, which has no such commands. MVS/CE 4.1.2 has
RAKF 2.1.0, TK5 Update 6 has RAKF 2.1.1, TK4- and TK5 before Update 6 have
RAKF 1.2.x.

The commands run in TSO or in a TSO batch step, under a user with the SPECIAL
authority who is connected to the group `RAKFADM`. Start each command in
column 1:

```
//RAKFCMD  JOB (1),'RAKF CMD',CLASS=A,MSGCLASS=H,GROUP=RAKFADM
//TSO      EXEC PGM=IKJEFT01,DYNAMNBR=20
//SYSPRINT DD SYSOUT=*
//SYSTERM  DD SYSOUT=*
//SYSIN    DD DUMMY
//SYSTSPRT DD SYSOUT=*
//SYSTSIN  DD *
ADDUSER HTTPD PASSWORD(CHANGEME) DFLTGRP(STARTED)
/*
```

`SYSTSPRT` repeats each command, a password included. After you have read the
output of a job that sets a password, purge it.

A command changes the table on disk only. Item 3 puts the change in effect.
`LISTUSER` and `LISTP` show what RAKF has loaded, so use them after that. These
two need APF authorization: a system on which they are not in the table of
authorized TSO commands ends them with `ABEND S047` (the documentation of RAKF
says how to add them).

1. **The user of the started task.** With RAKF 2.0.0 or later, add it with
   `ADDUSER`, as in the job above. `SYSTSPRT` shows:

   ```
   ADDUSER HTTPD PASSWORD(CHANGEME) DFLTGRP(STARTED)
   ADDUSER: User HTTPD    successfully defined
   ADDUSER: Run RAKFUSER to activate the changes
   ```

   Choose a password of your own instead of `CHANGEME`. HTTPD never uses it —
   it logs on without one — but a userid with a password is an account anyone
   can try to log in to.

   **Change the password of a user that was there before you.** MVS/CE 4.1.2
   and TK5 Update 6 come with the user `HTTPD` already defined, in the group
   `STARTED`, with a password that you did not choose. The user table that is
   published with RAKF has this user too, with a password that anybody can read
   there. Set a password of your own with `ALTUSER HTTPD PASSWORD(password)` and
   run `S RAKFUSER`. HTTPD itself needs no password. Whoever knows the password
   of this user can run work with the access of its group, `SVC244` included.

   **The group needs `READ` on `FACILITY SVC244`.** With RAKF 2 the task already
   runs under the user `HTTPD` when HTTPD asks for its APF authorization with
   SVC 244, unless every library of the `STEPLIB` is on the APF list. The group
   `STARTED` has the permit in the profiles of MVS/CE 4.1.2 and TK5 Update 6; if
   yours do not give it, you can permit it. A `PERMIT` for a group is for every
   user of the group, not only for `HTTPD`, so look first who is in `STARTED`.
   Then run `PERMIT SVC244 CLASS(FACILITY) ID(STARTED) ACCESS(READ)` and
   `S RAKFPROF`. With the user in the group `USER` and no APF entry, HTTPD 4.5.1
   on MVS/CE 4.1.2 ends with `HTTPD012E`. Changing `STCGRP` in the procedure
   does not help. To move a user that is in another group, delete it with
   `DELUSER HTTPD` and add it again.

   **RAKF 1.2.x has no `ADDUSER`** (a TSO step answers `IKJ56500I COMMAND
   ADDUSER NOT FOUND`). Add **one line** to `SYS1.SECURE.CNTL(USERS)`. The
   member is a table with fixed columns, not RACF command syntax:

   | Columns | Holds | For HTTPD |
   |---|---|---|
   | 1-8 | userid | the `STCUSER` of step 7 (`HTTPD`) |
   | 10-17 | group | the group of the server (`STARTED`) |
   | 19-26 | password | **required** |
   | 28 | Operations | `N` |
   | 30 | Special | `N`, or blank |

   ```
   123456789012345678901234567890
   HTTPD    STARTED  CHANGEME N
   ```

   (The first line is a ruler for the columns, not part of the member.
   `CHANGEME` is a placeholder: choose the password before you paste the line.)
   A line without a password is refused when the table is reloaded:
   `S RAKFUSER` ends with `RAKFUIDS2 INPUT DATA INVALID OR OUT OF SEQ.`,
   `RAKFUIDSX ** PROGRAM TERMINATED **` and `ABEND U0200`. After every change,
   run `S RAKFUSER` and look for `RAKFUIDS4  USER TABLE UPDATED` before the
   next IPL.

   RAKF 1.2.x keeps the passwords in `SYS1.SECURE.CNTL(USERS)` as typed, in
   clear text. That member holds the password of every user on the system, so
   it must not be readable by ordinary users: give READ on
   `SYS1.SECURE.CNTL` only to the people who administer RAKF.

   **Why the user is needed.** RAKF 1.2.x has no table of started tasks: every
   started task runs as `STC`/`STCGROUP`, and on the stock profiles that group
   holds ALTER on data sets. At startup HTTPD replaces that identity by logging
   on `STCUSER` in `STCGRP` through RACINIT, without a password, and writes
   `HTTPD004I`. Without the user the logon fails
   (`RAKF0004 INVALID ATTEMPT TO ACCESS SYSTEM`, then `HTTPD004W RACINIT
   ENVIR=CREATE FAILED … RC=28`). That is not fatal, and that is the danger:
   HTTPD runs on as `STC`/`STCGROUP`, with far more access than intended.

   **The server runs in the group of the entry of the user, on every RAKF
   level.** The group that `STCGRP` names does not change that: it only changes
   what `HTTPD004I` shows. Grant access to the group of the user, and to give
   the server another group, change the entry of the user. Keep `STCGRP` equal
   to that group, so that the message tells the truth
   ([httpd#612](https://github.com/mvslovers/httpd/issues/612): the message
   shows the requested group, not the one in effect). RAKF also counts the other
   groups that the user is connected to. If you change the group to confine the
   server, look at those too.

   Give the user no Operations authority (`NOOPERATIONS` is the default of
   `ADDUSER`, `N` in the table): with it the account gets data set access
   without a profile.

   The account needs **READ** on whatever HTTPD itself opens before a client
   identity exists: the Parmlib data set (`DD HTTPPRM`), the document root and
   any other data set it opens. The stock `DATASET *` rule already gives that;
   if you have narrowed it, give the group of the user READ on those data sets.
   Without READ on the Parmlib data set HTTPD stops at startup (`RAKF0005`,
   `IEC150I 913-38`, `ABEND S913`).

2. Define the profile for every route that carries `RES=class:resource`.
   They are checked against the identity of the client on each request, so the
   HTTPD user needs none of them. A `RES=` naming a resource **no profile
   covers** is not an error and does not deny: SAF calls an unprotected
   resource allowed, so the authorisation stage does nothing and only the
   `AUTH=` stage is left. HTTPD says so at startup:

   ```
   HTTPD425W NO PROFILE FOR FACILITY:HTTPD.ADMIN -- /admin/* NOT GATED
   ```

   The shipped `HTTPPRM0` has one such route, the mvsMF console service, so
   `HTTPD425W NO PROFILE FOR FACILITY:MVSMF.CONSOLE -- /zosmf/restconsoles/*
   NOT GATED` is what an installation without the profile prints. The warning
   is about HTTPD's own route. `RES=` on an mvsMF route needs mvsMF 1.4.0 or
   later. From that level on the module checks READ on the same profile itself
   and refuses every user (`500`, category 4) until it is defined, so the
   console stays closed to everyone.
   Once the profiles are defined and the start prints no `HTTPD425W`, add
   `RES_NOPROFILE=DENY` to `HTTPPRM0`: a `RES=` route whose profile is later
   forgotten or not yet loaded then answers `403` and the start prints
   `HTTPD426W`, instead of opening the route to everyone who can log in. Leave
   it off while a route still relies on the permissive reading.
   **Do not edit `PROFILES` by hand; RAKF's maintainer recommends the commands.**
   With RAKF 2.0.0 or later define the profile with `RDEFINE` and `PERMIT`.
   `RDEFINE` writes the universal line of a profile, `PERMIT` adds a line for a
   group or a user id. Run `RDEFINE` first. A hand-edited member that is wrong
   aborts the reload, and on RAKF 2.0.0 it can keep JES2 from starting at the
   next IPL.

   Run the commands in a TSO batch step, each one starting in column 1:

   ```
   //RAKFCMD  JOB (1),'RAKF CMD',CLASS=A,MSGCLASS=H
   //TSO      EXEC PGM=IKJEFT01,DYNAMNBR=20
   //SYSPRINT DD SYSOUT=*
   //SYSTSPRT DD SYSOUT=*
   //SYSTSIN  DD *
   RDEFINE MVSMF.CONSOLE CLASS(FACILITY) UACC(NONE)
   PERMIT MVSMF.CONSOLE CLASS(FACILITY) ID(MVSCONS) ACCESS(READ)
   RDEFINE HTTPD.ADMIN CLASS(FACILITY) UACC(NONE)
   PERMIT HTTPD.ADMIN CLASS(FACILITY) ID(ADMIN) ACCESS(READ)
   /*
   ```

   `SYSTSPRT` shows the answers:

   ```
   RDEFINE MVSMF.CONSOLE CLASS(FACILITY) UACC(NONE)
   RDEFINE: FACILITY profile defined: MVSMF.CONSOLE
   RDEFINE: Run RAKFPROF to activate the changes
   PERMIT MVSMF.CONSOLE CLASS(FACILITY) ID(MVSCONS) ACCESS(READ)
   PERMIT:  access READ    granted to FACILITY/MVSMF.CONSOLE
   PERMIT: ID = MVSCONS
   PERMIT: Run RAKFPROF to activate the changes
   RDEFINE HTTPD.ADMIN CLASS(FACILITY) UACC(NONE)
   RDEFINE: FACILITY profile defined: HTTPD.ADMIN
   RDEFINE: Run RAKFPROF to activate the changes
   PERMIT HTTPD.ADMIN CLASS(FACILITY) ID(ADMIN) ACCESS(READ)
   PERMIT:  access READ    granted to FACILITY/HTTPD.ADMIN
   PERMIT: ID = ADMIN
   PERMIT: Run RAKFPROF to activate the changes
   ```

   The first pair is the console profile that the shipped `HTTPPRM0` needs; the
   second is the `/admin/*` route of the `HTTPD425W` example above, shown for the
   pattern. Both commands accept a group or a user id in `ID()`.
   `PERMIT … ID(TESTER)` grants one more person without a group of their own.

   **Who may run them.** The user must be connected to the group `RAKFADM` and
   have the SPECIAL authority. Without
   SPECIAL `RDEFINE` answers `RDEFINE: Not authorized, no SPECIAL attribute`;
   without the `RAKFADM` group it answers `RDEFINE: RAKFPROF access denied`.
   Operations authority is not needed.

   The commands change `SYS1.SECURE.CNTL(PROFILES)` only. Item 3 puts the
   change in effect. Afterwards the member holds these lines for the console
   profile (class in columns 1–8, resource from column 9, group or user id from
   column 53, access from column 61); check them, do not type them:

   ```
   FACILITYMVSMF.CONSOLE                                       NONE
   FACILITYMVSMF.CONSOLE                               MVSCONS READ
   ```

   `LISTP MVSMF` shows the profile and its permit after the reload, and
   `RDELETE MVSMF.CONSOLE CLASS(FACILITY)` deletes it.

   On RAKF 1.2.x (TK5 before Update 6) there are no such commands: a TSO step
   answers `IKJ56500I COMMAND RDEFINE NOT FOUND`, and editing the member is the
   only route. Put the same two lines into `SYS1.SECURE.CNTL(PROFILES)` by hand,
   with the universal entry (blank group) first and the lines in ascending
   order. Then run `S RAKFPROF` and read the console before the next IPL.

   Access is READ or nothing, and READ means every operator command, from
   console 0 and without a `UCMAUTH` filter: nothing narrows it per command.
   `MVSCONS` is a group name chosen for this example: use a group of its own
   that holds just the people who may issue operator commands, not a broad one
   such as `ADMIN` that exists for other reasons. **The development user needs
   the profile too:** `mbt run restart` and `mbt target console` issue `P`/`S`
   through `/zosmf/restconsoles`. Without READ the request is refused (`403`);
   mbt warns and falls back to the target's Hercules console if it has one, and
   fails with "not delivered" if it has not.

3. Reload the tables with the RAKF started tasks. After item 2 the profiles
   table is the one that matters:

   ```
   /S RAKFPROF                   the profiles table
   /S RAKFUSER                   the USERS table
   ```

   The console answers `RAKFPROF7  RAKF PROFILES UPDATED` and `RAKFUIDS4  USER
   TABLE UPDATED`. `/S RAKF` does both in one step (it adds `RAKF005I RAKF is
   already active`) on MVS/CE and on TK5. There is no `/F RAKF,RELOAD`: it
   answers `IEE341I RAKF NOT ACTIVE` on both.

   You will see whether the user is known when HTTPD starts: `HTTPD004I STC IDENTITY
   SET TO HTTPD/group VIA RACINIT`, with the group of your `STCGRP` (step 10).
   That is the group the server asked for, not necessarily the one it runs in.

4. Once HTTPD is running (step 10), check that the placeholder is not
   the password. With mvsMF installed, try to log in as `HTTPD` with the
   password of the example above; the answer must be a refusal:

   ```
   $ curl -s -o /dev/null -w '%{http_code}\n' -u HTTPD:CHANGEME \
       -X POST -H 'X-CSRF-ZOSMF-HEADER: x' \
       http://host:8080/zosmf/services/authenticate
   401
   ```

   `200` means the placeholder is still the password. The `200` is itself a
   login: HTTPD caches the credential, and a cached login is not checked
   against RACF again until it ends. It ends after `SESSION_TIMEOUT` minutes
   without a request (30 by default) or `SESSION_MAXAGE` minutes after the
   login (480 by default), whichever comes first; see the _HTTPD User's Guide_
   (ML07-0001), chapter "Authentication and Security", section "How Long a
   Login Lasts".
   A client that keeps sending requests keeps the login alive until
   `SESSION_MAXAGE`, and changing the password and reloading the table does
   not end it, so the placeholder keeps working. After a `200`, change the
   password, run `/S RAKFUSER`, then stop and start HTTPD, or wait out
   `SESSION_MAXAGE`.
   A login with the placeholder should never have been accepted; if it was,
   restart HTTPD after the password change.

---

## 9. The webroot disk

**On TK5 Update 6** the disk `HTTPD.WEBROOT.UFS` is of format 1, and UFSD 2.0
does not mount it. The upgrade to UFSD 2.0 on TK5 converts it into a new disk
and mounts that at `/www`; see
[TK5 Update 6](https://github.com/mvslovers/ufsd/blob/main/docs/installation.md#tk5-update-6)
in the UFSD installation guide. After that upgrade, skip this step.

`DOCROOT` names a path in the UFSD filesystem, so the pages HTTPD serves live on
a UFS disk and not in a library. The archive carries one ready to use:
`httpd-webroot.img`, a 1 MB filesystem of disk format 2 (UFS1) holding the
welcome page; UFSD 2.0 mounts it. Three steps put it on the system — allocate,
upload, mount — and none of them belongs to SMP.

**Why it travels on its own.** SMP has no element type for a `DSORG=PS`,
`RECFM=U` image, and site content is precisely what an `APPLY` must never
touch. TSO RECEIVE is no better: it allocates its own target and refuses to
merge into an existing dataset, which makes it a first-install-only transport
for something you will replace. So the disk ships as a plain file and goes up
over **IND$FILE**, which needs nothing on the target beyond a 3270 session. FTP
and zowe work as well, into the dataset allocated in a); see
[b)](#b-upload-it-with-indfile).

**The dataset is called `HTTPD.WEBROOT.UFS` throughout this guide.** That is
what `HTTPWEBR` allocates, what the upload names and what the `MOUNT` names. The
UFSD guides use `HTTPD.WEBROOT` in their own examples; a command copied from
there and a `MOUNT` copied from here name two different data sets, and the mount
fails for want of the one that was never uploaded. Use one name for all three.

This step needs **UFSD** (step 2). Without it there is nothing to mount and
nothing static to serve; every `MOD=` route works regardless.

**The disk must be of format 2.** UFSD 2.0 mounts file systems of format 2 only
and refuses a disk of format 1 with `UFSD041E` (see the UFSD guide, "A Disk of
Format 1").

**A webroot disk that HTTPD 4.6.0 or earlier served is of format 1.** Convert
it to format 2 (see "Converting a Disk of Format 1" in the UFSD User's Guide),
or load the shipped image into a new data set and mount that. The shipped image
holds the welcome page only, not the pages that you added to the old disk.

**Already have a webroot of format 2? Skip this step entirely.** Since 4.1.0 the name
carries no version, so `HTTPD.WEBROOT.UFS` is very likely the disk you are
already serving — or, when you converted it for UFSD 2.0, the converted disk
(the UFSD User's Guide calls it `HTTPD.WEBROOT.UFS2` on TK5 Update 6). This is
the one dataset an upgrade must leave alone, and
section 12 never scratches it. The allocate below is `DISP=(NEW,CATLG)` and so
fails on the existing dataset rather than replacing it, but do not rely on that:
if you want the newly shipped content, upload it to a dataset of your own
choosing and mount it, or copy the files in over UFSD.

### a) Allocate the dataset

`HTTPD.SAMPLIB(HTTPWEBR)` does exactly this and nothing else:

```jcl
//ALLOC    EXEC PGM=IEFBR14
//WEBROOT  DD  DSN=HTTPD.WEBROOT.UFS,DISP=(NEW,CATLG),
//             UNIT=SYSDA,SPACE=(4096,256),
//             DCB=(DSORG=PS,RECFM=U,BLKSIZE=4096)
```

**Submitting it from a workstation.** The job card of `HTTPWEBR` has no
`NOTIFY` operand, so nothing on it depends on how you submit it: it runs
through mvsMF's jobs API and by FTP. The output stays in the held class
(`MSGCLASS=H`) until you fetch it. If you add `NOTIFY=` to the card, name your
own userid. `&SYSUID` is a TSO symbol: `SUBMIT` from TSO and mvsMF replace it,
but FTP passes the card as written, and the job ends with `IEF627I INCORRECT
USE OF AMPERSAND IN THE NOTIFY FIELD` and `JOB NOT RUN - JCL ERROR`.

**Run it before the upload, not after.** IND$FILE allocates an *existing*
dataset `DISP=SHR` and takes the DCB from its label; only when the dataset is
missing does it invent one of its own. Allocating it here is what pins
`BLKSIZE=4096` — the block size the image was formatted with, and the one thing
about the transfer that has to be right.

`SPACE` is counted in blocks of 4096, so 256 blocks is the megabyte the image
occupies. **Primary extent only**: the filesystem is addressed by block number
within the primary extent, so anything in a secondary would never be reached.

### b) Upload it with IND$FILE

The image must arrive byte for byte: **binary**, no ASCII translation, no CRLF
conversion. With the dataset allocated, the command carries no options at all —
which also makes it independent of which IND$FILE build your system has:

```
IND$FILE PUT HTTPD.WEBROOT.UFS
```

Binary is IND$FILE's default; `ASCII` and `CRLF` are what you would have to add
to break it.

Most emulators issue that command for you. x3270, c3270 and wc3270 take it as
one action, and their file-transfer dialog asks for the same fields:

```
Transfer(Direction=send,
         LocalFile=httpd-webroot.img,
         HostFile=HTTPD.WEBROOT.UFS,
         Host=tso, Mode=binary, Exist=replace)
```

Leave `Recfm`, `Lrecl`, `Blksize` and the space fields **unset**: the dataset
exists, so its label decides, and an emulator's allocation defaults are not
worth auditing.

Either way the session has to sit on an input field that can accept the command
before the transfer starts — a cleared TSO **READY** screen, or ISPF option 6.
The emulator types `IND$FILE` into whatever field the cursor is on; it does not
find one for you.

If you would rather let IND$FILE create the dataset, it needs to be told
everything the allocation job otherwise says:

```
IND$FILE PUT HTTPD.WEBROOT.UFS (RECFM(U) BLKSIZE(4096) TRACKS SPACE(70)
```

70 tracks holds a megabyte even on a 3350, where a 4096-byte block packs four to
a track; a 3380 or 3390 needs half that. There is no secondary quantity on
purpose (see above).

A megabyte over a 3270 session takes minutes rather than seconds. That is the
transfer, not a hang.

**Without a 3270 session**, FTP and zowe do the same job, again into the dataset
allocated in a) — binary, and name the dataset this guide uses:

```sh
# FTP
ftp mvs-host
binary
put httpd-webroot.img 'HTTPD.WEBROOT.UFS'

# zowe CLI
zowe files upload file-to-data-set httpd-webroot.img "HTTPD.WEBROOT.UFS" --binary
```

These commands are taken from the UFSD
[disk setup guide](https://github.com/mvslovers/ufsd/blob/main/docs/disk-setup.md),
which also has `ufsd-utils upload` for an image of your own. The same rule holds
for all of them: the dataset exists before the transfer, with `RECFM=U` and
`BLKSIZE=4096`, and the transfer is binary.

### c) Mount it

The mount belongs to **UFSD**, not to HTTPD. In its Parmlib member:

```
MOUNT    DSN(HTTPD.WEBROOT.UFS)  PATH(/www)  MODE(RO)
```

Use the Parmlib statement for the default `DOCROOT=/www`. The path keeps the
case you wrote.

UFSD also accepts the mount as an operator command, without a restart. The
operator form spells its operands with `=` and commas where the Parmlib
statement uses parentheses:

```
/F UFSD,MOUNT DSN=HTTPD.WEBROOT.UFS,PATH=/WWW,MODE=RO
```

**The operator command cannot produce a lower-case mount point.** UFSD
upper-cases the whole command before it parses it, so `PATH=/www` mounts `/WWW`.
Paths are case-sensitive, and HTTPD's default `DOCROOT=/www` finds nothing there:
every request answers `404`. With the operator command, set `DOCROOT=/WWW` in
`HTTPPRM0` as well and restart HTTPD. For `/www`, use the Parmlib statement.

`/www` is HTTPD's default `DOCROOT`; if you changed it in `HTTPPRM0`, mount that
path instead, with the same case. `MODE(RO)` is the default and the right
setting here — the shipped disk is product content and nothing in the server
writes to it.

**UFSD first, then HTTPD.** The filesystem has to be up and mounted before the
server that serves from it — a runtime dependency SMP cannot express, which is
why the SYSMOD declares no prerequisite on UFSD at all.

### d) Verify

```
/F UFSD,MOUNT LIST
curl -v http://your-mvs-host:8080/
```

`/` serves `/www/index.html`: HTTPD appends `index.html` to a request for a
directory.

| What you see | What it means |
|---|---|
| `UFSD124E SUPERBLOCK READ/VALIDATION FAILED FOR DSN=…` | the dataset's `BLKSIZE` is not the image's 4096 |
| `UFSD044E ddname: NOT A VALID UFS DISK …` | the dataset holds no file system of format 2, for example because the transfer translated the bytes; upload again in binary |
| `UFSD041E ddname: FORMAT 1 DISK, …` | a webroot disk of an earlier HTTPD release (see above) |
| `503` on `/`, and `HTTPD043W` on the console | UFSD is not running, or it is not a UFSD 2.0 (step 2) |
| `404` on `/` | The image is mounted somewhere other than `DOCROOT` — also `/WWW` against `DOCROOT=/www`: `MOUNT LIST` shows the mount point as UFSD holds it — or UFSD refused the identity of the file session (`HTTPD046E`), or the server has no file system (`UFS=0`, or `HTTPD044W`) |

### Replacing the content later

**Upload into the disk that UFSD mounts.** The commands of this section and of
b) name `HTTPD.WEBROOT.UFS`. Use the data set that the `MOUNT` statement of UFSD
names for the document root instead. On TK5 Update 6, after the conversion for
UFSD 2.0, that is `HTTPD.WEBROOT.UFS2`. The old disk is no longer mounted, so an
upload into it does not change the site.

**Release the dataset before you re-upload.** IND$FILE allocates `DISP=SHR`, so it
will happily rewrite a dataset UFSD has open — under the server's own buffers.

For a disk mounted at `/www` by the Parmlib statement, stop both address spaces,
upload, and start them again, UFSD first:

```
/P HTTPD
    ... wait for $HASP395 HTTPD ENDED ...
/P UFSD
    ... upload ...
/S UFSD
/S HTTPD
```

`/P HTTPD` returns at once, and the server needs up to about 50 seconds to end
(step 5). Stop UFSD only after `$HASP395 HTTPD ENDED`.

The operator `UNMOUNT` cannot do this for `/www`: it upper-cases `PATH=/www` to
`/WWW` and finds no such mount. It works for a mount point that is upper case,
for example the `/WWW` of the operator mount in step 9c:

```
/F UFSD,UNMOUNT PATH=/WWW
    ... upload ...
/F UFSD,MOUNT DSN=HTTPD.WEBROOT.UFS,PATH=/WWW,MODE=RO
```

For pages of your own, build the image on your workstation with
[ufsd-utils](https://github.com/mvslovers/ufsd-utils) 2.0.0 or later, which writes
disk format 2 by default, and upload it the same way:

```
ufsd-utils create mysite.img --size 1M --blksize 4096
ufsd-utils cp -r ./mysite/ mysite.img:/
```

Text files are stored in **IBM-1047**, which is what `ufsd-utils` writes by
default and what HTTPD's static file path translates back with — a UFS file is
converted with that table regardless of the `CODEPAGE=` setting, which governs
MVS datasets and the server's own output. So there is nothing to configure here,
and nothing to match up.

With mvsMF installed there is a second route for single files —
`PUT /zosmf/restfiles/fs/www/index.html` — but only into a filesystem mounted
`MODE(RW)`, which the shipped disk is not.

One thing the image is not: reproducible. It carries its own creation
timestamp, so two builds of the same commit differ byte for byte. Compare it
against the archive you downloaded, never against one you rebuilt.

---

## 10. Start and verify

```
/S HTTPD                      default member (HTTPPRM0)
/S HTTPD,M=HTTPPRM1           alternate config member
/S HTTPD,D='SYS1.PARMLIB'     alternate PARMLIB -- TK5, see step 7
```

A healthy start ends in `HTTPD001I … READY`:

```
HTTPD000I HTTPD <version> (xxxxxxx) STARTING
HTTPD005I LIBC370 2.30.5 (4D858448)
HTTPD002I AUTHORIZED BY SVC (MODULE KEY 8)
HTTPD004I STC IDENTITY SET TO HTTPD/STARTED VIA RACINIT
RAKF0004 INVALID ATTEMPT TO ACCESS SYSTEM:  USER:HTTPPRB
HTTPD036I MODULE MVSMF REGISTERED FOR /zosmf/info
HTTPD036I MODULE MVSMF REGISTERED FOR /zosmf/services/authenticate
HTTPD036I MODULE MVSMF REGISTERED FOR /zosmf/restconsoles/*
HTTPD036I MODULE MVSMF REGISTERED FOR /zosmf/*
HTTPD054I LISTENING ON ANY PORT 8080
HTTPD061I STARTING SOCKET THREAD    TCB(9ADBE0) TASK(170FC8) STACKSIZE(32768)
HTTPD061I STARTING WORKER(0EE0E8)   TCB(9A0EB8) TASK(184FC8) STACKSIZE(65536)
HTTPD061I STARTING WORKER(10FF88)   TCB(9A0C68) TASK(195FC8) STACKSIZE(65536)
HTTPD061I STARTING WORKER(10FF08)   TCB(9A0938) TASK(1A6FC8) STACKSIZE(65536)
HTTPD001I HTTPD <version> READY - SERVING /www
```

`READY` is written only once the socket thread, which takes in the connections,
is running. If it is not, `HTTPD064E` takes the place of `READY` and the server
stops (see below).

The build stamps in that transcript are an example, not what to match. The
first shows the version of the release you installed and the commit it was built
from; the second shows the libc370 it was linked against, and that changes from
release to release. Compare them with the release page, not with this one.

That transcript is a system with UFSD running. Without it the start prints the
same lines: HTTPD does not contact UFSD at start, and the last line still reads
`SERVING /www`, because it names the configured document root rather than a
working filesystem (step 2).

**The `RAKF0004` line is expected since 4.5.1.** At the start the server tests
the security system once: it logs on the user `HTTPPRB` with a password that
cannot be right, and a system that checks refuses it. On TK5 with RAKF 1.2.x
and on MVS/CE (measured on MVS/CE 3.0.0 with RAKF 2.0.0) the refusal writes
`RAKF0004 INVALID ATTEMPT TO ACCESS SYSTEM:  USER:HTTPPRB` to the console,
between `HTTPD004I` and the first `HTTPD036I`. No user `HTTPPRB` has to exist, and nothing has to be done about the line. If the
server writes `HTTPD042W` instead, it refuses every login until the security
software runs correctly and HTTPD has been restarted; routes that need no login
still answer. The warning was seen on a TK5 Update 5 system whose RAKF had
neither a user table nor a profile table. All of these starts were measured on
throwaway containers, not on a real system: on TK5 with package builds of
4.7.0, on MVS/CE with one of 4.6.0.

The two build stamps identify exactly what is running: `HTTPD000I` gives the
version and the commit it was built from, `HTTPD005I` the libc370 it was linked
against — quote both in a bug report. A build made from a modified working tree
marks its hash `-DIRTY` and adds `HTTPD006W`; a released build never does.

**The configuration is not echoed at startup** — not the member, not the
codepage, not the task limits. `/F HTTPD,D CONFIG` reports all of it on demand,
and that one look after the first start is worth taking: it prints what HTTPD
*parsed*, not what the member says, so a typo that fell back to a default is
visible there and nowhere else.

**A refused start is recognised by the step return code, never by a console
string.** A refused start ends `CC 0008`; a clean `/P HTTPD`
ends `CC 0000`. The first console line is the cause (`HTTPD037E`, `HTTPD028E`,
`HTTPD030E`, `HTTPD031E`, `HTTPD420E`, `HTTPD033E`, `HTTPD064E` or `HTTPD090E`);
everything under it is the ordinary stop sequence and says nothing about what
went wrong. `HTTPD064E` is the one that comes late: the listener and the threads
were already started, and the socket thread turned out not to be running. Start
the server again; if it repeats, report it with the console log.
The full contract is in
[messages.md](https://github.com/mvslovers/httpd/blob/main/docs/messages.md).

Then reach it from a client:

```
curl -v -u IBMUSER:password http://your-mvs-host:8080/zosmf/info    mvsMF installed
curl -v http://your-mvs-host:8080/                                   static, needs UFSD
```

`/zosmf/info` needs a login: without `-u` mvsMF answers `401`, which is a working
server saying no, not a fault. (The route carries `AUTH=NONE`, so HTTPD lets the
request through; the `401` is mvsMF's own.) Use an account known to RAKF.

Operator commands:

```
/F HTTPD,DISPLAY Config      the configuration actually in effect  (D C)
/F HTTPD,DISPLAY Stats       request/error/byte counters, SMF level (D S)
/F HTTPD,DISPLAY Threads     the worker pool, block by block        (D T)
/F HTTPD,DISPLAY Ports       the listening port                     (D P)
/F HTTPD,DISPLAY Login       who is logged in                       (D L)
/F HTTPD,DISPLAY Version     build stamps again                     (D V)
/F HTTPD,DISPLAY TIme        server time and offset                 (D TI)
/F HTTPD,DISPLAY Memory xxxxxx[,nnn]                                (D M)
/F HTTPD,SET MIntask n       resize the worker pool
/F HTTPD,SET MAxtask n
/F HTTPD,SET Stats NONE|ERROR|AUTH|ALL [RESET]
/F HTTPD,HELP                every MODIFY command
/P HTTPD                     orderly stop (HTTPD099I SHUTDOWN COMPLETE)
```

Commands abbreviate to the capitalised prefix, which is why `DISPLAY Threads`
and `DISPLAY TIme` need one and two letters respectively.

### Cancelling

`/P HTTPD` is the way to stop. `/C HTTPD` ends the address space at once with
the system abend S222, and the shutdown does not run:

```
C HTTPD
IEE301I HTTPD    CANCEL COMMAND ACCEPTED
IEF450I HTTPD HTTPD - ABEND S222 U0000 - TIME=12.07.14
$HASP395 HTTPD    ENDED
```

There is no `HTTPD098I`, `HTTPD416I` or `HTTPD099I`. Since 4.5.0 (libc370
2.26.0) the server writes no `libc370 recovery:` or `libc370 @@@try.c failed()`
line on a cancel; 4.3.0 and 4.4.0 did, several lines, more when requests were
in progress. A module linked with an older libc370 can still write
`libc370 @@@try.c failed(): recovery cleanup-only, retry suppressed` (MVSMF
1.3.0 does, one line). Start again as in the next section.

### Restarting

After `/P HTTPD`, wait for `$HASP395 HTTPD ENDED` before `/S HTTPD`. With
connected clients that takes about 50 seconds (44 to 49 seconds measured with
six keep-alive clients): the listener is closed early, but the workers are waited
for one by one before the address space ends.

- **`S HTTPD` too early ends with `HTTPD037E`.** The old address space still
  holds the port's ENQ, so the new instance refuses to start and ends with
  `CC 0008`. Nothing is damaged; start it again once `ENDED` has appeared.
- **`HTTPD030I` lines are a wait, not an error.** The old address space is gone
  and the TCP/IP stack still reports the port as taken. The new instance tries
  again every `BIND_SLEEP` seconds (default 10), at most `BIND_TRIES` times
  (default 10), and starts by itself as soon as the stack lets the port go.
  Both keywords are set in the Parmlib member and take 1 to 100. If the last
  retry fails too, `HTTPD030E` is written again and the instance ends.
- On the stock MVS/CE and TK5 images the new instance bound within a few seconds
  of the old one ending. If `HTTPD030I` runs for tens of seconds on your system,
  open an issue (see [Getting help](#getting-help)) and include the Hercules
  version and host OS, the times of `HTTPD098I`/`HTTPD099I` and of
  `$HASP395 HTTPD ENDED` against the first `HTTPD030I`, whether
  `IEF450I … ABEND SA03` appeared at the `P`, and when `S HTTPD` was issued
  relative to `ENDED`.

---

## 10a. Accept the SYSMOD

Until now the function is **applied**, not accepted
([what the system looks like](#6-install)). Try the product first: start it,
log in, call the routes you use. When you want to keep this level, submit
`httpd-<version>-accept.jcl`. Nothing in it needs editing; it names the same
datasets as the install job.

**Accepting is the step without a way back.** Before it you can still take the
function out with `RESTORE` (see [section 12](#12-removing-httpd)); after it you
cannot. That is why it is a job of its own and not the end of the install job:
the decision is yours, and it comes after you have seen the server run.

The job runs four steps:

| Step | What it does |
|------|--------------|
| `GUARD` | `LIST CDS SYSMOD(THTP471)`: looks for the function in the target zone. Ends RC 0 when it is there, RC 4 when it is not |
| `NOTAPPL` | runs only when `GUARD` ended above RC 0 and ends RC 8, to make the job fail in a place that says why |
| `ACCEPT` | `ACCEPT S(THTP471) DIS(WRITE)`: copies the modules into `HTTPD.AHTTPLOD`, and on an upgrade deletes the previous release's from it |
| `CLEANUP` | scratches `HTTPD.HTTPLOAD`, the staging library, now spent. Runs only when `GUARD` and `ACCEPT` both ended RC 0 |

**The gate is the SMP inventory, not the return code of the install job.** `GUARD`
asks SMP whether `THTP471` is applied. That is why it works after an upgrade,
where the install job's `APPLY` ends `COND CODE 0004` (see
[step 6](#6-install)), and why it stops where it should: when the function is not
applied (the `APPLYCHK` failed, the install job never ran, or a `RESTORE` took
the function out) the job ends `CC 0008` in `NOTAPPL`, nothing is accepted and
nothing is scratched.

**A good run.** `GUARD` `COND CODE 0000`, `NOTAPPL` flushed, `ACCEPT` and
`CLEANUP` `COND CODE 0000`. The `GUARD` listing shows `STATUS = REC APP`; the
`ACCEPT` writes one `HMA2380` per module against the distribution library,
`HMA2380 COPY SUCCESSFUL - MOD=HTTPD - LMOD=HTTPD - LIBRARY=AHTTPLOD - …`, and on
an upgrade one `HMA2240 SUCCESSFULLY DELETED MODULE HTTPD ON AHTTPLOD LIBRARY`
before them. `CLEANUP` prints `IDC0550I ENTRY (A) HTTPD.HTTPLOAD DELETED`. If the
`ACCEPT` fails, `CLEANUP` does not run and the staging library stays: fix the
cause and submit the job again.

Then check the result the way the install job's was checked: `LIST CDS
SYSMOD(THTP471)` now says `STATUS = REC APP ACC`, and `LIST ACDS
SYSMOD(THTP471)` finds the function, `STATUS = REC APP ACC RGN`, with the five
modules.

**Submitting the accept job a second time ends in a JCL error, and that is
right.** The staging library is gone, `GUARD` finds the function (it is still
applied) and ends RC 0, and the `ACCEPT` step cannot allocate its `HTTPLOAD`
DD: `IEF212I … HTTPLOAD - DATA SET NOT FOUND`, `IEF453I … JOB FAILED - JCL
ERROR`, and `ACCEPT` and `CLEANUP` are flushed. Nothing was accepted again,
nothing changed. The accept job runs once per release.

> **Which package this was measured with.** The package that the CI builds for
> 4.7.0 did not exist when this was measured. The accept job, its `GUARD`,
> the second run and the two states in the table of step 6 were measured on
> throwaway TK5 containers (SMP4 `HMASMP LVL 04.48`) with a test package built
> by mbt 3.2.0 from the source of 4.7.0. On an upgrade HTTPD was started
> between the two jobs and came up; requests to it in the state "applied, not
> accepted" were not measured.

---

## 11. What HTTPD serves

Two kinds of route, both declared in the configuration member, both carrying the
same per-route auth policy:

- **`MOD=` — a program.** An MVS load module dispatched on the worker thread's
  own TCB through the LINK SVC, once per request. mvsMF is the one that matters
  in practice; the three display modules ship with the server.
- **`LOC=` — a static prefix.** No program: the request falls through to the
  static file handler on `DOCROOT`, but the prefix still carries `AUTH=`/`RES=`.
  This is how a static subtree gets a login without a CGI.

Routes are tested **in order** and matched exactly unless they carry a `*`, so
list specific prefixes before a catch-all — a `LOC=/*` placed above
`MOD=MVSMF /zosmf/*` shadows it.

HTTP/1.1 with persistent connections and chunked transfer encoding is the
default for 1.1 clients; 1.0 clients always get `Connection: close`.

The full reference is
[configuration.md](https://github.com/mvslovers/httpd/blob/main/docs/configuration.md);
writing your own module is
[server-modules.md](https://github.com/mvslovers/httpd/blob/main/docs/server-modules.md).

---

## 12. Removing HTTPD

Because the installation is SMP-managed, there is a defined way back — but once
the accept job ([step 10a](#10a-accept-the-sysmod)) has run it is **not** the
`RESTORE` followed by `REJECT` that SMP documentation leads you to expect. An
accepted function SYSMOD refuses both: `RESTORE` because it was accepted,
`REJECT` because accepting removed from `SYS1.SMPPTS` the control statements it
works from. The route that does work, in every state, is a `UCLIN` job. Where
you stand decides what else is possible:

| You have run | `RESTORE` | The `UCLIN` job of this section |
|---|---|---|
| the install job and the accept job | refused | works |
| the install job only, as a first installation | works; see [Applied, not accepted](#applied-not-accepted-before-the-accept-job) | works |
| the install job only, as an upgrade | refused (`HMA2452`) | works |

What this release put on the system:

| | |
|---|---|
| FMID | `THTP471` |
| Load modules | `HTTPD`, `HTTPDSRV`, `HTTPDM`, `HTTPDMTT`, `ABEND0C1` |
| Target library | `HTTPD.LINKLIB`, known to SMP by the DD name `HTPLINK` (`LINKLIB` up to 4.6.0) |
| Distribution library | `HTTPD.AHTTPLOD` |
| Sample library | `HTTPD.SAMPLIB` |

> **This is not the upgrade path.** Installing a newer HTTPD needs nothing from
> this page: each release's SYSMOD carries `DELETE(<previous FMID>)` and SMP
> replaces the modules during the APPLY. Use section 12 to remove HTTPD from a
> system, or to clean up after a test install. The 4.0.x guide sent upgrades
> here; following that now would uninstall a working server for no reason.

> **Did you install a development build of `main`?** Its FMID is the one of the
> release that `main` is heading for. A build of 4.5.0-dev carried `THTP450`,
> which the job in step 2 names as well as the `THTP451` of 4.5.1, the
> `THTP460` of 4.6.0, the `THTP470` of 4.7.0 and the `THTP471` of this release; a
> development build of a later release carries an id that the job does not
> name. Read
> [the section on development builds](#you-installed-a-development-build-with-a-later-fmid)
> first.

**Leftovers from 4.0.x.** If this system was upgraded from 4.0.x rather than
installed fresh, the old versioned libraries are still catalogued and are no
longer referenced by anything — `HTTPD.V4R0M2.*` for 4.0.2, `V4R0M1` for 4.0.1,
`V4R0M0` for 4.0.0. Their SMP inventory entries went with the `DELETE` at
upgrade time, so only the datasets remain. Scratch them at your leisure; check
each name against ISPF 3.4 first, and do not confuse them with the unversioned
`HTTPD.*` libraries that are in use.

**1. Stop the server:** `/P HTTPD`

**2. Cut the FMID out of the SMP inventory.** Submit this — it edits the CDS and
the ACDS and touches no library. It is long on purpose, and on a system that does
not hold all of these ids its `UCLIN` step ends with RC 08; the explanation
follows the job.

```
//HTTPDUCL JOB (SYS),'HTTPD UNINSTALL',
//             CLASS=A,MSGCLASS=H,MSGLEVEL=(1,1),
//             REGION=4096K
//UCLIN   EXEC SMPAPP
//SMPCNTL  DD  *
 UCLIN CDS .
  DEL SYSMOD(THTP471) MOD(HTTPD) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP471) MOD(HTTPDSRV) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP471) MOD(HTTPDM) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP471) MOD(HTTPDMTT) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP471) MOD(ABEND0C1) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP470) MOD(HTTPD) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP470) MOD(HTTPDSRV) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP470) MOD(HTTPDM) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP470) MOD(HTTPDMTT) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP470) MOD(ABEND0C1) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP460) MOD(HTTPD) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP460) MOD(HTTPDSRV) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP460) MOD(HTTPDM) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP460) MOD(HTTPDMTT) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP460) MOD(ABEND0C1) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP451) MOD(HTTPD) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP451) MOD(HTTPDSRV) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP451) MOD(HTTPDM) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP451) MOD(HTTPDMTT) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP451) MOD(ABEND0C1) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP450) MOD(HTTPD) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP450) MOD(HTTPDSRV) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP450) MOD(HTTPDM) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP450) MOD(HTTPDMTT) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP450) MOD(ABEND0C1) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL MOD(HTTPD) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL MOD(HTTPDSRV) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL MOD(HTTPDM) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL MOD(HTTPDMTT) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL MOD(ABEND0C1) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL LMOD(HTTPD) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL LMOD(HTTPDSRV) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL LMOD(HTTPDM) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL LMOD(HTTPDMTT) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL LMOD(ABEND0C1) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP471) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP470) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP460) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP451) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP450) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP440) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP430) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP420) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP410) .
 ENDUCL .
 RESETRC .
 UCLIN CDS .
  DEL SYSMOD(THTP400) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP471) MOD(HTTPD) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP471) MOD(HTTPDSRV) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP471) MOD(HTTPDM) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP471) MOD(HTTPDMTT) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP471) MOD(ABEND0C1) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP470) MOD(HTTPD) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP470) MOD(HTTPDSRV) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP470) MOD(HTTPDM) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP470) MOD(HTTPDMTT) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP470) MOD(ABEND0C1) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP460) MOD(HTTPD) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP460) MOD(HTTPDSRV) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP460) MOD(HTTPDM) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP460) MOD(HTTPDMTT) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP460) MOD(ABEND0C1) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP451) MOD(HTTPD) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP451) MOD(HTTPDSRV) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP451) MOD(HTTPDM) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP451) MOD(HTTPDMTT) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP451) MOD(ABEND0C1) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP450) MOD(HTTPD) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP450) MOD(HTTPDSRV) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP450) MOD(HTTPDM) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP450) MOD(HTTPDMTT) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP450) MOD(ABEND0C1) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL MOD(HTTPD) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL MOD(HTTPDSRV) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL MOD(HTTPDM) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL MOD(HTTPDMTT) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL MOD(ABEND0C1) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP471) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP470) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP460) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP451) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP450) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP440) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP430) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP420) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP410) .
 ENDUCL .
 RESETRC .
 UCLIN ACDS .
  DEL SYSMOD(THTP400) .
 ENDUCL .
 RESETRC .
/*
//LIST    EXEC SMPAPP
//SMPCNTL  DD  *
 RESETRC .
 LIST CDS  SYSMOD(THTP471) .
 LIST CDS  SYSMOD(THTP470) .
 LIST CDS  SYSMOD(THTP460) .
 LIST CDS  SYSMOD(THTP451) .
 LIST CDS  SYSMOD(THTP450) .
 LIST CDS  SYSMOD(THTP440) .
 LIST CDS  SYSMOD(THTP430) .
 LIST CDS  SYSMOD(THTP420) .
 LIST CDS  SYSMOD(THTP410) .
 LIST CDS  SYSMOD(THTP400) .
 LIST ACDS SYSMOD(THTP471) .
 LIST ACDS SYSMOD(THTP470) .
 LIST ACDS SYSMOD(THTP460) .
 LIST ACDS SYSMOD(THTP451) .
 LIST ACDS SYSMOD(THTP450) .
 LIST ACDS SYSMOD(THTP440) .
 LIST ACDS SYSMOD(THTP430) .
 LIST ACDS SYSMOD(THTP420) .
 LIST ACDS SYSMOD(THTP410) .
 LIST ACDS SYSMOD(THTP400) .
/*
//
```

**Why every `DEL` has a block of its own.** The job holds 85 `DEL` statements,
45 against the CDS and 40 against the ACDS. Each one stands in its own
`UCLIN`/`ENDUCL` pair, and a `RESETRC .` follows every `ENDUCL .`. Three
facts of SMP 4 make that necessary (measured on TK5 with SMP 4,
`HMASMP LVL 04.48`):

- **A `DEL` that names an entry the zone does not hold is an error.** It
  reports `HMA2532 ** SYSMOD ENTRY THTP410 TO BE DELETED DOES NOT EXIST` and
  `HMA2560 UPDATE PROCESSING TERMINATED - UPDATE NOT COMPLETE`, and its block
  ends RC 08. A `DEL MOD` or `DEL LMOD` for a missing module reports the same
  pair with `MODULE ENTRY` or `LMOD ENTRY` in the first message (each run in a
  step of its own). `LIST` is different: an id it does not find is RC 04.
- **After such an error SMP ignores every further `UCLIN` in the same step.**
  Each one reports `HMA2293 ** CONTROL STATEMENT IGNORED DUE TO PREVIOUS ERROR`,
  ends RC 12, and its `DEL` statements are discarded without a trace. Separate
  blocks are not enough: with a `UCLIN`/`ENDUCL` pair around every `DEL` but no
  `RESETRC`, the failure at `THTP410` silenced everything after it, and
  `THTP430` and the tombstone `THTP420` were still in the ACDS afterwards.
- **`RESETRC .` between the blocks lifts it.** With it, no `HMA2293` was
  reported and every `DEL` that found its entry was carried out. A new
  `EXEC SMPAPP` step lifts it as well, because each step is a separate SMP
  run.

**Read the return codes as expected, not as a verdict.** The job names ids
that a system does not hold, so its `UCLIN` step ends RC 08 and the `LIST` step
RC 04 on the systems measured. Neither number says whether the removal worked; the
stanzas of the `LIST` in step 3 do.

**What was measured.** The job printed here, for 4.7.1, was not run. It is the
73-statement job of 4.7.0 with the blocks and the `LIST` lines for `THTP471`
added. The 73-statement job was run on two TK5 systems with SMP 4
(`HMASMP LVL 04.48`), with a test package of 4.7.0. On both, the `UCLIN` step
ended RC 08, there was no `HMA2293`, the `LIST` step ended RC 04, and all 18
statements answered `NOT FOUND`.

- A system that took 4.7.0 as its first install, accepted: 29 statements
  reported `HMA2550 UPDATE COMPLETE`, 34 reported `HMA2532` (the ids
  `THTP400` to `THTP451`, and the `DEL SYSMOD(...) MOD(...)` blocks of
  `THTP451` and `THTP450`, none of which it ever held, in both zones) and 10
  reported `HMA3572`. Those 10 are the `DEL SYSMOD(THTP460) MOD(...)` blocks:
  the tombstone exists and lists no module
  (`HMA3572 ** MOD ... TO BE DELETED FROM ENTRY DOES NOT EXIST`).
- A system that had taken 4.6.0 as its first install and was then upgraded to
  4.7.0, accepted: 33 `HMA2550`, 10 `HMA2532` (`THTP400` to `THTP440` in each
  zone) and 30 `HMA3572` (the `MOD` blocks of the tombstones `THTP460`,
  `THTP451` and `THTP450`).

On the first system the two libraries were then scratched and allocated again,
and the install job of 4.7.0 ran with RC 0000 in every step.

Running the 33-statement form of this job (the form that named `THTP430` as
the newest id, with no `MOD` blocks of a second id) on a system that held
`THTP430` and the tombstone `THTP420` and never saw `THTP410` or `THTP400`
gave four failures of 33, RC 08 and RC 04. Run a second time, with no id left,
it gave RC 08 again with no `HMA2550` and no `HMA2293`, and the same `LIST`.

**The modules go as well.** After the job, `LIST CDS MOD(...)`,
`LIST CDS LMOD(...)` and `LIST ACDS MOD(...)` for the five module names answer
RC 04, not found. Before it they list all five, and the CDS load module
entries show `SYSTEM LIBRARY = HTPLINK` for modules of 4.7.0 and
`SYSTEM LIBRARY = LINKLIB` for modules of 4.6.0 and older. The job itself names
no DD, so it is the same for both.

**What was not measured.** The 73-statement job was not run on a system whose
modules belong to 4.6.0 or to an earlier release. The 61-statement form, printed
for 4.6.0, was run on two systems at 4.6.0, a first install and one upgraded
release by release from 4.3.0, and the form for 4.5.1 on 4.5.x systems; the
blocks for `THTP460`, `THTP451` and `THTP450` are the same ones. A system at
4.4.0 or older was not run: its
modules belong to an id that no `MOD` block names, and whether `DEL MOD` and
`DEL SYSMOD` alone remove them cleanly is not known. The `DEL SYSMOD(THTP450)
MOD(...)` blocks were also run on systems that held `THTP450` as a development
build (see
[the section on development builds](#you-installed-a-development-build-with-a-later-fmid)).
A system where single `MOD` or `LMOD` entries are missing while the newest id
is present was not run. Measured is only that such a line, alone in its step,
reports `HMA2532` and `HMA2560` with RC 08. That `RESETRC .` lifts the
`HMA2293` cascade after it, too, is concluded from the cases above, not
measured.

**A new release adds six blocks per zone.** When a later release is
added to this job, its `DEL SYSMOD(<id>)` goes into the CDS and the ACDS as one
more four-line block each (`UCLIN`, `DEL`, `ENDUCL`, `RESETRC`), five
`DEL SYSMOD(<id>) MOD(...)` blocks per zone are added for it, the `MOD` blocks
from `THTP450` on stay (a system at one of those releases owns its modules under
its id), and two lines go into the `LIST` step. No `MOD` block names an older
id; see the system at 4.4.0 or older under
"What was not measured" above.

**3. Read the LIST — this is the actual result.** Every id must answer, in
both zones:

```
THE FOLLOWING SELECTED ENTRIES WERE NOT FOUND OR WERE NOT ELIGIBLE
FOR PROCESSING
 TYPE        NAME
 SYSMOD      THTP470
```

with `HIGHEST RETURN CODE IS 04`. **RC 04 and an empty list means the FMID is
free.** Both zones matter: the CDS records what is applied, the ACDS what is
accepted, and they are separate inventories — an id gone from one and present in
the other is not free.

**Read the stanzas, not the step's return code.** A surviving tombstone (below)
answers RC 00 while the cleared ids answer RC 04, so it does not raise the
step's highest return code above the 04 you were expecting. A stanza naming
`TYPE = FUNCTION` and `DELBY` is an id that is still there.

### The tombstones — one `DEL SYSMOD` each, and there may be several

A system that was upgraded also carries the **tombstone** of every level it
came through: `THTP450` listed as `TYPE = FUNCTION` with `DELBY = THTP451` and
nothing else. A system that took 4.5.1 as a first install carries one as well:
the SYSMOD of 4.5.1 holds `DELETE(THTP450)`, so `THTP450` is a tombstone there
too, in the CDS and in the ACDS, and likewise `THTP440` on a first install of
4.5.0. A first install of 4.6.0 carries two, `THTP451` and `THTP450`, both with
`DELBY = THTP460`, and a first install of 4.7.0 carries `THTP460` with
`DELBY = THTP470`. A first install of 4.7.1 carries two, `THTP470` and `THTP460`,
both with `DELBY = THTP471`. `LIST` answers **RC 00** for those, not RC 04, so the
"RC 04 + empty list = free" rule above reads them as occupied — which is
correct, the ids are spent and can never be reused.

**Tombstones accumulate.** A system that went 4.0.x → 4.1.0 → 4.2.0 → 4.3.0 →
4.4.0 → 4.5.0 → 4.5.1 → 4.6.0 → 4.7.0 carries eight, one for each id from
`THTP400` to `THTP460`. A job that names only the release you are removing and its immediate
predecessor leaves the older ones standing for good. That is why the job above
names **every id HTTPD has ever spent** — `THTP471`, `THTP470`, `THTP460`, `THTP451`, `THTP450`,
`THTP440`, `THTP430`, `THTP420`, `THTP410`, `THTP400` — rather than the ones this
system happens to have seen.

`DEL SYSMOD` does work on a tombstone: on a system holding `THTP430` and the
tombstone `THTP420`, the job above removed both ids from both zones, measured on
TK5 with SMP 4 (`HMASMP LVL 04.48`). On a system that never saw an id the line
is not harmless: it fails with `HMA2532` and RC 08, as step 2 describes, and
the block and the `RESETRC` around it absorb that. Naming every id
unconditionally means the list needs no judgement about which releases this
system has seen, and getting that judgement wrong is exactly the failure it
prevents. Each release adds its own id here.

**4. Scratch the libraries.** `UCLIN` edits the inventory only; the datasets are
still there, and a re-install's allocation job would stop at its `CHECK` step
on them (RC 8, nothing allocated):

```
  DELETE HTTPD.LINKLIB  NONVSAM SCRATCH PURGE
  DELETE HTTPD.AHTTPLOD NONVSAM SCRATCH PURGE
```

If you never submitted the accept job, `HTTPD.HTTPLOAD`, the staging library,
is still there too; scratch it the same way (`DELETE HTTPD.HTTPLOAD NONVSAM
SCRATCH PURGE`). The accept job scratches it, so after that job there is nothing
to do.

> **List the members before you scratch the LINKLIB.** It is a library, not a
> file, and it holds whatever was put there — HTTPD ships five modules, but a
> CGI module from another product is commonly copied in beside them (`MVSMF` is
> the usual one). Those are not SMP's and nothing above deletes them from any
> inventory; the `SCRATCH` simply takes them with it. ISPF 3.4, or
> `IEHLIST LISTPDS`, then re-install what belonged to something else.
>
> This is new in 4.1.0. Under the versioned names an upgrade never scratched
> the library it was installing beside, so the hazard did not arise.

Leave `HTTPD.SAMPLIB` alone if you like — the install job's `DELOLD` step
scratches it on its own.

**5. What is not removed, because SMP never owned it:** the procedure and the
configuration member you copied in step 7, your RAKF definitions, and the
webroot disk `HTTPD.WEBROOT.UFS` with the `MOUNT` statement that names it.
Those are yours to delete — unmount the disk before you scratch it.

### Applied, not accepted: before the accept job

Between the install job and the accept job the function is applied and not
accepted, and SMP still offers more than `UCLIN` there, with a catch each way.
Everything below was measured on throwaway TK5 containers with a test package of
4.7.0 built by mbt 3.2.0 (`HMASMP LVL 04.48`), unless the text names another.
The answer to a `REJECT` after a `RESTORE` (`HMA2462`) comes from runs with the
4.5.1 package. The `RESTORE` job below was run with 4.7.0 on a first
installation on MVS/CE as well.

**For 4.7.1 the id is `THTP471`**: name it where the jobs below name `THTP470`.

**`RESTORE` works on a first installation.** With the install job's `APPLY`
behind you and the accept job not run:

```
//HTTPDRST JOB (SYS),'HTTPD RESTORE',
//             CLASS=A,MSGCLASS=H,MSGLEVEL=(1,1),
//             REGION=4096K
//RESTORE EXEC SMPAPP
//HMASMP.HTPLINK  DD  DISP=SHR,DSN=HTTPD.LINKLIB
//HMASMP.HTTPLOAD DD  DISP=SHR,DSN=HTTPD.HTTPLOAD
//HMASMP.AHTTPLOD DD  DISP=SHR,DSN=HTTPD.AHTTPLOD
//SMPCNTL  DD  *
 RESTORE S(THTP470) DIS(WRITE) .
/*
```

It ends RC 0 with five `HMA2240 SUCCESSFULLY DELETED LMOD … ON HTPLINK LIBRARY`
and `HMA2270 RESTORE PROCESSING SUCCESSFULLY COMPLETED FOR SYSMOD THTP470`. The
function is gone from the CDS and the five modules from `HTTPD.LINKLIB`. It is
gone from the SMP library of received SYSMODs too, so a `REJECT` afterwards has
nothing to do (`HMA2462 … NOT FOUND ON SMPPTS LIBRARY`, RC 12), and you do not
need one. The libraries `HTTPD.LINKLIB` and `HTTPD.AHTTPLOD` and the staging
library stay; the install job can be submitted again as it is, and its `DELOLD`
step scratches the staging library and the sample library first. An accept job
submitted after the `RESTORE` stops in its `GUARD`: RC 4, `NOTAPPL` ends RC 8,
nothing is accepted.

**`RESTORE` is refused on an upgrade.** With the previous release already
accepted, the same job ends RC 12 and changes nothing:

```
HMA2452 ** SYSMOD THTP470 SELECTED FOR RESTORE DELETES SYSMODS
HMA3703 ** RESTORE PROCESSING TERMINATED BECAUSE FUNCTION SYSMOD THTP470 FAILED
```

So the new level cannot be taken out through SMP and the old one put back. The
way out is the removal job of this section, and then an installation of the
release you want.

**Do not `REJECT` between the two jobs.** It is not refused. `REJECT S(THTP470)`
ends RC 4 with `HMA4081 SYSMOD THTP470 NOT APPLIED OR NOT ACCEPTED`, and it
deletes the SYSMOD from the SMP library of received SYSMODs while the CDS still
holds it applied. The accept job then fails: `GUARD` ends RC 0, `ACCEPT` ends
RC 12 with `HMA4012 ** SYSMOD THTP470 SELECTED FOR ACCEPT NOT FOUND ON SMPPTS
LIBRARY`, and `CLEANUP` does not run. A second `REJECT` answers `HMA2462`, RC 12.
The way out is the removal job of step 2 and a fresh install job. It was run on a
first installation: the `UCLIN` step ended RC 08 and the `LIST` step RC 04, and
after the scratch of the libraries the allocation job, the install job and the
accept job ran through.

**The removal job works on an upgrade in this state, too.** The 49-statement
form of the job, printed for 4.5.1, was run on a TK5 system that held `THTP451`
applied over an accepted `THTP450`: the `UCLIN` step ended RC 08 (30 statements
`HMA2550`, 14 `HMA2532`, five `HMA3572` for the `THTP450` blocks of the CDS,
where `THTP450` is a tombstone, and no `HMA2293`), the `LIST` step RC 04, and
all 14 of its answers said not found. Then scratch the libraries as step 4 says,
**including `HTTPD.HTTPLOAD`**, which the accept job would have scratched.

> The `RESTORE`/`REJECT` behaviour of an accepted function was measured on
> 2026-08-14 against an accepted FMID from a package built by this same generator, on an MVS/CE system
> running SMP 4 level 04.48. It is a property of SMP 4 and of accepting a
> function SYSMOD, not of any one product. It was measured again on
> 2026-12-26 on a TK5 container, with the accept job of the 4.7.0 test package
> behind it: `RESTORE S(THTP470)` ended RC 12 with `HMA2452 ** SYSMOD THTP470
> SELECTED FOR RESTORE HAS BEEN ACCEPTED` and `HMA3703`, and `REJECT S(THTP470)`
> ended RC 12 with `HMA2462`. A `RESTORE` job that still names the `HTTPLOAD`
> DD ends in a JCL error before SMP starts, because the accept job scratched
> that library; leave the DD out. The `UCLIN` job above, in its
> 33-statement form, was run end to end on TK5 with SMP 4 (`HMASMP LVL 04.48`)
> on a system holding `THTP430` and the tombstone `THTP420`; the 37-statement
> form was run on a TK5 system holding `THTP450`, `THTP440`, `THTP430` and
> `THTP420`, and on systems holding a development build under `THTP450`; the
> 49-statement form was run on an MVS/CE system holding the released `THTP450`
> and on a TK5 system holding `THTP451`; the 61-statement form was run on two TK5
> systems at 4.6.0; the 73-statement form of step 2 has its figures above. On the
> first system the `UCLIN` step ended RC 08 from four `HMA2532` (`THTP400` and
> `THTP410`, in each zone), 33 statements ended `HMA2550`, there was no
> `HMA2293`, and the `LIST` step ended RC 04 with all six ids not found in the
> CDS and in the ACDS. A first install ran without an error afterwards. The job
> was not run on one with single `MOD` or `LMOD` entries missing. Read the `LIST` output, not the `UCLIN` return codes.

### You installed a development build with a later FMID

A development build of `main` is packaged under the FMID of the release that
`main` is heading for. A build of 4.5.0-dev carried `THTP450`, a build of
4.5.1-dev `THTP451`, a build of 4.6.0-dev `THTP460` and a build of 4.7.0-dev
`THTP470`, all of which the job in
step 2 names. A development build
of a later release carries a later id, which the job does not name. If you
installed such a package by SMP, the system holds an id that the job in step 2
does not remove.

**How to read the ids in this section.** The measurements below were made
before 4.5.0 was released. They used the job as printed for 4.4.0, whose newest
id is `THTP440`, on systems that held the development build `THTP450`.

- For a 4.5.0-dev build under `THTP450`, the three changes listed below are in
  the job of step 2 already. Run it as printed. The same holds for a 4.5.1-dev
  build under `THTP451`, a 4.6.0-dev build under `THTP460` and a 4.7.0-dev build
  under `THTP470`, which were not run.
- For a development build of a later release, read `THTP450` below as the id of
  that build and `THTP440` as `THTP471`. This reading was not measured.

**What the job of step 2 does on such a system.** Measured with SMP 4
(`HMASMP LVL 04.48`) on two systems. The TK5 system held 4.3.0 and 4.4.0,
installed by SMP, before the development build was installed over them. The
MVS/CE system was fresh and held no earlier HTTPD. On both, the job ends
`CC 0008`, and it removes the modules but not the development build:

- The five `DEL SYSMOD(THTP440) MOD(...)` blocks of each zone fail with
  `HMA3572` and `HMA2560`, RC 08. On such a system `THTP440` is only a
  tombstone (`DELBY = THTP450`) and lists no modules:

  ```
  HMA3572 ** MOD HTTPD TO BE DELETED FROM ENTRY DOES NOT EXIST
  HMA2560    UPDATE PROCESSING TERMINATED - UPDATE NOT COMPLETE
  ```

- The `DEL MOD` and `DEL LMOD` blocks end `HMA2550 UPDATE COMPLETE`. The
  module entries are gone from both zones. So are the ids the job names that
  the system held: `THTP440`, `THTP430` and `THTP420` on the TK5 system,
  `THTP440` on the MVS/CE system.
- `THTP450` stays in both zones. Its `MOD` list still names the five modules,
  whose entries no longer exist.
- The libraries are not touched.

`LIST CDS MOD(...)`, `LIST CDS LMOD(...)` and `LIST ACDS MOD(...)` now answer
RC 04, not found, so the modules look free. Only the function itself shows
what is left:

```
THTP450   TYPE            = FUNCTION
          STATUS          = REC  APP  ACC
          FMID            = THTP450
          JCLIN           = YES
          DATE/TIME REC   = 26.301  18:17:20
                    APP   = 26.301  18:17:50
                    ACC   = 26.301  18:18:04
          DELETE VER(001) = THTP440
          MOD             = ABEND0C1  HTTPD     HTTPDM    HTTPDMTT  HTTPDSRV
```

The ACDS stanza of `THTP450` has the status `REC APP ACC RGN`. This is the
TK5 system.

**Why the leftover matters.** With the development build in place, the install
job of the HTTPD 4.4.0 package receives the SYSMOD (`RECV` ends RC 00), but `APPLYCHK` and `ACCEPT` both end
RC 12, and nothing is installed. (That package still had the `ACCEPT` inside the
install job, as every package up to 4.5.1 has; with the accept job of this release
the `ACCEPT` is the accept job's step, and the `APPLYCHK` stops the install job
as before.)

```
HMA3792 ** SYSMOD THTP440 SELECTED FOR APPLY IS DELETED
HMA3703 ** APPLY PROCESSING TERMINATED BECAUSE FUNCTION SYSMOD THTP440 FAILED
HMA2050    APPLY PROCESSING COMPLETED - HIGHEST RETURN CODE IS 12
```

`ACCEPT` reports the same `HMA3792` with `SELECTED FOR ACCEPT`. `THTP450` and
its modules stay as they were, and a restart still prints the banner of the
development build. The cause is the tombstone: after the development build
`LIST CDS SYSMOD(THTP440)` answers `TYPE = FUNCTION` and `DELBY = THTP450`.

A package that was built with a throwaway id of its own (`[smp] fmid` in
`mbt.toml`) is the same case with another name. That was not measured. Read your
id wherever this section reads the id of the development build.

Ask SMP which id the system carries, with this job under the SMP procedure of
your system (`SMPAPP` on TK5):

```
//HTTPDLST JOB (SYS),'HTTPD LIST',
//             CLASS=A,MSGCLASS=H,MSGLEVEL=(1,1),
//             REGION=4096K
//LISTM   EXEC SMPAPP
//SMPCNTL  DD  *
 LIST CDS MOD(HTTPD) .
/*
//
```

The measured job held this statement among others. This is the answer of the
TK5 system, without the page headers of the listing:

```
SMPCDS  MODULE ENTRIES

  NAME

HTTPD     LASTUPD         = THTP450  TYPE=ADD
          LIBRARIES       = DISTLIB=AHTTPLOD
          FMID            = THTP450
          RMID            = THTP450
          LMOD            = HTTPD
```

`FMID = THTP471` is this release, and `FMID = THTP470`, `THTP460`, `THTP451` or `THTP450`
an earlier one or a development build that carries its id. The job of step 2 as
printed names all five. An id later than `THTP471` means that you are in the
right section. `THTP400`, `THTP410`, `THTP420`, `THTP430` and `THTP440` are releases
that the job of step 2 removes, and this section is not yours either. Measured is
`THTP450` as a development build; an id later than `THTP471` was not run.

Run the steps above with three changes to the job of step 2, in both zones:

1. Add a block for `THTP450`: `UCLIN CDS .` (`UCLIN ACDS .` in the ACDS),
   `DEL SYSMOD(THTP450) .`, `ENDUCL .` and `RESETRC .`. Put it ahead of the
   block `DEL SYSMOD(THTP440) .`, in each zone, which is where it stood in the
   job that was run. Each zone has one more block, so the job as printed for
   4.4.0 grew from 35 to 37 `DEL` statements, 21 against the CDS and 16 against
   the ACDS. For a later release the job printed in step 2 grows from 73 to 75,
   40 against the CDS and 35 against the ACDS.
2. In the five `DEL SYSMOD(THTP440) MOD(...)` blocks, name `THTP450` in place of
   `THTP440`. The modules of such a system belong to the newest id. The block
   `DEL SYSMOD(THTP440) .` stays.
3. Add `LIST CDS SYSMOD(THTP450) .` and `LIST ACDS SYSMOD(THTP450) .` to the
   `LIST` step, each ahead of the `THTP440` statement of its zone. It has twelve
   statements then (twenty for a later release), and every one of them must
   show its id as not found, as in step 3.

**What the changed job does.** Measured on the TK5 system and the MVS/CE system
described above and in four further runs. Every statement that
names `THTP450` ends `HMA2550 UPDATE COMPLETE`, in both zones: the ten
`DEL SYSMOD(THTP450) MOD(...)` blocks and the two `DEL SYSMOD(THTP450)`.
The `UCLIN` step still ends `CC 0008` whenever the job names an id the system
does not hold: `HMA2532` and RC 08 come from each `DEL SYSMOD` of an id the
system never held, as step 2 describes. How many there are depends on the tombstones
the system carries. Measured: four statements (`THTP410` and `THTP400` in each
zone) on TK5 after 4.3.0, 4.4.0 and the development build (installed twice); six (`THTP420`
added) on MVS/CE with 4.4.0 installed before the development build; eight
(`THTP430` added) on fresh systems, MVS/CE and TK5 with an emptied inventory.
Because of the `RESETRC .` the job
runs to its end in every case, and `HMA2293` did not appear. Do not wait for
`CC 0000`. The `LIST` is the result.

After the job, the twelve `LIST ... SYSMOD(...)` statements and the eleven
`LIST CDS MOD(...)`, `LIST CDS LMOD(HTTPD)` and `LIST ACDS MOD(...)` statements
all answer `NOT FOUND`, RC 04, on every system measured. Both zones are empty.

Do not scratch the libraries (step 4) if you install a release next. Run the
install job of the release package as in section 6, and not the allocation job
of section 4, which fails on libraries that exist. The inventory is clean, but
`UCLIN` has not touched the libraries: until the release is installed,
`HTTPD.LINKLIB` and `HTTPD.AHTTPLOD` still hold the five modules of the
development build (measured on TK5 with `IEHLIST LISTPDS`: `ABEND0C1`, `HTTPD`,
`HTTPDM`, `HTTPDMTT` and `HTTPDSRV` in each).

If you only remove HTTPD, go on with steps 4 and 5. Step 4 scratches those two
libraries and not `HTTPD.DEV.LINKLIB`, which is yours to scratch. Steps 4 and 5
were not run after a development build.

**Installing the release afterwards.** Measured with the HTTPD 4.4.0 package on
TK5 and MVS/CE, on the systems the changed job had cleaned, without the
allocation job. The package is the one of the 4.4.0 release, **a one-job
package**: its install job accepted as well. Every step of that job ends
`CC 0000`, and it reports ten `HMA2380` lines, one for each of the five modules
in `HTTPD.LINKLIB` and in `HTTPD.AHTTPLOD`. With the package of this release
the install job reports the five of `HTPLINK` (the DD name of
`HTTPD.LINKLIB`) and the accept job the five of `AHTTPLOD`. The two lines below
are from the 4.4.0 run, which is why they show `LIBRARY=LINKLIB` and
`THTP440`:

```
HMA2380    COPY SUCCESSFUL - MOD=HTTPD - LMOD=HTTPD - LIBRARY=LINKLIB - SYSMOD=THTP440 - RETURN CODE=00
HMA2380    COPY SUCCESSFUL - MOD=HTTPD - LMOD=HTTPD - LIBRARY=AHTTPLOD - SYSMOD=THTP440 - RETURN CODE=00
```

`LIST CDS MOD(HTTPD) .` and the other four now show `FMID = THTP440` and
`RMID = THTP440`, and `THTP440` is `REC APP ACC` (`REC APP ACC RGN` in the
ACDS). `THTP450` is not found.

`LIST SYSMOD(THTP430)` now answers `TYPE = FUNCTION` and `DELBY = THTP440`, in
both zones, also on a system that never held `THTP430`. That tombstone is the
release's own and not a leftover of the development build.

After `/S HTTPD`, the console lines show the release. The lines below are from
the 4.4.0 run, whose procedure named the group `USER`:

```
HTTPD000I HTTPD 4.4.0 (93CD307) STARTING
HTTPD005I LIBC370 2.25.1 (FCDE4E8)
HTTPD002I AUTHORIZED BY SVC (MODULE KEY 8)
HTTPD004I STC IDENTITY SET TO HTTPD/USER VIA RACINIT
HTTPD001I HTTPD 4.4.0 READY - SERVING /www
```

**A banner that says `-DEV` after this means that the server was loaded from
another library.** `mbt deploy` writes a development build to
`HTTPD.DEV.LINKLIB` by default, and a procedure whose `STEPLIB` names that
library ahead of `HTTPD.LINKLIB` loads the module from there. Neither an SMP
`DELETE` nor the release install touches `HTTPD.DEV.LINKLIB`. Read the `STEPLIB`
of your started task procedure. If `HTTPD.DEV.LINKLIB` is named there, take it
out, or scratch the library if you do not need it any more, and start HTTPD
again. This was not measured with HTTPD: the development builds of the runs
were installed from the SMP package and not deployed with `mbt deploy`.

**What has not been measured.**

- The runs did not stop HTTPD before the jobs (step 1 of this chapter). The
  server was running while SMP replaced the modules, and it was restarted after
  the install.
- A development build installed directly over a system that holds 4.3.0 or
  older, and a system with a history older than 4.3.0 (`THTP410`, `THTP400`).
- Steps 4 and 5 after a development build (the path that only removes HTTPD).
- The release install over a system that only the job of step 2 cleaned, with
  `THTP450` still in the inventory.
- The 4.5.0 package installed after the job of step 2 has removed a development
  build of 4.5.0-dev, which carries the same `THTP450`. Measured is the 4.4.0
  package after a 4.5.0-dev build.
- The 4.5.0 package installed over a 4.5.0-dev build without the job of step 2
  in between. Run the job first.
- The job of step 2 on a system whose modules belong to 4.5.1 or 4.5.0, and on
  one at 4.4.0 or older. Step 2 says what is expected and what is not known.

---

## 12a. Upgrading from 4.0.x

> **Do this with the 4.1.0 package, not this release's.** This release deletes
> `THTP470` and `THTP460` only, so on a 4.0.x system — where the modules belong to `THTP400` —
> its install selects nothing and copies nothing while every step ends `RC 00`.
> Download 4.1.0 from the releases page, follow the steps below with it, and
> confirm the 4.1.0 banner. Then upgrade to 4.2.0, 4.3.0, 4.4.0, 4.5.0, 4.6.0 and
> this release the ordinary way, one after the other: stop, install, start, with no
> allocation step. The packages of 4.1.0 to 4.5.1 are one-job packages: their
> install job has eight steps and accepts the function itself, so there is no
> accept job to submit for them. The separate accept job
> ([step 10a](#10a-accept-the-sysmod)) comes with the packages of 4.6.0 and of
> this release.

Those releases put their datasets in `HTTPD.V4R0M0.*`, `HTTPD.V4R0M1.*` or
`HTTPD.V4R0M2.*`, so nothing of 4.1.0 lands on top of them. That makes
this upgrade a **move** rather than a replacement — but it is still just the
ordinary install, in order, with three extra things to remember.

**There is nothing to uninstall first.** `DELETE(THTP400)` does the inventory
work even though the old modules are in a library 4.1.0 never names.

The reason is that **SMP does not record which data set an element lives in —
it records the ddname the install job used.** Both generations' libraries end
in `LINKLIB`, and the ddname comes from that last qualifier, so both installs
use ddname `LINKLIB`: pointing at `HTTPD.V4R0M2.LINKLIB` in the one case and
`HTTPD.LINKLIB` in the other. When 4.1.0's `APPLY` deletes the
predecessor's load modules it resolves `LINKLIB` **in its own job**, which
points at the new library. It deletes from there, reports success, and copies
the new modules in. `HTTPD.V4R0M2.LINKLIB` is never opened, and nothing in the
job log mentions it. (That explanation is `mvslovers/ftpd`'s, from the same
crossing at `TFTP110`.)

Measured on 2026-09-14 on a test system with throwaway ids: SMP
reported `HMA2240 SUCCESSFULLY DELETED LMOD …` for each module against the new,
still-empty library without complaint, copied all five in
(`HMA2380 … SYSMOD=<new>`), and `MOD(HTTPD)` came back reading
`FMID = <new>  RMID = <new>`. The predecessor became a `DELBY` tombstone in both
zones, and **its library was left untouched, every member still in place.** ftpd
measured the identical shape on a second system — two systems, two products,
same result.

**So the old library keeps a working, `AC(1)` copy of the previous release**,
and that is what makes steps 4 and 5 below the ones that decide whether you are
running 4.1.0 at all. Miss them and HTTPD starts, serves, and logs no error —
it is simply the old build.

1. **`/P HTTPD`.**
2. **Run step 4.** This is the one upgrade that allocates: `HTTPD.LINKLIB` and
   `HTTPD.AHTTPLOD` are new names on this system. They are created beside the
   old libraries, not over them.
3. **Steps 3 and 6, with the 4.1.0 files** — upload and install; the SMP
   output names `THTP410`, not the id step 6 shows. Expect the `APPLY` to end
   `COND CODE 0004` on `HMA2461`; that is the deleted level having no `SMPSCDS`
   backup entry, and the accept job does not look at it.
4. **Re-point `STEPLIB`** in your `HTTPD` procedure to `HTTPD.LINKLIB`.
5. **Replace the APF entry — do not add one.** If you took the APF route rather
   than RAKF, `SYS1.PARMLIB(IEAAPF00)` names the old library. **Remove that
   line**, then add the new one. An entry is `dsname volser` and the list is
   read only at IPL, so an old entry left beside the new one survives until the
   next one — and it stays dangerous after the library is scratched: allocate
   anything with that name on that volume later and it is APF-authorised
   without anyone asking. For an `AC(1)` product that is a loaded weapon lying
   in a drawer. **This is the last time the entry needs changing**, because the
   name no longer carries a version.
6. **Copy over anything that was not ours.** A CGI module from another product
   lives in the same library and SMP knows nothing about it — `MVSMF` is the
   usual one. It is still in the old `HTTPD.V4R0M*.LINKLIB` and it is *not* in
   the new one. Its own installation is the right way to put it back; a plain
   `IEBCOPY` works if you only need the server up.
7. **Copy what you want out of the old `SAMPLIB`.**
8. **Check every route for an `AUTH=`** (the security note at the top of this
   guide), then **`/S HTTPD`, and read the banner before going further.** The
   banner is a gate, not a formality:

   ```
   HTTPD000I HTTPD 4.1.0 (xxxxxxx) STARTING
   HTTPD005I LIBC370 1.0.6
   ```

   Either line still showing the release you came from means step 4 did not
   take and you are running the **old** build out of the old library. Nothing
   else reports this — the install succeeded, SMP is satisfied, and every
   condition code says so. Do not continue to step 9 until the banner is right.
9. **Only now scratch the release you came from:**
   `DELETE HTTPD.V4R0M*.LINKLIB / .AHTTPLOD / .SAMPLIB NONVSAM SCRATCH PURGE`.

**If you stop after step 3 you have not upgraded**, and that is why step 8 is a
step rather than a footnote. Steps 4 to 9 are a **deliberate rollback window,
then a scratch**: both installations sit on the disk side by side until you
close it, so a bad start is one procedure edit away from being undone. Treat it
as a window you chose and then closed, not a state to leave the system in. It
exists only because the names change, so this is the last upgrade that has one.

The alternative — scratching the old libraries *first*, so a forgotten repoint
fails loudly with `S806` instead of quietly running the old build — buys that
safety by giving up the rollback. A positive check is worth more than an absent
crash, which is why the banner gate replaces it here.

The webroot disk is not part of this. It keeps its name, it is not SMP's, and
nothing above touches it.

---

## Troubleshooting

| Symptom | Likely cause |
|---------|--------------|
| A `POST` is answered `408 Request Timeout` | The body did not arrive in time: no new byte for `CLIENT_TIMEOUT` seconds, or not complete after three times that. Either `Content-Length` announces more bytes than the client sends, or the client is slow; for a slow client raise `CLIENT_TIMEOUT`. From HTTPD 4.7.1 |
| Allocation job ends `CC 0008`, step `CHECK` RC 8, `ALLOC` not run | The libraries exist, so `CHECK` stopped the job before anything was allocated (see step 4). Either it was already run, or you are upgrading from 4.1.0 or later, where the libraries are already there and the APPLY replaces their contents. Skip step 4 — do not force it. If this is a TK5 or hand-filled system and HTTPD was never installed from SMP, the library is one SMP does not own: [rename it first](#a-library-that-smp-does-not-own) |
| Allocation job ends `COND CODE 0000` with `IEF287I … NOT CATLGD 2` | The allocation job of a release before this one, run on a name that was already catalogued: it left an uncatalogued copy on the volume. Scratch it as [described here](#a-library-that-smp-does-not-own) |
| Allocation job holds, console `IEF238D … REPLY DEVICE NAME OR 'CANCEL'` | `TGTVOL` or `DLBVOL` names a volume that is not mounted. Reply `CANCEL`, correct the volume in the `EXEC ALLOC` statement and submit again — step 4 |
| `RECV1`/`RECV2` fails on MVS/CE, no volume to allocate on | Add `VOLUME('PUB000')` (or a volume of yours) to both `RECEIVE` commands — step 6 |
| `RECV1`/`RECV2` fails, target exists | A previous release's `HTTPD.HTTPLOAD`/`HTTPD.SAMPLIB`, or something else allocated it. RECEIVE refuses to merge; scratch it and re-run |
| `APPLY` RC 00, no `HMA2380` at all, library unchanged | The modules still belong to an FMID that this SYSMOD does not delete. Usually a release was skipped: see "Coming from an older release" above. `LIST CDS MOD(HTTPD)` names the owner in `FMID`/`RMID`. `NOT SEL` in the element summary is no sign either way, because a good upgrade prints it too. If the owner is the previous release, the SYSMOD's `++VER` is missing its `DELETE` — a packaging fault, not an operator one; report it |
| `APPLY` ends `COND CODE 0004`, `HMA2461 … NOT FOUND ON SMPSCDS` | Normal on an upgrade: the deleted level has no backup entry. The install job ends there, and the accept job's `GUARD` asks the SMP inventory, not this return code |
| Accept job ends `CC 0008`, `GUARD` RC 4, `NOTAPPL` RC 8, `ACCEPT` and `CLEANUP` not run | `THTP471` is not applied: the install job did not get as far as the `APPLY`, it never ran, or a `RESTORE` took the function out. Nothing was accepted and nothing scratched. Run the install job first ([step 10a](#10a-accept-the-sysmod)) |
| Accept job ends `JOB FAILED - JCL ERROR`, `IEF212I … HTTPLOAD - DATA SET NOT FOUND` | The accept job was run before, and the staging library is gone. The function is accepted already; there is nothing to repeat |
| Accept job: `GUARD` RC 0, `ACCEPT` RC 12, `HMA4012 … NOT FOUND ON SMPPTS LIBRARY` | A `REJECT` removed the SYSMOD between the two jobs. See [Applied, not accepted](#applied-not-accepted-before-the-accept-job) |
| `APPLYCHK` ends non-zero, `APPLY` skipped | Read the SMP output — the check exists to stop before anything is written. A missing DD is the usual cause |
| `APPLY` RC 00 but fewer than five `HMA2380` lines | A module was lost. Count them, then look in the library itself |
| SMP reports success, but a module is not where you expected | A ddname says nothing about the dataset behind it. Check the JCL, then look at the library itself |
| `S806` (module not found) at `/S HTTPD` | `STEPLIB` in the procedure does not name the LINKLIB the APPLY wrote to |
| `/S HTTPD` rejected — procedure not found | Procedure not copied into a PROCLIB in the started-task concatenation |
| `HTTPD012E … UNABLE TO DYNAMICALLY OBTAIN APF AUTHORIZATION`, no listener | No RAKF (so no SVC 244) and no APF entry — step 2. With RAKF 2 also a user `HTTPD` whose group has no READ on `FACILITY SVC244` — step 8. This one is fatal, not a warning |
| `HTTPD014E`/`015E`/`016E` and the step ends before any banner | A `SYSPRINT`, `SYSTERM` or `SYSIN` DD in the procedure — step 7 |
| `HTTPD037E HTTPD IS ALREADY ACTIVE ON PORT n` | An older instance still holds the port: still running, or still ending (up to about 50 s after `/P HTTPD` with clients connected). Wait for `$HASP395 HTTPD ENDED` — steps 5 and 10 |
| `HTTPD030I EADDRINUSE, WAITING …`, repeating | The old instance is gone and the TCP/IP stack has not released the port yet. The new one retries every `BIND_SLEEP` s, `BIND_TRIES` times, and comes up by itself — [Restarting](#restarting) |
| `HTTPD030E BIND() FAILED …` and the step ends | Every retry failed. The port is held by something else, or by the stack for longer than `BIND_TRIES` × `BIND_SLEEP` seconds — [Restarting](#restarting) |
| `HTTPD004W RACINIT ENVIR=CREATE FAILED` | The `STCUSER`/`STCGRP` userid is not defined to RAKF — step 8. With `RC=8` on RAKF 1.2.x (TK5) the cause can also be a user table that is missing or invalid; the start then writes `HTTPD042W` too (next row). Correct the table, IPL, then restart HTTPD. Not fatal, and that is the danger: the identity switch runs before the listener opens, so the server still comes up (`HTTPD054I`, `HTTPD001I`) on the inherited `STC`/`STCGROUP` identity, which holds ALTER on data sets on the stock profiles. A module that sets no identity of its own runs with it. Keep clients away, or `/P HTTPD`, until a start prints `HTTPD004I` instead |
| `HTTPD042W SECURITY SYSTEM ACCEPTS ANY USERID, ALL LOGINS REFUSED`, and every login gets `401` | RAKF 1.2.x has no valid user table, for example because the load of `SYS1.SECURE.CNTL(USERS)` was rejected at the IPL (`RAKFUIDS2`, `RAKFUIDSX`). The console shows `RAKF0001` and `RAKF0002` before the message, and from 4.6.0 `HTTPD004W … RC=8`. Correct the table, IPL, then restart HTTPD: a running server does not test again. Paths that need no login are still served meanwhile |
| `S RAKFUSER` ends `RAKFUIDS2 INPUT DATA INVALID OR OUT OF SEQ.`, `ABEND U0200` (TK5) | A `USERS` line has no password in columns 19-26, or a field sits in the wrong column — step 8 |
| `HTTPD044W UNABLE TO INITIALIZE FILE SYSTEM` | HTTPD could not create the control block of its file system (a failed storage request). It does **not** mean that UFSD is down: without UFSD there is no message at the start — step 2. Static files fail with `404`; a module that does not use the file system is not affected |
| `HTTPD043W UFSD NOT REACHABLE OR A DIFFERENT LEVEL, FILES UNAVAILABLE` | A file request got no session from UFSD: it does not run, or it is of the other line (HTTPD 4.7 needs UFSD 2.0). The request got `503`. At most one line is written per 60 seconds, and nothing needs a restart of HTTPD once UFSD runs — step 2 |
| `HTTPD045E UFS READ ERROR RC=n, RESPONSE ABORTED: path, s SUPPRESSED` | UFSD could not read a file it had opened; `RC=52` is an I/O error. `path` is the page, or the included file when the error was inside a server-side include. At most one line is written per 60 seconds; `s` counts the errors held back in between. Look at UFSD's own messages and at the volume behind the webroot. The client gets no error status, because `200` was already sent: the body stops short and the connection is closed. A client on HTTP/1.0 that was sent an HTML page cannot tell that from the end of the file, so this line is the only sign. See [messages.md](https://github.com/mvslovers/httpd/blob/main/docs/messages.md) |
| `HTTPD065W CLIENT a.b.c.d ABANDONED, NO SEND PROGRESS FOR 10 SEC, n BYTES SENT, s SUPPRESSED` | A client took no data at all for 10 seconds while HTTPD was sending it a response (a chunked HTTP/1.1 response, or the body of a static file), so the response was cut off and the connection closed. Not a fault of the server: usually a client that stopped reading or a peer that went away. If many different addresses appear together, look at TCP/IP on the MVS side. At most one line is written per 60 seconds; `s` counts the clients abandoned in between and not reported. See *Abandoned clients and the flood guard* in [messages.md](https://github.com/mvslovers/httpd/blob/main/docs/messages.md) |
| One request out of many takes 25 to 150 seconds under sustained load, the rest answer in about a second, and no console message appears | A known issue in this release, independent of `RESIDENT=`: single requests were seen to stall for 25 to 150 seconds in soak runs of 20,000 to 30,000 requests, with the median at 0.2 s and the 95th percentile near 1 s. The cause is not known and it has not been reproduced on demand. A request that a client abandoned at 60 s and sent again was answered the second time. Nothing to configure; use a client timeout and a retry. Tracked in [#350](https://github.com/mvslovers/httpd/issues/350) |
| `HTTPD908E EXTERNAL PROGRAM MVSMF …` on every `/zosmf/` request | mvsMF is not in the STC's STEPLIB — step 2. `was not found` is the LINK completion code `S806`: the member is in neither `STEPLIB` nor the link list. `could not be loaded` is any other LINK failure; the real code is in the `IEA703I` line beside it. `106-0F` is not a storage shortage (that is `106-0C`): IBM describes it as an uncorrectable I/O error, or an error in the load module that made the channel program fail. Look at the library and the member, not at the region. A failed fetch costs the module's storage until the server stops; `RESIDENT=YES` (the default) avoids the per-request fetch, see [server-modules.md](https://github.com/mvslovers/httpd/blob/main/docs/server-modules.md) and the _HTTPD User's Guide_ (ML07-0001), chapter "Routes and Server Modules", section "Modules Held in Storage: RESIDENT" |
| `@@CRT0 - No storage for C stack` on the console, `HTTPD908E EXTERNAL PROGRAM … failed with U0801 ABEND`, the client gets `503`; only under load, several module requests at the same time | The region has no free block for the stack of one more module request: 262,328 contiguous bytes for a module that sets no stack size, 131,120 bytes for HTTPLUA 1.0.0 (an earlier build sets none), about 64 KB for mvsMF. Lower `MAXTASK` and keep `REGION=8M`. `HTTPD904E` and `HTTPD999E` in the same window say the same of the server's own storage. Step 7, *The region*, and the _HTTPD Reference_ (ML07-0002), chapter "The Started Task and the Package", section "The region" |
| `HTTPD420E ROUTE AUTHORIZATION POLICY INCOMPLETE`, `CC 0008` | A route's `AUTH=` value is not `NONE`/`FORM`/`BASIC`/`TOKEN`, or a `LOGIN=` line survives in the member — step 7 |
| `HTTPD064E SOCKET THREAD IS NOT RUNNING`, `CC 0008`, no `HTTPD001I` | The thread that takes in connections ended or never began to accept. The server stops rather than say `READY` over a listener nobody serves. Start it again; if it repeats, report it with the console log from `HTTPD000I` on |
| `HTTPD038E READ ERROR ON DD:HTTPPRM`, `CC 0008` | The member was found but could not be read to the end — a media or DCB problem, not a configuration one. Check the PARMLIB dataset and whether the `HTTPPRM` DD overrides DCB attributes that disagree with it |
| `HTTPD425W NO PROFILE FOR …` | A `RES=` names a resource no RAKF profile covers, so that route is gated by `AUTH=` alone — step 8. `RES=` on an mvsMF route needs mvsMF 1.4.0 or later. From that level on the module refuses every user itself until `FACILITY:MVSMF.CONSOLE` is defined, so for that resource the warning concerns HTTPD's route only |
| `403` on `/zosmf/restconsoles/…`, plain-text body | The user has no READ on `FACILITY MVSMF.CONSOLE` — step 8. A `403` is HTTPD's gate, not mvsMF's |
| `500` on `/zosmf/restconsoles/…`, z/OSMF error report with category 4 | mvsMF 1.4.0 and up: the check inside mvsMF refused the user. HTTPD's `403` comes first, so this shows when HTTPD let the request through: the profile is not defined (`HTTPD425W` at start) — step 8 — or the route stands after `/zosmf/*` and HTTPD's check is never made |
| `/zosmf/restconsoles/…` answers `200` to a user the profile excludes | The usual causes: the route stands after `/zosmf/*` (check the order of the `HTTPD036I` lines at startup), or the profile is not loaded yet — reload it, step 8 |
| A route answers `200` to anyone | It carries no `AUTH=`, or no route claims the path at all. Both are public by design — step 7. `/.dsrv?target=MOD` prints the policy each route actually got |
| `401` on a route showing `AUTH=NONE` | Not HTTPD's gate. mvsMF runs its own auth track on `/zosmf/*` — establish which layer answered before debugging HTTPD's |
| `S106` at start on a freshly installed library | The XMIT was uploaded in text mode. Re-upload in **binary** and re-run the install job |
| `UFSD124E SUPERBLOCK READ/VALIDATION FAILED` at `MOUNT` | The webroot dataset was not allocated `RECFM=U BLKSIZE=4096` — step 9 |
| `UFSD044E … NOT A VALID UFS DISK` at `MOUNT` | The data set holds no file system of format 2, for example because the image was uploaded in text mode — step 9 |
| `UFSD041E … FORMAT 1 DISK` at `MOUNT` | The webroot disk is one that HTTPD 4.6.0 or earlier served. UFSD 2.0 does not mount it — step 9 |
| `404` on `/` with UFSD running | The webroot is mounted somewhere other than `DOCROOT`, or nothing is mounted there at all — step 9 |
| The step ends `CC 0000` but nothing was ever served | A clean `/P HTTPD` and a refused start are `CC 0000` and `CC 0008`. If it is 0000, the server ran — look for what stopped it |

For the complete message reference, see
[messages.md](https://github.com/mvslovers/httpd/blob/main/docs/messages.md).
