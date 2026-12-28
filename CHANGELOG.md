# Changelog

Changes that matter to someone who installs or runs HTTPD.

## 4.7.0 (not yet released)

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
