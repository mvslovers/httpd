# Changelog

Changes that matter to someone who installs or runs HTTPD.

## 4.7.1

HTTPD (httpd) 4.7.1 fixes one fault of 4.7.0. The FMID is `THTP471`, and it
deletes `THTP470` and `THTP460`.

### Upgrading

- **From 4.7.0:** install 4.7.1 over it.
- **From 4.6.0:** install 4.7.1 directly; 4.7.0 is not needed in between.
  Everything under "Before you upgrade" of 4.7.0 applies to you, UFSD 2.0 and
  the converted disks above all.

### Fixed

- **A POST body that arrives in pieces is read whole** (#634). HTTPD read the
  body of a request with a `Content-Type` header once, took what had arrived by
  then for the whole body and called the module with it. On a slow connection a
  request could succeed although the server had seen only a part of it. If the
  headers arrived alone, the connection was closed without an answer. HTTPD now
  waits until as many bytes are there as `Content-Length` announces.

### What a client can notice

- A body that stays incomplete is answered with `408 Request Timeout`, and no
  module is called. HTTPD waits `CLIENT_TIMEOUT` seconds (default 10) for the
  next byte, and at most three times that for the whole body. A client that
  announces more bytes in `Content-Length` than it sends gets this answer; until
  now the module ran with what had arrived. Raise `CLIENT_TIMEOUT` if a client
  needs longer than this to send up to 3999 bytes.
- A client that closes the connection before the body is complete gets no
  answer, and no module is called.

Nothing changes for a request without a `Content-Type`, with a chunked body, or
with a body of 4000 bytes or more.

## 4.7.0

HTTPD (httpd) 4.7.0 moves the server to UFSD (ufsd) 2.0 and closes two gaps in
the checks of module routes. Read "Before you upgrade" first. The FMID is
`THTP470`, and it deletes `THTP460`.

### Before you upgrade

The [installation guide](docs/installation.md) gives the order of the steps.

#### UFSD 2.0

- **HTTPD 4.7.0 works with UFSD 2.0 only**, and needs UFSD 2.0.0 or later; a
  release candidate is not enough. HTTPD 4.6.0 and earlier do not work with
  UFSD 2.0. Upgrade both together. SMP does not check the UFSD level. UFSD stays
  optional: a server that runs without it needs none.
- **A server module that uses files needs a build for UFSD 2.0.** HTTPLUA
  (httplua), HTTPREXX (httprexx) and mvsMF (mvsmf) are such modules, and the
  HTTPD package does not bring them. Have their builds ready before you stop the
  servers. If you cannot do without a module that has no such build, stay on
  HTTPD 4.6.0 and UFSD 1.5.x.
- A module of your own that uses files has to be linked again with the `libufs`
  of UFSD 2.0. Every other program that uses UFSD needs a level that is built
  for UFSD 2.0, too.
- **Convert your disks.** UFSD 2.0 mounts disks of format 2 only. It refuses an
  older disk with `UFSD041E`, and the webroot disk of HTTPD 4.6.0 and earlier is
  such a disk. Convert your disks as "Upgrading to UFSD 2.0.0" in the
  [UFSD User's Guide](https://mvslovers.readthedocs.io/projects/ufsd/en/latest/)
  describes. The image `httpd-webroot.img` of 4.7.0 is in format 2. To build an
  image of your own, use ufsd-utils 2.0.0 or later.
- Check who may read your files, and what your module clients send. See "Files
  are read as the user of the request" and "Security" below.

#### SMP

- **The upgrade starts at 4.6.0.** `THTP470` deletes `THTP460` and nothing else.
  From an older release, bring the system to 4.6.0 first, as the installation
  guide describes. If you skip a release, the install job ends without an error
  and copies nothing.
- On TK5 Update 6 this is a first installation, not an upgrade: SMP did not
  install the HTTPD that comes with it. Follow "TK5 Update 6" in the
  installation guide.
- SMP now installs `HTTPD.LINKLIB` through the DD name `HTPLINK`. Releases up to
  4.6.0 used `LINKLIB`, which the SMP procedure also uses for `SYS1.LINKLIB`.
  The jobs of the package have both statements. **Do not remove
  `//HMASMP.LINKLIB`:** without it, an upgrade deletes the members with the
  names of the HTTPD modules from `SYS1.LINKLIB`.
- A job of your own that names the target library, a `RESTORE` for one, needs
  `//HMASMP.HTPLINK DD DISP=SHR,DSN=HTTPD.LINKLIB`.
- After an upgrade, SMP refuses `RESTORE` of 4.7.0. If you may want to go back,
  keep a copy of `HTTPD.LINKLIB` and of your old disks. Going back also means
  going back to UFSD 1.5.x.

### Files are read as the user of the request

- HTTPD reads a static file as the user of the login of the request, and as
  `nobody` without a login. UFSD 2.0 checks the owner, group and mode of the
  file. A file that UFSD refuses gets `403 Forbidden`. The route still decides
  who may ask at all. A server module that takes its file system session from
  HTTPD gets the same user.
- A session for which UFSD does not set this user is not used. HTTPD writes
  `HTTPD046E`, once per start.
- A file request for which HTTPD gets no session from UFSD is answered
  `503 Service Unavailable`, and the console shows `HTTPD043W`, at most once in
  60 seconds. Before, the request got `404` without a message. Files are served
  again as soon as UFSD runs, without a restart of HTTPD.
- A file system session now lasts for one request, not for the connection. A
  connection that stayed open while UFSD was restarted no longer gets `404`. A
  module of your own must not keep the session of `http_get_ufs()`, a file
  opened on it or its working directory for a later request.

### Security

Update from 4.6.0 and earlier. The releases 4.0.0 to 4.6.0 are affected,
including the 4.5.1 that TK5 Update 6 ships.

- Request paths are now treated the same on every route. A `MOD=` route with a
  path pattern now answers `400 Bad Request` for a path that is not in the plain
  form that the HTTPD Reference describes. Before, it passed such a path to its
  module.
- The files of the login page are now treated the same on every route. They need
  no login only where HTTPD serves them as static files. Where a `MOD=` route
  matches them, they need the login of that route and pass its `RES=` check.
  A form login still returns to the address that you asked for.

### Routes with several wildcards answer in bounded time

A long request path could take very long to match against a route with several
`*` in its pattern, and the request got no answer in that time. The time is now
limited. Routes with one `*` at the end, such as `/zosmf/*`, were not affected.
You do not have to change your configuration. A path that ends where a route
pattern has a `*` with more characters behind it could match by mistake; it no
longer does.

### Other changes

- A session token that HTTPD refuses no longer counts as use of its session.
  Before, it restarted the idle time (`SESSION_TIMEOUT`).
- A query or form parameter named `STRING`, in any case, no longer replaces
  `QUERY_STRING` or `POST_STRING`. It gets no variable of its own.
- `DISPLAY THREADS`, `SET MINTASK` and `SET MAXTASK` show their values also when
  HTTPD is built with LIBC/370 (libc370) 2.30.0 or later. Such a build of 4.6.0
  writes `%llu` or `%016llX` in their place.
- The manuals no longer advise `REGION=16M` for many parallel requests. The
  server was seen to end with abend S40D with that value. Keep `REGION=8M`, as
  the sample procedure has it. If module requests then fail for lack of storage,
  lower `MAXTASK`.

### The sample procedure names the group STARTED

The sample started task procedure `HTTPD` now has `STCGRP=STARTED`; it had
`STCGRP=USER` before. Its comments now say when the user of the started task
needs `READ` on `FACILITY SVC244`. The earlier comment said that it never does,
which is wrong for RAKF 2.

An upgrade does not change your own copy of the procedure in `SYS2.PROCLIB`.

On every RAKF level the server runs in the group of the entry of its user, not
in the group that the procedure names. `STCGRP` only changes the group that the
message `HTTPD004I` shows. To change the group of the server, change the entry
of the user.

#### With RAKF 2.0.0 or later (MVS/CE, TK5 Update 6)

Unless every library in the `STEPLIB` of your procedure is on the APF list, the
group of the user `HTTPD` needs `READ` on `FACILITY SVC244`. The group `STARTED`
has it in the profiles that MVS/CE and TK5 Update 6 ship; the group `USER` does
not.

A user in the group `USER`, as earlier instructions showed, ends the start of
the server with `RAKF000A ... FACILITY,SVC244` and `HTTPD012E`. This is not new
in 4.7.0. Changing `STCGRP` in your procedure does not help. You have two ways
to solve it:

- Put every library in the `STEPLIB` of your procedure on the APF list
  (`SYS1.PARMLIB(IEAAPF00)`, read at IPL). HTTPD then does not use `SVC244`, and
  the user needs no access to it. An entry for the load library of HTTPD alone
  is not enough: if `STEPLIB` also names the library of mvsMF, that one needs an
  entry too.
- Or define the user again in `STARTED`, as follows.

```
DELUSER HTTPD
ADDUSER HTTPD PASSWORD(......) DFLTGRP(STARTED)
```

`DELUSER` removes the whole entry of the user, so note any further groups first
and connect them again. Give `HTTPD` a password of its own that no other user
has: whoever knows it can sign on as a user that may use `SVC244`, and so obtain
APF authorization.

A profile table from an earlier RAKF level may not name `STARTED` on `SVC244`.
Then permit it, and reload the profiles with `S RAKFPROF`:

```
PERMIT SVC244 CLASS(FACILITY) ID(STARTED) ACCESS(READ)
```

Load the user table with `S RAKFUSER`, set `STCGRP=STARTED` in your procedure,
and start HTTPD. With `STCGRP=USER` the server starts too, but the message
`HTTPD004I` names the group `USER`.

#### With RAKF 1.2.x (TK5 before Update 6)

Nothing has to change, and nothing has to be permitted. HTTPD starts with the
user in the group `USER` or in `STARTED`.

With the new sample procedure and the user still in `USER`, `HTTPD004I` names
`STARTED` while the server runs in `USER`. If the message is to name the group
that applies, keep `STCGRP=USER` in your procedure.
