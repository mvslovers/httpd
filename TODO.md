# HTTPD — Open Work, Ranked

**State lives on GitHub, not here.** `gh issue list --repo mvslovers/httpd` is
the source of truth for what is open, closed or newly filed. What this file adds
is the part the tracker cannot hold: the **order**, the reason for it, and which
items wait on a decision rather than on code.

**It carries nothing that is copied.** Where a chain of reasoning already has an
owner — the issue thread, the PR, a design document — this file points at it and
stops. `CLAUDE.md` forbids a task list in itself because a copy of a tracker is
wrong the first time someone closes something, and the only defence that works
is to hold nothing worth going stale.

*Last reconciled against the tracker: 2026-12-30, against `origin/main` 3d8df05. 4.7.0 is
released (tag `v4.7.0`; its FMID `THTP470` is spent). `main` is at 4.7.1 for the patch release of
#634 (`THTP471`; #640 is the change that carries this edit and has no row) and goes back to
4.8.0-dev after the tag, with a `delete` that names `THTP471`. Open in 4.8.0: #176, #271, #322, #323, #350, #392,
#393, #413, #524, #530, #582, #587, #600, #606, #609, #612, #624, #626 and #632. #370 is closed.
The ranked order is unchanged.
The notes of the earlier reconciles, back to 2026-08-24, are in the history of this file
(`git log -p TODO.md`). Two standing facts they carried: libc370 2.5.0's stdio lock skip leaves
`DEBUG=1` writes to `httpd->dbg` from module context unserialized, which is libc370#470 and needs
nothing here; and the probe for `cgistart`'s parameter-length check (#275) is not in the suite,
mvslovers/mbt#163.*

---

## The order

| | Issue | Kind | Waiting on |
|---|---|---|---|
| — | ~~#595~~ | ~~build — raise the libc370 pin to 2.30.3 or later: `__patmat()`, which matches request paths against wildcard routes~~ | **Done** — `[toolchain]` names libc370 2.30.4; wildcard routes resolve to their modules as before and static `*.html` pages keep `Cache-Control: no-store`; milestone 4.7.0 |
| — | ~~#579~~ | ~~build — require the released UFSD 2.0.0, the range still admitted the release candidate~~ | **Done** — `[dependencies]` starts at 2.0.0, `[toolchain]` names libc370 2.30.5, host and MVS tests pass against UFSD 2.0.0, the install guide names the minimum; milestone 4.7.0 |
| — | ~~#588~~ | ~~build — raise the cc370 pin to 1.6.6: `ld370` up to 1.6.5 can leave a section out of a load module with RC 0 (cc370#1052)~~ | **Done** — `[toolchain]` and the example in the User's Guide name 1.6.6; every load module of the build passes cc370's `text_check.py`; milestone 4.7.0 |
| — | ~~#555~~ | ~~install — SMP addresses `HTTPD.LINKLIB` by the DD name `LINKLIB`, which the SMP procedures use for `SYS1.LINKLIB`~~ | **Done** — SMP installs the load library through the DD name `HTPLINK`, and `[smp.predecessor]` names the old one for the upgrade (PR #574); the predecessor table goes once `delete` names no release up to 4.6.0 any more (`internals/releasing.md`); milestone 4.7.0 |
| — | ~~#511~~ | ~~install — `mbt run webroot` must write disk format 2 (UFSD 2.0 mounts nothing else)~~ | **Done** — the task in `mbt/init.lua` writes format 2, the `[tools]` pin names ufsd-utils 2.0.0 and the install guide says so (PR #513); milestone 4.7.0 |
| — | ~~#258~~ | ~~`type:research` — cleanup-only recovery WTOs flood the console~~ | **Done in this repo** — the three `abendrpt(ESTAE_CREATE, …)` calls pass `ABRPT_QUIET_TERM` (libc370 2.26.0, #712/#714); the pin moves to 2.26.0; milestone 4.5.0 |
| — | ~~#319~~ | ~~install — make the `HASPCKPT`/`HASPACE1` DDs optional (libc370 2.24.0 `jesopen()`)~~ | **Done** — the sample PROC comments the DDs out, the guides say when to uncomment; measured without the DDs on mvsMF 1.4.0-dev and accepted (PR #387); milestone 4.5.0 |
| — | #271 | `IEF722I INVALID PASSWORD` on mvsMF job submit until restart | parked, milestone 4.8.0: the network-outage path does not reproduce; a stale cached password reproduces the symptom (`test/live/submit-password.py`) but no password was changed at the reporting site, so it does not explain the incident. Waits on a new occurrence with console log and dump saved before the restart |
| — | #413 | hardening — a cached credential keeps a changed RACF password until max-age | **a decision** between re-verify, downstream-refusal marking and documentation only; milestone 4.8.0 |
| — | #322 | hygiene, explicitly not a bug — `PREALLOC`, step 1 of the closed #198 (step 2 landed as PR #305) | milestone 4.8.0; not yet ranked |
| — | #323 | `type:research` — would serialising identity-switching requests be an acceptable interim for #176 | a written recommendation, time-boxed; milestone 4.8.0 |
| — | #350 | unexplained request stalls of 25-150 s under soak load, in both `RESIDENT` modes | measured on MVS/CE (`tests/soak.py`, `tests/soak-stalls.py`): none at 1 and 3 clients, 0.2-1.4 % of requests over 5 s at 6-9 clients while the guest CPU is saturated, no link to keep-alive or to host CPU pressure; the board dropped the quiet-host run (the shared host is never quiet); the server-side trace (`TRACE=n`, `/.dsrv?target=TRACE`, `tests/soak-trace.py`; `internals/request-trace.md`) is in 4.5.0 (PR #424) and attributes each stall to a worker and a phase; the cause is not found, so there is no fix; milestone 4.8.0, not yet ranked |
| — | ~~#370~~ | ~~acceptance of `RESIDENT=YES` on TK5 Update 6~~ | **Done** — accepted on TK5 Update 6 with HTTPD 4.5.1 and mvsMF 1.4.1 under 30 minutes of load; the one request that timed out matches #350 |
| — | ~~#376~~ | ~~`samplib/httpprm0` comment says the REST API module checks nothing itself, true only for older module levels~~ | **Done** — the comment now states the behaviour per mvsMF level; milestone 4.5.0 |
| — | ~~#377~~ | ~~docs — `REGION` sizing for setups with many parallel module requests~~ | **Done** — the passage is in the Reference ("The region") and in the installation guide (PR #389, follow-up PR #402); milestone 4.5.0 |
| — | ~~#382~~ | ~~docs — ML07 HTTPD User's Guide and Reference, Read the Docs, PDFs on the release~~ | **Done** — the books landed with PR #390; what the acceptance left over is #395 and #405 |
| — | ~~#383~~ | ~~build — require ufsd 1.5.2 (libufs), libc370 stays at 2.25.1~~ | **Done** — `mbt test --mvs` stays part of the 4.5.0 release acceptance |
| — | ~~#391~~ | ~~`SET MA` / `SET MI` without a number passes NULL to `strtoul`~~ | **Done** — both commands answer `HTTPD149I` and change nothing, also for a negative number; milestone 4.5.0 |
| — | #392 | comment and declaration errors in `httpcgi.h` and `samplib/httpd` | milestone 4.8.0, not yet ranked |
| — | #393 | message catalog — texts and comments that disagree with the code | milestone 4.8.0, not yet ranked |
| — | ~~#394~~ | ~~diagnostic and display code — unchecked sizes and unescaped output~~ | **Done** — the title buffers are bounded, `/.dm` escapes its title and chunk rule, `GET /abend` is gone, URL decoding no longer cuts the path, a large `POST` to a module route is left unread for the module (PR #419, docs in the Reference); what it left over is #426 (struck below) and #431; milestone 4.5.0 |
| — | ~~#395~~ | ~~`docs/installation.md` (the package README) — statements that do not match the release~~ | **Done** — corrected against the 4.5.0 release (PR #417, follow-up PR #420); milestone 4.5.0 |
| — | ~~#399~~ | ~~`HEAD` on a static file — the 501 answer carries a chunked body on a keep-alive connection~~ | **Done** — `HEAD` now answers with the headers a `GET` would send and no body (PR #427); the live check that the connection stays usable is PR #432; milestone 4.5.0 |
| — | ~~#400~~ | ~~request handling edge cases — POST content type, form-login routes, request line without a URI~~ | **Done** — item 1: a form `POST` with a `Content-Type` parameter (`; charset=UTF-8`) is split into the `POST_` fields again, also at `/login`; host test `TSTFORM`. Items 2 to 4 are #524, milestone 4.8.0; milestone 4.6.0 |
| — | ~~#401~~ | ~~SSI — `printenv` exposes the server environment, output not escaped, long lines split~~ | **Done** — closed with PR #418; milestone 4.5.0 |
| — | ~~#421~~ | ~~SSI — the `getenv()` fallback of `echo` can print a server environment variable~~ | **Done** — `echo` reads the request variables only; another name gets the comment for an unknown variable; milestone 4.6.0 |
| — | ~~#517~~ | ~~security — a token presented from another address still gave modules the ACEE, userid and password of its owner~~ | **Done** — `httptkcr()` rejects it, so it counts as no token and the next credential source is tried; the refused lookup still refreshes the session's idle time; milestone 4.6.0 |
| — | ~~#426~~ | ~~`/.dmtt` writes trace table entries unescaped into a `text/html` page~~ | **Done** — in HTML mode (`d=0`) the five characters `< > & " '` are escaped, `d=1` stays plain text; the display modules `/.dm`, `/.dsrv` and `/.dmtt` no longer send `Access-Control-Allow-Origin`, and the text/plain answers and the `/.dsrv` pages send `X-Content-Type-Options: nosniff` (PR #428, docs in the Reference); milestone 4.5.0 |
| — | ~~#440~~ | ~~a slow reader of a large static file pins a worker and the worker later abends~~ | **Done** — the buffer shift after a partial send is fixed, and a stalled reader is given up after the 10 s no-progress budget (PR #446); milestone 4.5.0 |
| — | ~~#501~~ | ~~a static file path too long for UFS is cut at 255 characters, and the shorter name is opened~~ | **Done** — `http_open()` refuses a document root plus path of 256 characters or more, so the answer is 404; host test `TSTPATH`; milestone 4.6.0 |
| — | ~~#535~~ | ~~a query or form parameter named `STRING` replaces `QUERY_STRING` / `POST_STRING` with its value~~ | **Done** — such a parameter, in any case, gets no variable of its own, so the two hold what was received; host test `TSTQSTR`; milestone 4.7.0 |
| — | slow-reader limit | follow-up to #440 — a limit on the whole response, or a minimum rate for slow readers, covering static and chunked bodies together, with a configuration keyword | **a board decision**; no issue filed yet, the Product Owner decides whether and for which milestone |
| — | `ssi_include()` give-up | follow-up to #440 — a give-up inside a file included by SSI is lost when `ssi_include()` returns (`src/httpfile.c`, label `quit:`) | a follow-up fix; no issue filed yet, the Product Owner decides whether and for which milestone |
| — | ~~#481~~ | ~~config — every start with the shipped `HTTPPRM0` writes an `HTTPD026W` with an empty text~~ | **Done** — a record of blanks only is skipped like an empty line; the split of a record is in `src/httpprml.c` (test `TSTPRML`); milestone 4.6.0 |
| — | #176 | security, the heaviest by a wide margin | **RAKF** — see *Deferred* |

**v4.1.0 shipped on 2026-09-14**, carrying #259 and #269 (PR #267). No source
file changed since 4.0.2 — the release is the libc370 1.0.6 relink plus the
packaging change: `HTTPD.LINKLIB` without a version qualifier, `THTP410`
deleting `THTP400`, and an upgrade that needs no `UCLIN`. `main` is now
4.2.0-dev -- the libc370 2.0 port makes the next release a minor, so 4.1.1 is
never cut and `THTP411` stays unassigned -- and carries `THTP420` /
`delete = ["THTP410"]`. `THTP420` is not yet checked on any stand: LIST it on
mvsdev and drnmig3a before 4.2.0 is tagged.

**The libc370 2.0 port landed on 2026-10-01** (#272, PR #273) and ships as the
prerelease **v4.2.0-dev** (re-cut on `c81e38e` on 2026-10-11, so it carries
#288; first tagged on `e628477`). It stays a prerelease until
mvsMF, httplua and httprexx are on libc370 2.0: `httpcgi.h` in `libhttpd` now
includes 2.0 headers, and their `>=` ranges would pick up a stable release. Its
SMP package already carries `THTP420`, so an SMP install of it spends that id
on a dev build.

**#259 and #269 landed together as PR #267.**
It was parked because `lklib`, `target` and `distlib` go into the FMID's JCLIN,
so the names are a one-shot choice per functional level — changing them is a new
level, not a patch. Nothing but docs had landed since v4.0.2, so no 4.0.3 was
owed and the cut cost nothing to take now; it would only have got more expensive
once a code fix landed. `THTP400` → `THTP410`, `HTTPD.@VRM@.*` → `HTTPD.*`,
following ftpd#121 which made the same change at `TFTP110`.

**What that inverts, and why it is the interesting part rather than a rename.**
One set of names means one installation that cannot drift from its inventory.
The upgrade mechanics came out of mbt#98, bumped onto this branch: the SYSMOD
carries `DELETE(THTP400)`, so SMP deletes the old modules from the target and
copies the new ones in during the same APPLY, and module ownership transfers.
That settles what #266 described — **and it shows that versioning the datasets
never bought a clean cut in the first place**, because SMP keys ownership on
`MOD(name)` in the CDS and not on the library the element lives in (mbt#98
measured a fresh, free FMID losing to the module-name owner while installing
into an unrelated dataset, `JOB00291`).

So the guide rewrite is smaller than it first looked, and different: there is
nothing to uninstall before an upgrade, section 12 is for *removal* only, and
an upgrade from 4.1.0 onward **skips the allocation step** because the
libraries are already there holding the predecessor. What does still bind:
stopping the server is no longer optional (the APPLY rewrites the library the
running one loads from), the APPLY legitimately ends RC 04 on an upgrade
(`HMA2461`, no SMPSCDS backup for a deleted level — the ACCEPT gate is relaxed
to `(4,LT,…)` for it), and scratching `HTTPD.LINKLIB` during a *removal* takes
any other product's module copied in beside ours — `MVSMF` on mvsdev. The
webroot keeps a name of its own kind and is never scratched.

**`THTP410` is verified free, on one stand.** `LIST CDS/ACDS SYSMOD(THTP410)`
answered RC 04 `NOT FOUND` in both zones on mvsdev (FMIDCHK `JOB00288`,
2026-09-14). It was **not** run on drnmig3a, where `THTP400` and `TFTP110` both
were — run it there before the 4.1.0 tag, not before the merge. The same job
found `THTP400` `REC APP ACC` on mvsdev with all five modules, so that stand is
a live 4.0.x installation and the first real test of the `DELETE` upgrade path.
The `DELETE` upgrade, including the hop across the rename, was rehearsed end to
end on drnmig3a 2026-09-14 with throwaway ids and an isolated `TSTH` HLQ
(`T402INST JOB00038` → `T410INST JOB00040` → `OWNCHK JOB00042`). It works, and
it needs **no** UCLIN — which is the opposite of what section 12a said when it
was written from ufsd's guide rather than from a run. The old library came
through untouched, so the crossing is recoverable as well as automatic.

**That sentence used to read "nothing open is a code bug."** #263 was the one
exception since 4.0.0, the only item that changed what a client receives: a UFS
read error left `http_send_file()` with no state that noticed, so the client got
a torn body and the console blamed `HTTPD901E SPIN`. It is fixed in its PR
(`HTTPD045E`, below). No natural error vector for UFS was found: `TSTFILE`
forces the failure with a `UFSFILE` whose error flag is set, so the guard is
measured, the fault that sets the flag in production is not.

#254 stays high for the reason it always did — it costs no MVS time. #262 is
above the other research items because a suite whose top line is permanently red
stops being read at all, which costs more than the one test it hides. #250 is
above the two parked items even though it is milestoned out, and the two are not
in conflict: the milestone says it is not a 4.0.x deliverable, the rank says it
is the next thing worth doing, because it is read-only, costs minutes, and
#198's second step cannot be estimated until it is answered. #176 stays last for
the reason it always did, not because it is small.

**Three of the ten came out of the 4.0.2 work, and none of them is a
regression.** #263 has behaved this way since 4.0.0; #262 reproduces on
unmodified `main`; #264 is the write side of the libc370 change #260 fixed the
read side of. They are visible now because the relink made that whole class of
failure worth looking at, not because the relink caused them.

**#265 and #264 are one pass through the write side, which is why they rank
together.** libc370#149 shipped in v1.0.6, so #264 is not blocked upstream any
more; the `[toolchain]` pin is bumped and the tree rebuilds clean, so what is
left of #265 is the audit. Appended at the tail rather than ranked against the
existing five — #264 is `priority:low`. See #265.

**#266 is done, by a mix of tooling and documentation.** Items 1 and 2 were
answered by #269 rather than by prose: `++VER DELETE` removes the
element-ownership wall, so there is no "run the UCLIN first" step left to get
wrong. Item 3 — the `IEHLIST LISTPDS` at the end of the install — landed in
`58e4ad4`, copied from ftpd and ufsd, who both had it. Ready to close.

**#265 is answered too.** The write-path audit found nine unchecked stdio write
sites — the seven `dbg*.c` writers and the two streams `cgistart.c` installs as
a module's `stdout`/`stderr` — and **none of them on the request path**.
`http_send()` goes to `send()` on the socket, never through a `FILE*`, so
libc370's fail-fast cannot reach an HTTP response. What is left is diagnostic
output only, which is #264.

**#264 is decided and done for the seven `dbg*.c` writers:** the first failed
write to `DD:HTTPDBG` issues `HTTPD039W` once and switches tracing off, the
server runs on (`dbgfail()`, tested by `TSTDBG`). The return codes of the
writers stay `0` — the board chose "report and stop", not "make `rc` honest".
What is **not** covered is the other two of the nine sites, the `stdout`/`stderr`
streams `cgistart.c` gives a module (`DD:HTTPDOUT`/`DD:HTTPDERR`): they are a
module's own output, not the trace, and were outside #264's done-when.

### Right after the tag — mbt 3 does it now, except for a patch

**The FMID follows the version.** Under mbt 2 `make release` bumped `VERSION`
and stopped, so the tree came out of v4.1.0 at `4.1.1-dev` still carrying
`fmid = "THTP410"`, the id that release had just spent (ftpd sat in exactly
that state an hour after releasing 1.1.0). Since #286 `[smp] prefix = "THTP"`
derives fmid and delete from `[project] version`, so a minor needs nothing.
A patch release still does: 4.2.1 needs an explicit `fmid = "THTP421"` with
`delete = ["THTP420"]`, LISTed free on the stands first; mbt refuses to spend
the minor's id twice. `mbt.toml` carries that at the `prefix` line.

### Before the tag

Both gates are closed — kept here because the reasoning is what the runs
corrected, and because the second one is the evidence behind section 12a:

1. ~~`THTP410` free on both stands.~~ **Done 2026-09-14** — mvsdev `FMIDCHK
   JOB00288` and drnmig3a `FMIDCHK JOB00034`, each RC 04 `NOT FOUND` in both
   zones. `THTP400` is free on drnmig3a too, so no httpd is installed there.
   Name both stands whenever this is recorded: a check that quietly covers one
   where the previous release covered two reads as equally thorough.
2. ~~**The 4.0.x → 4.1.0 upgrade, run for real.**~~ **Done 2026-09-14** on
   drnmig3a — see below. Both gates are closed; the tag is not blocked.

   *(original note, kept because the reasoning is what the run corrected)* Section 12a of the installation
   guide is written from ufsd's measurement of the same crossing, not from one
   of ours. drnmig3a is the right stand for it *because* it is clean: install
   4.0.2 there first, then upgrade across the rename, and mvsdev's live server
   is never at risk.

   **This test is the documented exception to "throwaway module names".** Root
   `CLAUDE.md` requires them so a test install measures its own subject rather
   than the element-ownership wall — but here the wall *is* the subject:
   `THTP400` has to genuinely own `MOD(HTTPD)` for the crossing to mean
   anything. So real module names, real dataset names, and a throwaway id on
   the 4.1.0 side only.

   Worth running **both ways**: what ufsd settled is that the UCLIN-first path
   works, not what happens without it. Whether skipping it fails loud, fails
   silent, or quietly succeeds decides whether 12a's step 2 is a hard
   requirement or belt-and-braces, and nothing on record answers it.

   **Answered: it quietly succeeds, so the step is gone.** The no-UCLIN run was
   the first one tried and it worked, which made the UCLIN-first variant moot
   — nobody should now be told to take it. It was therefore not run, and that
   is the one thing this rehearsal leaves untested. It still matters to
   `mvslovers/ufsd`, whose 1.3.0 guide ships that instruction: worth telling
   them the step is unnecessary, and worth someone checking that following it
   anyway is at least harmless, since the SYSMOD's `DELETE` would then name an
   id that no longer exists.

**The return-code work is finished.** #226 and #245 between them settled every
exit that could end a refused start `CC 0000`; nothing in that thread is open,
and the Reference appendix "Messages", section *A Start That Ends*, is where the resulting contract is
written down.

**v4.0.2 shipped on 2026-09-05:** the libc370 1.0.4 relink (#260/PR #261), plus
the `<vrm>` correction to the shipped installation guide. `THTP400` again — an
FMID names a functional level and 4.0.2 is a patch — so an upgrade runs the
`UCLIN` step of section 12 and stops there. The libraries move where the FMID
does not: 4.0.1 installed `HTTPD.V4R0M1.*`, 4.0.2 installs `HTTPD.V4R0M2.*`, and
saying "V4R0M0 for 4.0.x" is what scratched the wrong generation in ftpd. That
sentence was in httpd's guide too, which ships in the archive *as* `README.md`,
so the 4.0.1 package named datasets its own install job never created.

**4.0.0 shipped on 2026-08-24 and was withdrawn on 2026-08-25; v4.0.1 replaced
it.** The release work was never in the tracker — it is in
[`smp-todo.md`](smp-todo.md) — and it was done: `THTP400` free in the CDS *and*
the ACDS on both stands (O1), the full install rehearsed under the throwaway
FMID `TTST400` and cleaned back off with UCLIN, every step CC 0000 (O2), the
document root shipping as a UFS image (O3, #252). What is left there is O4, a
convenience sample nobody is blocked on; `SHA256SUMS` now covers every release
asset (#462, #499).

What none of that rehearsal caught is #256: it verified that the install
*works*, never that the procedure it installs still allocates what the CGI it
routes to opens. Worth adding to `smp-todo.md` before the next cut — a rehearsal
that ends at "the job ran CC 0000" cannot see this class of defect.

**The FMID did not move**, then or since. No source changed between 4.0.0 and
4.0.1, so there was no functional level to cut; 4.0.2 changed source but is still
a patch, and `THTP400` names all of 4.0.x either way. A system that
installed 4.0.0 needs nothing from SMP — the corrected member is in the sample
library, which is not an SMP element. It needs the two DD statements added to
its PROCLIB member, and specifically *not* the new member copied over: that
one's STEPLIB names `HTTPD.V4R0M1.LINKLIB`, which does not exist there.

Both release bodies are preserved under
[`docs/release-notes/`](release-notes/) — GitHub is not a source of record for
a body that gets deleted with its release, or regenerated by a tag re-push.
The `v4.0.0` **tag** was kept; only the release was removed.

---

### ~~1 · #263 — a UFS read error is served as a truncated body~~

Fixed in its PR. Both read sites in `httpfile.c` (the bulk reader and the SSI
line reader, which is what every `.html` goes through) ask `ufs_ferror()`, and
an error ends the response on that pass: unsent bytes dropped, chunk framing
off so no `0\r\n\r\n` follows, keep-alive off, `HTTPD045E` on the console. What
stays true: the status line is always out before the first read, so a client
sees a torn 200, never a 500 — the only honest signal left is a body that stops
short. An error in an `<!--#include -->`d file ends the including response too.
`HTTPD045E` names the included file when the error is inside an include, is
written at most once a minute (the rest are counted into `s SUPPRESSED`), and a
second include after a failed one is not opened (#346). Not done, deliberately:
reading the first block before the status line so that an error there could
still be answered with a 500 — that is new behaviour for clients and needs a
product decision.

### ~~2 · #254 — six Parmlib keywords the parser accepts are undocumented~~

Closed with PR #329: `docs/configuration.md` documents the six keywords.

Ranked above #250 only because it costs no MVS time. `httpprm.c` is the
authority for what the parser accepts; the Reference chapter "The HTTPPRM Keywords" is what an
operator reads, and the two disagree by six keywords.

### ~~3 · #262 — TSTSP keeps the whole suite red~~

Closed without a change in httpd: the cause was in libc370 (libc370#432), and
`mbt test --mvs` runs green with libc370 2.25.1 in the sysroot.

490 assertions pass and `mbt test --mvs` (then `make test-mvs`) still reports `2 step(s) FAILED`, because
TSTSP's step ends `ABEND SA03` — the step task ending with a subtask still
active. Ranked here, above the other research items, for what it costs rather
than what it is: a suite whose top line is always red trains everyone to stop
reading it, and then the next real failure is invisible too.

It is not a product defect and not a 4.0.2 regression — it reproduces on
unmodified `main` (JOB03098). The mechanism is specific: the test does wait, with
`cthread_wait(&task->termecb)` before `cthread_delete(&task)`, and libc370 still
answers "TCB has not ended, task and stack retained". So the termination ECB is
posted before the subtask terminates, which is a libc370 question and not a
`test/mvs/tstsp.c` one.

Two things it should settle. Why httpd's own worker pool is unaffected — `P
HTTPD` tears cthreads down cleanly, measured twice on 2026-09-05 — because that
difference probably *is* the answer. And whether 1.0.4 introduced it, which is
undetermined: the sysroot was already 1.0.4 before the relink work began, so
1.0.3 was never measured. That test needs a sysroot rebuilt from a libc370 v1.0.3
checkout, which is why it has not been run.

### ~~4 · #198 step 2, with #300 — hold the modules resident~~

Landed as PR #305 on 2026-10-19 and closed #300: `RESIDENT=YES` (the default)
LOADs each `MOD=` module at startup and holds it, so no request fetches it any
more. Verified in TK5 containers at key 8 and key 0 (#198). What stays open
from it: **m38r gets `RESIDENT=NO`** in its member while mvsmf#425 is watched
there, and libc370#553 for naming the code in HTTPD908E (completion code only:
LINK's error exit has no reason code, #250). Ranks 5 and 6 keep their numbers
until the next re-rank.

### ~~5 · #258 — thirteen console lines that tell the operator nothing~~

**Done.** libc370 2.26.0 added `ABRPT_QUIET_TERM` to `abendrpt()` (#712) and
made `try()` and `__linkds()` quiet on their own (#714). The three
`abendrpt(ESTAE_CREATE, DUMP_DEFAULT | ABRPT_QUIET_TERM)` calls in `httpd.c`
set it, and `mbt.toml` pins libc370 `2.26.0` (a pin below that does not build,
the flag is not declared). Measured on MVS/CE with eight partly read requests in
flight and `C HTTPD`: 17 libc370 lines with 2.25.1, 9 with 2.26.0 and no flag,
none with the flag. Not measured: an mvsMF-nested load, an S878 memterm.

---

## Deferred — milestone 4.1.0

### #198 — Pre-allocate lazy first-use storage at startup

*hygiene, explicitly not a bug*

The recurring planter died with libc370#115/#119. What remains is that one-time
lazy initialization lands mid-region during traffic: worker-pool growth (64 K
stack per new worker) and each module's first LINK.

**Deferred to 4.1.0 on 2026-08-23** — not because it is risky. Step 1 behind a
`PREALLOC` keyword defaulting off is a parser line and a `cthread_worker_add()`
loop; the code would not even run in the shipping default. It is deferred
because it fixes nothing anyone reports, and pre-release attention is the scarce
resource. This file already said "whenever the region map is being looked at
anyway", so the milestone only records what was already true.

Two things the scoping turned up that the issue text does not have:

- Step 1 wants `PREALLOC`, **not** a changed default. MAXTASK at startup is
  576 K of worker stacks against 192 K — free for a server that sees
  concurrency, since the pool never shrinks back, but 384 K permanently spent on
  a server that never does.
- Step 2 as written cannot use the existing path: `__linkds()` would *run* the
  module with no request. `__load()` (libc370 `clibos.h:202`) is the primitive
  that loads without executing. #250 answered what it was gated on, and step 2
  landed as PR #305 (2026-10-19); only step 1 is left here.

---

## Deferred — blocked on RAKF

Maintainer decision, 2026-08-23: anything needing a change in `MVS-sysgen/RAKF`
is flagged `blocked:rakf` and deferred. RAKF is in another organisation, and #5,
#6 and #8 have been open and uncommented since 2026-08-06 / 08-17. These items
stay open and stay ranked out — not closed, not forgotten, and not waited on.

### #176 — Modules must stop switching ambient identity

*security · `blocked:rakf`*

ASXBSENV is address-space-wide and 3.8j has no per-task ACEE. The measured
fail-open chain is **not restated here** — `internals/identity-redesign.md` §1.5 owns
it, with the source citations (`credfree.c:33`, `raclgout.c:68-74`,
`ICHSFR00.hlasm:116`) and the cross-project picture this file cannot hold.

The **per-task ACEE** (`MVS-sysgen/RAKF#5`) is the preferred resolution and is
what the deferral parks: it fixes the class rather than routing around it, and
it is a two-project agreement on a TCB word, not a RAKF feature toggle.

**Two parts are ours and are not deferred with it:**

- **The fallback needs no RAKF.** *Remove the switch entirely* — modules never
  set an ACEE, opens run under the server identity — is all in our own code. The
  deferral promotes it from second choice to the only schedulable resolution, so
  it wants evaluating on its merits. Its cost: every open then runs under the
  resting identity, which makes the startup logon load-bearing rather than
  defence-in-depth. httpd has had one since #177 and ftpd since before
  `mvslovers/ftpd#97` (hardcoded literals; that issue is now about configuring
  them). ufsd has none and is staying that way: `mvslovers/ufsd#65` closed
  *not planned* on 2026-08-23, because nothing untrusted can steer an OPEN in
  that address space (`internals/identity-redesign.md` §3.2). The cost of the
  fallback therefore lands on httpd and ftpd, not there. ftpd#97 is unblocked.
- **The §1.5 verification** is unblocked but not free. Before booking a run:
  link 1 of the chain is a *denied* access abending, and `mvslovers/mvsmf#228`
  is exactly the change that stops data set denials from reaching the S913 — the
  obvious provocation path was removed by the fix that shrank the exposure.
  Create (`mvslovers/mvsmf#329`) does not substitute: `__dsalcf()` returns an rc,
  it does not abend. Another abending path has to stand in, or the run observes
  nothing.

Note that `mvslovers/mvsmf#345` is **not** evidence for this issue and is not
blocked by it: JES spool has no RAKF gate on 3.8j at all, so no ACEE — ambient or
explicit — decides anything there. `mvslovers/mvsmf#329` *is* this bug's shape.

---

## Recently landed

Pointers only. The reasoning lives in the closing comments, which is where this
project already writes it down properly.

- **#373** — the follow-ups to #367 (PR #378, merged; on `main` only, so it
  ships with 4.5.0, not in v4.4.0): the token path (`src/httptkcr.c`) refuses a
  `CRED_FLAG_STALE` entry, so a token that resolves a refused cache entry stops
  working at once and not when the grace period ends; `include/httpcgi.h` and
  `docs/server-modules.md` say a module tests `http_new_session()` with `!= 0` or
  `< 0`, never `== -1`; the RACF failure line is `HTTPD009W`.
- **#367** — `http_new_session()` says why it failed; a cached password RACF
  refused is dropped (PR #368, merged; on `main` only, so it ships with 4.5.0):
  `-1` none, `-2` refused, `-3` busy, `-4`
  no storage; only RACINIT rc 4/8/12/28 count as a refusal (others
  are `-4`); the refused source is marked stale, not freed, never served by
  `cred_login()` (it asks RACF afresh) and freed after a 10 minute grace by
  `cred_login()` or the reaper. An interface change for HTTPX consumers; needs
  the Security Reviewer.
  Full suite 838/838 on an MVS/CE container.
- **#307** — a module abend on the 2nd+ request of a keep-alive connection
  gets its 503 again (PR #317): `httprese()` never cleared `httpc->resp`, so
  `httppcgi()` skipped the status line and sent a bare body (curl 000).
  TSTRESE red/green and a side-by-side server run on an MVS/CE container.
  Same day: libc370 pin 2.23.0 (libc370#640, `try()` frees the SDWA of
  every abend it recovers).
- **#315** — `main()` no longer reads `crt->crtopts` (PR #316): libc370#113
  removes the field, which was never assigned, so `unauth_setup()` always
  ran; it now runs unconditionally. Not `__isauth()` (libc370#122).
- **#312** — `.sonarcloud.properties` (PR #314): SonarCloud analyses for
  `powerpc-unknown-eabi` like brexx370, so `(unsigned)ptr` is no longer
  c:S1767. Takes effect from the first analysis of `main`.
- **#311** — `HTTPD063E` (PR #313): a worker whose `try()` cannot set up
  its ESTAE no longer reports `HTTPD062E ABEND`; -1 from libc370 2.23.0 on
  (libc370#476).
- **#309** — every `wtof()`/`wtodumpf()` argument matches its format (PR #310):
  libc370#654 declares `format(printf)` on them, and the build would have
  failed under `-Werror`. Pointers cast `(unsigned)`, `__64` passed as `.u64`
  (identical code, no output change), one missing `%` in `credtest.c`.
- **#303** — the MIME lookup holds against either `bsearch()` order (PR #306):
  the key is an `HTTPM`, so libc370#388's C99 order no longer reads the
  extension as a table entry (S0C4 in `HTTPCMP` before). TSTMIME red/green on an
  MVS/CE container. Same PR: release builds pin libc370 2.20.0, whose #601 gives
  a cancelled server's port back at once. PR #308 then pinned 2.21.0, the
  release with libc370#388, and the pin then followed to 2.22.0.
- **#288** — every explicit login gets a credential of its own (PR #289):
  `cred_session()` and the export `http_new_session()` at vector `0x144`, used
  by the form login and by mvsMF's authenticate POST (mvslovers/mvsmf#399).
  Before it, two clients logging on with the same userid and password from one
  address shared one token, and one logout ended both. At most 16 sessions per
  client; the oldest is ended only after a minute idle, else the login is
  refused. TSTSESS 90/0 on mvsdev. Not covered: the Basic cache CRED is still
  shared, and its token still goes out as a cookie on Basic responses
  (mvslovers/mvsmf#324).
- **#290** — nothing compressed `HTTPD.DEV.LINKLIB` (PR #291): every deploy
  leaves the replaced member's space dead. httpd now takes the mbt-stc plugin,
  so `mbt run restart -- HTTPD` compresses before the restart. Not yet run on
  MVS: the first restart through it is the measurement (library usage before
  and after; it stood at 85% on 2026-10-11).
- **#256** — the STC procedure stopped allocating what its modules open
  (PR #257, shipped in v4.0.1). `HASPCKPT`/`HASPACE1` went out with `HTTPJES2`
  because nothing in `httpd/src/` opened them. True, and the wrong question: a
  CGI is dispatched by the LINK SVC *into HTTPD's task*, so it opens every
  ddname against the STC's allocations, and mvsMF's jobs API opens both through
  libc370's `jesopen()`. 4.0.0 shipped a procedure that broke the API its own
  default configuration routes to.
  Three things worth keeping out of the issue thread. **`migration.md` was the
  more severe half** — a missing DD breaks a *new* install; that file told a
  *working* 3.3.x system to delete one it needs. **The failure is not uniform**:
  job list and spool read answer 500, but `find_job_by_name_and_id()` returns
  NULL for an unreachable JES2 exactly as for an absent job, so single-job
  lookup answers `404 job not found` for a job that exists — reported as
  `mvslovers/mvsmf#357`, and the reason the console pair is the signal, not the
  status. **The class was checked, not just the instance**: re-running the
  removal audit for `stck2tv`, `httpds_`, `HTTPJES2` and `HTTPDSL` across mvsmf,
  httplua and httprexx found nothing, so this was the one case. The rule is in
  `CLAUDE.md` now.
- **#250(a)** — module dispatch documented five ways, four of them wrong
  (PR #251). Corrected before 4.0.0, because `configuration.md` and
  `development.md` are what users read and they described an architecture the
  server does not have — a startup `__load()` and a `~10µs` direct call, against
  a LINK SVC on every dispatch that P7 costs at ~50 ms. The HTTPX half was right
  and stayed. #250 remains open for the measurement.
- **#237** — `httpclos()` DEQed the lock `process_clients()` was holding
  (PR #249). Capture the `lock()` rc, unlock only on 0 — the form the rest of
  the server already uses. What the audit added over the issue: the conditional
  `unlock()` sits *before* the cleanup block, so in the rc-8 path that block now
  runs under the caller's lock, and nothing reachable from it re-ENQs `httpd`
  (the resource name comes from the address alone, libc370 `@@lk.c`).
  `process_clients()` is the only rc-8 caller — `terminate()` and both
  accept-path calls hold no lock. The duplicate `http_process_clients()` is
  confirmed and gone; it was a second state-machine pump per pass in the
  no-worker fallback, unobservable there because `mgr` NULL leaves `select()`
  non-blocking and the loop spinning.
- **#245** — `HTTPD090E` ended the step `CC 0000` (PR #248). The last `main()`
  exit #226 did not reach; `rc = 8` before the `goto quit`, `initialize()`'s
  refusal code rather than a second one. Not measured and not measurable — the
  path needs `__gtcom()` to fail, which the spare-port method cannot provoke and
  a host test cannot reach. In `docs/messages.md` it is deliberately *not* filed
  under the refused-start sequence: it jumps to `quit:`, not `cleanup:`, so
  `HTTPD098I`/`HTTPD416I`/`HTTPD099I` never follow it. Same `CC 0008`, different
  shape.
- **#243** — a misspelled `AUTH=` value published the route (PR #247). Decided
  as *refuse the start*, the option #105's own reasoning argues for: `pol->failed`
  refuses the route before it is registered, and the `HTTPD419E`/`HTTPD420E`
  chain that already existed ends the start — with a `RES=` on the line or
  without, which was the asymmetry. Measured both ways on a spare port beside
  the STC. `HTTPD411W` retired in favour of `HTTPD411E`; the id is not reused.
- **#242** — the dead listener guard on that same path (PR #246). `do_bind()`
  is the only writer that stores a socket in `httpd->listen`, and it does so as
  its last act before `return 0`.
- **#233** — `HTTPD400E` retired (PR #244). It named the configuration on four
  of the five paths that reached it, where the fault was the port or the stack.
  Nothing replaced it; the `CC 0008` fact it used to carry now sits in
  `docs/messages.md` under *A refused start*, next to the healthy start and stop.
  Both refusal branches measured on mvsdev — `HTTPD037E` and `HTTPD420E`, each
  ending `CC 0008` with no summary line. Spawned #242, #243 and #245.
- **#235** — `build_fd_set()` reads `httpd->httpc[]` without the lock (PR #236).
  Settled by reading rather than locking; spawned #237. The open question it
  deliberately did not settle — whether a server with no worker pool should
  start at all — is deferred to #226.
- **#229** — the array contract, written down instead of hedged against
  (PR #234). Note: bare `#229` means httpd's here; `mvslovers/mvsmf#229` is the
  data set enumeration decision, and both get cited in the same conversations.
- **#137** — `RES=` startup warning (PR #219). Fail-open stays, deliberately;
  `res_probe()` writes `HTTPD425W` for a resource no profile covers.
- **#105** — the auth model cleanup, as #222 (global `LOGIN` bitmask retired,
  `AUTH=DEFAULT` gone) and #227 (`HTTPCGI` → `HTTPROUTE`).

## Cross-repo

This file is httpd-only, and the identity work is not. `internals/identity-redesign.md`
owns that story across httpd, mvsMF, ftpd, ufsd and RAKF. Do not rank those here;
update the status line there.

Unblocked and outside this repo: `mvslovers/ftpd#97` (now the last Phase 1
item), `mvslovers/mvsmf#329`, `mvslovers/mvsmf#345`.
Also `blocked:rakf`: `mvslovers/ftpd#64`.

Filed out of #256 on 2026-08-25, neither blocking 4.0.1:
`mvslovers/mvsmf#357` states the DD requirement where a mvsMF installer will
look for it — httpd documents it from one side of the boundary, nothing
documented it from the other. `mvslovers/libc370#142` is the fix that removes
the class: `jesopen()` should dynalloc the checkpoint and spool the way
`jesiropn()` already dynallocs the INTRDR, which also gets the site-specific
`VOL=SER` out of every procedure in the ecosystem.

#258 is filed here because httpd is where the noise was seen and where the pool
size that multiplies it is configured, but both message sites are libc370's and
every consumer shares them — ftpd, mvsmf, ufsd, rexx370, httplua, httprexx. It
closes on an implementing issue in libc370, which should be settled together with
`mvslovers/libc370#17` (consolidate the two `try()` wrappers): same file, and the
`@@@try.c` message is the half with no cheap option channel.

Closed *not planned* on 2026-08-23: `mvslovers/ufsd#65` — reasoning in its
closing comment and in `internals/identity-redesign.md` §3.2. The per-client
permission question that replaces it is `mvslovers/ufsd#67`.
