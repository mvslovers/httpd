# Changelog

Changes that matter to someone who installs or runs HTTPD.

## 4.7.0 (not yet released)

### The sample procedure names the group STARTED

The sample started task procedure `HTTPD` now has `STCGRP=STARTED`; it had
`STCGRP=USER` before. Its comments now say when the user of the started task
needs `READ` on `FACILITY SVC244`. The earlier comment said that it never does,
which is wrong for RAKF 2.

An upgrade does not change your own copy of the procedure in `SYS2.PROCLIB`.

#### With RAKF 2.0.0 or later (MVS/CE, TK5 Update 6)

If the load library of HTTPD is not on the APF list, the group of the user
`HTTPD` needs `READ` on `FACILITY SVC244`. The group `STARTED` has it in the
profiles that MVS/CE and TK5 Update 6 ship; the group `USER` does not.

A user in the group `USER`, as earlier instructions showed, ends the start of
the server with `RAKF000A ... FACILITY,SVC244` and `HTTPD012E`. This is not new
in 4.7.0. Changing `STCGRP` in your procedure does not help, because RAKF takes
the group from the user's own entry. Define the user again in `STARTED`:

```
DELUSER HTTPD
ADDUSER HTTPD PASSWORD(......) DFLTGRP(STARTED)
```

`DELUSER` removes the whole entry of the user, so note any further groups first
and connect them again. Load the table with `S RAKFUSER`, then start HTTPD.

Then set `STCGRP=STARTED` in your procedure too. With `STCGRP=USER` the server
starts, but the message `HTTPD004I` names the group `USER`.

#### With RAKF 1.2.x (TK5 before Update 6)

Nothing has to change. HTTPD starts with the user in the group `USER` or in
`STARTED`, and the profiles of TK5 Update 5 name neither group.

RAKF 1.2.x gives the task the group that the procedure requests, whatever the
line in `SYS1.SECURE.CNTL(USERS)` says. If you take over the new sample
procedure, HTTPD therefore runs in the group `STARTED`. If you have given the
group `USER` access to something that HTTPD needs, such as its Parmlib data
set, either keep `STCGRP=USER`, or give `STARTED` the same access and change the
line in `USERS` to `STARTED`.
