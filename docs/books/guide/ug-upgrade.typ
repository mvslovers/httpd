#import "../bookmaster/bookmaster.typ": *

= Upgrading HTTPD <ug-upgrade>

#idx("upgrade")
This chapter moves a system that runs HTTPD 4.7.0 or 4.6.0 to HTTPD 4.7.1. From
4.7.0 only HTTPD changes (@ug-upgrade-471). From 4.6.0 the upgrade of HTTPD
comes together with an upgrade of UFSD: HTTPD 4.7 works with UFSD 2.0 only
(@ug-install-ufsd). The 4.6.0 system goes to 4.7.1 directly, without 4.7.0 in
between. A system at an older release goes to 4.6.0
first (@ug-upgrade-hops). A system that still runs HTTPD 3.x has a section of
its own (@ug-upgrade-3x). A system without HTTPD needs @ug-install, and so does
TK5 Update 6, whose HTTPD SMP does not know (@ug-install-tk5u6). A system that
should lose HTTPD needs @ug-remove.

The upgrade of HTTPD is the same two jobs as in @ug-install, with a different
effect: the install job, which ends after the APPLY, and the accept job, which
you submit when you have tried the new level. Each release names its
predecessor in the SYSMOD. When SMP applies the
new release, it deletes the load modules of the old one from
#cmd("HTTPD.LINKLIB") and copies the new ones in. This is what an upgrade does:

- It replaces the five load modules in place. The names of the data sets
  carry no version, so the #cmd("STEPLIB") of the procedure and the APF entry
  stay as they are.
- It does not run the allocation job. The libraries exist already.
- It has two jobs. The install job receives and applies the new level and
  deletes the load modules of the old one from #cmd("HTTPD.LINKLIB"). The
  accept job does the same in #cmd("HTTPD.AHTTPLOD"), and it records the new
  level as accepted (@ug-upgrade-accept).
- It does not touch the document root disk. UFSD 2.0 does not mount the disk
  that HTTPD 4.6.0 served: from 4.6.0 you convert it, as a step of the upgrade of UFSD
  (@ug-upgrade-ufsd).
- It does not touch your procedure, your Parmlib member or your RAKF
  definitions. SMP never writes to #cmd("PARMLIB") or to a procedure library.
  What changed for your own files is yours to compare and to carry over
  (@ug-upgrade-review).
- It leaves no way back through SMP. The old FMID is deleted, and SMP cannot
  restore the old modules. After the install job, #cmd("RESTORE") of the new
  level is refused already (#cmd("HMA2452"), @ug-remove-applied), and after the
  accept job nothing in SMP takes the new level out.

From 4.6.0, do the tasks in this order:

#tab(caption: [The tasks of the upgrade from 4.6.0])[
  #table(columns: (0.5in, 1fr),
    [Task], [What you do],
    [1], [Check the level and the server modules, and keep what the upgrade
      replaces (@ug-upgrade-before).],
    [2], [Send the XMIT files (@ug-upgrade-upload).],
    [3], [Stop HTTPD and UFSD (@ug-upgrade-stop).],
    [4], [Upgrade UFSD to 2.0 and convert the document root disk
      (@ug-upgrade-ufsd).],
    [5], [Run the install job (@ug-upgrade-job, @ug-upgrade-result).],
    [6], [Start UFSD and then HTTPD, and verify (@ug-upgrade-verify).],
    [7], [Run the accept job (@ug-upgrade-accept).],
  )
]

No session in this chapter was captured with 4.7.1. The captures in this chapter,
except the start in @ug-upgrade-verify, come from
one upgrade from 4.6.0 to 4.7.0 on a throwaway TK5 Update 6 container on
2026-12-26. HTTPD 4.6.0 had been installed
there by SMP from its published package. UFSD had been upgraded to
2.0.0-rc1, the release candidate, because 2.0.0 was not published yet. Every
step of the install job of HTTPD ended with return code 0000 except the APPLY,
which ended with return code 0004 and
#cmd("HMA2461 SYSMOD THTP460 NOT FOUND ON SMPSCDS LIBRARY"). Every step of the
accept job ended with 0000, except #cmd("NOTAPPL"), which did not run.

The package of 4.7.0 was a test build of the source by mbt 3.2.0 on a
workstation, with only the version set to 4.7.0 (FMID #cmd("THTP470") deleting
#cmd("THTP460")). It is not the package that the CI builds for the release,
because that one did not exist yet. The build stamp in the start-up banner is
not the one of the published package (@ug-upgrade-verify). The file names in
your package carry the number of your release.

The start comes from a later upgrade of the same kind, with a later build of the
4.7.0 source and with UFSD 2.0.0.

== Release by Release <ug-upgrade-hops>

#idx("FMID")
#idx("THTP470")
#idx("THTP471")
Go from release to release. Do not skip one that the next release does not
delete. The reason is in the way SMP
decides who owns a module.

The FMID of a release is #cmd("THTP") and the three digits of its version.
For a minor release, the package build derives the FMID and the predecessor
from the version number. A patch release has no derived id, so the project file
of 4.5.1 named both: #cmd("THTP451"), deleting #cmd("THTP450"). The project file
of 4.6.0 named the two ids that it deletes, #cmd("THTP451") and
#cmd("THTP450"), because the derived value would name #cmd("THTP450") only. The
derived value is right for 4.7.0: it deletes #cmd("THTP460"). The project file
of 4.7.1 names #cmd("THTP471"), deleting #cmd("THTP470") and #cmd("THTP460"). A
release deletes only what its SYSMOD names.

#tab(caption: [Releases, FMIDs and what each one deletes])[
  #table(columns: (1in, 1.2in, 1fr),
    [Release], [FMID], [Deletes],
    [4.1.0], [#cmd("THTP410")], [#cmd("THTP400")],
    [4.2.0], [#cmd("THTP420")], [#cmd("THTP410")],
    [4.3.0], [#cmd("THTP430")], [#cmd("THTP420")],
    [4.4.0], [#cmd("THTP440")], [#cmd("THTP430")],
    [4.5.0], [#cmd("THTP450")], [#cmd("THTP440")],
    [4.5.1], [#cmd("THTP451")], [#cmd("THTP450")],
    [4.6.0], [#cmd("THTP460")], [#cmd("THTP451") and #cmd("THTP450")],
    [4.7.0], [#cmd("THTP470")], [#cmd("THTP460")],
    [4.7.1], [#cmd("THTP471")], [#cmd("THTP470") and #cmd("THTP460")],
  )
]

SMP keys the ownership of a module on its name. The SYSMOD of 4.7.1 can take
over #cmd("HTTPD") from #cmd("THTP470") or #cmd("THTP460") because it deletes
both. It cannot take it over from #cmd("THTP451") or from an older FMID. If the
system is at 4.5.1 and you install 4.7.1, the SYSMOD does not own the module, and the install
copies nothing. This rule is SMP's and holds for every pair of releases. It was
run for 4.4.0 and 4.5.1 on a TK5 system: every step of the install job of 4.5.1
ended with return code 0000, the #cmd("APPLY") had no #cmd("HMA2380") line, and
the banner of the started server still showed 4.4.0. The library kept the
modules of 4.4.0.

A skipped release has a sign in the output. The #cmd("APPLY") step has no
#cmd("HMA2240") lines (a deleted load module) and no #cmd("HMA2380") lines (a
copied load module). A good upgrade has five of each. Look for them in every
upgrade (@ug-upgrade-result). The lines #cmd("NOT SEL") are no sign: a good
upgrade has them too.

Each id is spent once. The inventory of the skipped install is not a state you
can repeat. This book does not show a measured repair for it. Check the level
first (@ug-upgrade-before), so that the case does not arise.

The accepted copy has its own zone, the ACDS, and the accept job deletes there
on its own. An upgrade is complete when both jobs have run and both zones have
moved (@ug-upgrade-accept). The accept job asks SMP only whether the new SYSMOD
is applied, so it does not notice a skipped release either: look for the
#cmd("HMA2240") and #cmd("HMA2380") lines before you submit it. Accept each
release before you install the next. A hop over a release that is applied and
not accepted was not run for this book.

*From an older release.* First bring the system to 4.6.0, with the packages of
the releases and with UFSD 1.5.x: HTTPD 4.6.0 and earlier do not work with
UFSD 2.0. A system at 4.5.0 or 4.5.1 installs the package of 4.6.0, and a
system at 4.4.0 the package of 4.5.0 first. A system at 4.0.x needs the
packages of 4.1.0, 4.2.0, 4.3.0, 4.4.0, 4.5.0 and 4.6.0. The hop from 4.0.x to
4.1.0 is different from the others, and @ug-upgrade-40x describes it. Then go
on with this chapter, as from 4.6.0.

== Before You Start <ug-upgrade-before>

#idx("level")
Goal: you know the present level, you know that your server modules can go
along, you have the packages you need, and you have kept what the upgrade
replaces.

*The server modules.*
#idx("HTTPLUA")#idx("HTTPREXX")
This check is for an upgrade from 4.6.0. From 4.7.0 your server modules stay as
they are. HTTPLUA and HTTPREXX, the server modules for Lua and REXX, read
their scripts through the session that HTTPD gives them. Under HTTPD 4.7 they
need a build for UFSD 2.0. They are not part of the HTTPD package, so the upgrade does not
replace them. If you use HTTPLUA, have its build for UFSD 2.0 ready before you
stop the servers, and replace HTTPLUA together with HTTPD. That build comes
with HTTPLUA 1.0.0. No published level of HTTPREXX runs under HTTPD 4.7: the
pre-release 1.0.0-dev is built for UFSD 1.x. If you use HTTPREXX, do not start
the upgrade: stay on HTTPD 4.6.0 with UFSD 1.5.x until HTTPREXX 1.0.0 is out.
Some of your Lua scripts may need a change for HTTPLUA 1.0.0 (@ug-upgrade-lua).

*The downloads.* Check the files that you downloaded
(@ug-install-download).

*The present level.* Ask SMP for the level of the load module #cmd("HTTPD")
and for the two SYSMODs. The job is the procedure #cmd("SMPAPP") with these
control statements. Name the FMID of your present level and the FMID of the
release you install:

#screen(```
//LISTCDS  EXEC SMPAPP
//SMPCNTL  DD  *
 RESETRC .
 LIST CDS SYSMOD(THTP460) .
 LIST CDS LMOD(HTTPD) .
 LIST CDS SYSMOD(THTP470) .
/*
```)

The output of this job, on the system before the upgrade:

#screen(raw(read("../ex/ug-upgrade/before-smp-list.txt")))

Read three facts. The line #cmd("LASTUPD = THTP460") under the load module
#cmd("HTTPD") is the present level: the module in the library comes from that
FMID. That does not hold after an install that skipped a release: the line then
names the new FMID although no module was copied, and the release in the message
#cmd("HTTPD000I") of the last start is the present level. The SYSMOD
#cmd("THTP460") has the status #cmd("REC  APP  ACC") and the line
#cmd("DELETE VER(001) = THTP451   THTP450"), the ids that it deletes. And
the new SYSMOD #cmd("THTP470") is not known: the answer is the list of selected
entries that were not found or not eligible, and the step ends with return
code 04. That is the answer you want before the upgrade.

If #cmd("LASTUPD") does not name an FMID that the release you are about to
install deletes (@ug-upgrade-hops), install the missing releases first.

*The library members.* The library before the upgrade, listed with the
utility IEHLIST. The list is the reference for the comparison after the
upgrade:

#screen(raw(read("../ex/ug-upgrade/before-linklib-list.txt")))

The five members are the five load modules of the package. The column
#cmd("TTRC") is the place of the member in the library.

*Copies.* The install job scratches #cmd("HTTPD.SAMPLIB") and receives it
again (@ug-upgrade-job). If you edited a member there, copy the member out
before you submit the job. Your procedure and your Parmlib member belong in
#cmd("PROCLIB") and #cmd("PARMLIB"), where SMP does not look.

A way back is yours to build, outside SMP. Copy #cmd("HTTPD.LINKLIB") to a data
set of another name before the upgrade, with the utility you prefer. In an
emergency a #cmd("STEPLIB") that names the copy starts the old modules. The
copy needs an APF entry of its own for that. A copy of 4.7.0 runs with the
UFSD 2.0 that is there. The modules of 4.6.0 work with a UFSD 1.5.x only, so
the way back to 4.6.0 needs the way back of UFSD as well (see "Going Back" in
the _UFSD User's Guide_). This book shows no session of either way back.

*The STEPLIB.* Look at the #cmd("STEPLIB") of your procedure. If it names a
development library before #cmd("HTTPD.LINKLIB"), that library wins, and the
server keeps running the module of the development build after the upgrade.
The system takes the first library of the concatenation that has the module.
"The Started Task and the Package" in the _HTTPD Reference_, section "The
STEPLIB", has the rule.

== Upgrading from 4.7.0 <ug-upgrade-471>

#idx("upgrade", "from 4.7.0")
Goal: the system runs HTTPD 4.7.1. The upgrade changes the load modules of HTTPD
and nothing else that you own: UFSD, the document root disk, your procedure, your
Parmlib member, your RAKF definitions and your server modules stay as they are.

+ Check the present level and keep a copy of the load library, as in
  @ug-upgrade-before. In the control statements name #cmd("THTP470") as the
  present level and #cmd("THTP471") as the new one.
+ Send the two XMIT files of 4.7.1 (@ug-upgrade-upload).
+ Stop HTTPD and wait for #cmd("$HASP395 HTTPD ENDED"). mvsMF ends with HTTPD.
  UFSD may keep running: of @ug-upgrade-stop, only the part on HTTPD applies.
+ Edit and submit the install job of 4.7.1 (@ug-upgrade-job). In its output,
  look for five #cmd("HMA2240") lines and five #cmd("HMA2380") lines, as in
  @ug-upgrade-result. From 4.7.0 the #cmd("HMA2240") lines name #cmd("HTPLINK").
  The capture there comes from 4.6.0 and shows #cmd("LINKLIB"). The
  #cmd("APPLY") of an upgrade ends with return code 0004, because SMP has no
  backup of a function that it deletes (#cmd("HMA2461")).
+ Start HTTPD and try it. Message #cmd("HTTPD000I") shows 4.7.1.
+ Run the accept job (@ug-upgrade-accept).

*What is different from 4.7.0.* HTTPD now waits for the whole body of a POST
before it calls a module. A body that stays incomplete gets
#cmd("408 Request Timeout"). The time limit comes from #cmd("CLIENT_TIMEOUT")
(@ug-config). The sample library has no change for 4.7.1.

== Upgrading from 4.6.0 <ug-upgrade-hop>

The captures of this section are of an upgrade to 4.7.0. An upgrade to 4.7.1 has
the same steps. Its new SYSMOD is #cmd("THTP471"), which deletes #cmd("THTP470")
and #cmd("THTP460"). Name #cmd("THTP471") where the control statements below name
#cmd("THTP470").

An upgrade has the same tasks as an installation, without the allocation, and
with the upgrade of UFSD in the middle.

=== Send the XMIT Files <ug-upgrade-upload>

Goal: the two XMIT files of the new release are on the system as data sets
with fixed records of 80 bytes, sent in binary. The session is the same as for
an installation:

#screen(raw(read("../ex/ug-upgrade/upload-ftp.txt")))

The names of the data sets are yours. The install job takes them
(@ug-upgrade-job). @ug-install explains the upload, and what to do with a text
transfer. The servers still run at this point. That matters if mvsMF is your
upload path: it ends with HTTPD, in the next task.

=== Stop the Server and UFSD <ug-upgrade-stop>

#idx("stop")
Goal: nothing has #cmd("HTTPD.LINKLIB") open, and UFSD can be replaced. The
started task loads from the library, and the install job writes into it. A job
that cannot get the library waits (@ug-install describes the wait).

Stop the server with the console command #cmd("P HTTPD"):

#screen(raw(read("../ex/ug-upgrade/stop-httpd.txt")))

The message #cmd("HTTPD098I") starts the stop. The threads end one by one
(#cmd("HTTPD060I")), and #cmd("HTTPD416I") prints the counters of the run. The
message #cmd("HTTPD099I") says the shutdown is complete. The line
#cmd("$HASP395 HTTPD ENDED") says that the address space is gone. Wait for it.
There is no #cmd("F HTTPD,SHUTDOWN"), although the comments in the sample
procedure list it ("Console Commands" in the _HTTPD Reference_).

Then stop every other program that uses UFSD, and then UFSD with
#cmd("P UFSD"). FTPD may stay up: it needs UFSD only for the files of UFSD, so
you can send the jobs of the upgrade through it. Without FTPD, submit them from
TSO.

=== Upgrade UFSD to 2.0 <ug-upgrade-ufsd>

#idx("UFSD", "upgrade")
#idx("webroot", "conversion")
#idx("UFSMIGR")
Goal: UFSD 2.0 is installed, and the document root disk is a disk of format 2.

Follow "Upgrading to UFSD 2.0.0" in the _UFSD User's Guide_. On TK5 Update 6,
where SMP does not know UFSD, follow its section "TK5 Update 6" (that is the
case of a system whose HTTPD you installed there, @ug-install-tk5u6). The
webroot disk #cmd("HTTPD.WEBROOT.UFS") is one of the disks that you convert.
UFSD 2.0 mounts no disk of format 1, and reports #cmd("UFSD041E") for one.

In the run behind this chapter, the conversion made a new data set,
#cmd("HTTPD.WEBROOT.UFS2"), and the Parmlib member of UFSD named it in place of
the old one at #cmd("/www"). The old disk is not written. If you have no page
of your own on it, you can also load the image of the package into a new data
set (@ug-install-webroot).

Every other program that uses UFSD needs a level that is built for UFSD 2.0.
mvsMF is one: it runs in the task of HTTPD. With HTTPD 4.7.0 and UFSD 2.0, the
data set requests of mvsMF 1.4.1 worked in the run, and its file requests
failed: a list of a directory with the status 404, the read of a file with 500.
The file requests come back with mvsMF 1.6.0, which is built for UFSD 2.0.

HTTPLUA is such a program too. Replace it together with HTTPD
(@ug-upgrade-before).

A server module of your own that is linked with the file system library of
UFSD 1.x needs a new build ("The Clients" in the _UFSD User's Guide_).

Do not start HTTPD 4.6.0 again at this point: it gets no file from a UFSD 2.0.
Go on with the install job.

=== Edit and Submit the Install Job <ug-upgrade-job>

#idx("install job")
Goal: the install job names your two data sets. Do not run the allocation job.
The package README says to run it before the install job. For an upgrade you
skip that step: the libraries exist and hold the modules that the SYSMOD
replaces.

Change the two #cmd("RECEIVE INDSN") lines of the install job and nothing
else. The listing is the difference between the original and the edited job:

#screen(raw(read("../ex/ug-upgrade/inst-jcl-edit.txt")))

Submit the job as in @ug-install. The job takes about a minute, and it ends
after the #cmd("APPLY"). The accept job is a later step (@ug-upgrade-accept).

== Reading the Result <ug-upgrade-result>

#idx("return code")
Goal: know whether the install job did its work. The step table is in the job
log, with the time of each step:

#screen(raw(read("../ex/ug-upgrade/inst-joblog.txt")))

The job has six steps. The step #cmd("APPLY") ends with 0004. That is the normal
result of an upgrade. The next paragraphs say why. Every other step ends with
0000\.

*DELOLD.* The step makes the two RECEIVE targets absent. One of them is a data
set of the previous run, so the capture looks different from the installation:

#screen(raw(read("../ex/ug-upgrade/inst-delold.txt")))

The data set #cmd("HTTPD.HTTPLOAD") is not in the catalog. The run of the
previous release scratched it in its last step, and the delete ends with
condition code 8. The data set #cmd("HTTPD.SAMPLIB") exists, and the message
#cmd("IDC0550I") says it is deleted. Your copies of the old members are gone
with it. The statement #cmd("SET MAXCC=0") makes the step end with 0.

*RECV1 and RECV2.* TSO RECEIVE unpacks the two XMIT files:

#screen(raw(read("../ex/ug-upgrade/inst-recv-load.txt")))
#screen(raw(read("../ex/ug-upgrade/inst-recv-samplib.txt")))

The line to find is #cmd("Receive into ... successful"). The name after
#cmd("Receiving") is the name the XMIT had where it was made. It is not the
name of your data set.

*RECV.* SMP stores the SYSMOD. The output repeats it and ends with
#cmd("HMA3930"):

#screen(raw(read("../ex/ug-upgrade/inst-smp-receive.txt")))

The second line of the SYSMOD is the one that makes the upgrade:
#cmd("++VER(Z038) DELETE(THTP460)"). It names the predecessor.

*APPLYCHK.* A dry run. It changes nothing. The summary names the predecessor
as deleted:

#screen(raw(read("../ex/ug-upgrade/inst-smp-applycheck.txt")))

The return code is 00. The line #cmd("THTP460 DELETED") shows the FMID that the
SYSMOD deletes. The step has no #cmd("HMA2240") and no
#cmd("HMA2380"), because a check does not do the work.

*APPLY.* This step does the work:

#screen(raw(read("../ex/ug-upgrade/inst-smp-apply.txt")))

Read these lines in order:

+ #cmd("HMA2240 SUCCESSFULLY DELETED LMOD ... ON LINKLIB LIBRARY"), five
  times. SMP deletes the load modules of the old FMID from
  #cmd("HTTPD.LINKLIB"), through the DD name #cmd("LINKLIB") under which 4.6.0
  installed them (@ug-install-result). This is the delete that the SYSMOD asked
  for.
+ #cmd("HMA4180 INLINE JCLIN PROCESSING SUCCESSFUL"). SMP has read the JCLIN
  of the new SYSMOD.
+ #cmd("HMA2380 COPY SUCCESSFUL - MOD=... - LIBRARY=HTPLINK"), five times. SMP
  copies the new load modules in, through the DD name of 4.7.0. This is the
  line that separates a real upgrade from a silent one. Count it.
+ #cmd("HMA2270 APPLY PROCESSING SUCCESSFULLY COMPLETED FOR SYSMOD THTP470").
+ #cmd("HMA2461 SYSMOD THTP460 NOT FOUND ON SMPSCDS LIBRARY"), and the return
  code 04. SMP looks for a backup entry of the deleted FMID, and a deleted FMID
  has none. The message comes after the success message and does not undo it.

The page at the end, #cmd("DELETED FUNCTION REPORT"), shows #cmd("THTP470") as
the function that deleted #cmd("THTP460"). The report is the second proof that
the predecessor is gone.

The copy runs through the utility IEBCOPY. Its listing from the same step:

#screen(raw(read("../ex/ug-upgrade/inst-apply-iebcopy.txt")))

The marker #cmd("R") after each member name is the replace option: the new
module replaces the member of the same name. A load module with the attribute
AC(1) keeps it, because SMP copies the module and does not link it again.

The return codes mean what they meant in @ug-install. The one difference is
the 0004 of the #cmd("APPLY"). A 0004 in another step, or in a job that has no
delete, needs a look at the messages. And a return code of 0 in every step does
not show that the work happened. Count the #cmd("HMA2240") and #cmd("HMA2380")
lines, and then verify (@ug-upgrade-verify).

*The 0004 and the accept job.* The accept job does not look at the return code
of the install job: it asks SMP (@ug-upgrade-accept). A 0004 therefore stops
nothing. When the function is not applied, for whatever reason, the accept job
ends in its #cmd("NOTAPPL") step with 8 (@ug-install-accept).

== Verifying the Upgrade <ug-upgrade-verify>

#idx("verify")
Goal: after the install job, the target zone and the library show the new
level, and the server runs on it. The distribution zone still shows the old
one. That is right: the accept job moves it.

*The SMP record.* Run the list job again, with the statements for both zones:

#screen(```
//LISTCDS  EXEC SMPAPP
//SMPCNTL  DD  *
 RESETRC .
 LIST CDS SYSMOD(THTP470) .
 LIST CDS LMOD(HTTPD) .
 LIST ACDS SYSMOD(THTP470) .
 LIST ACDS MOD(HTTPD) .
 LIST CDS SYSMOD(THTP460) .
 LIST ACDS SYSMOD(THTP460) .
/*
```)

The output, for the state after the install job:

#screen(raw(read("../ex/ug-upgrade/applied-smp-list.txt")))

Read the two zones apart. In the target zone (#cmd("LIST CDS")) the new SYSMOD
#cmd("THTP470") has the status #cmd("REC  APP"), the line
#cmd("DELETE VER(001) = THTP460") and the five modules. The old SYSMOD
#cmd("THTP460") has lost its status, and it shows only the line
#cmd("DELBY = THTP470"): the FMID that deleted it. And the load module
#cmd("HTTPD") has #cmd("LASTUPD = THTP470"), and
#cmd("SYSTEM LIBRARY = HTPLINK") where it had #cmd("LINKLIB") before. In the
distribution zone
(#cmd("LIST ACDS")) nothing has moved: #cmd("THTP470") is not found (the answer
with the return code 04 is the one you want here), the module #cmd("HTTPD") has
#cmd("LASTUPD = THTP460"), and #cmd("THTP460") is still #cmd("REC  APP  ACC")
(with #cmd("RGN"), as SMP marks an accepted function).

*The library.* The IEHLIST listing after the upgrade:

#screen(raw(read("../ex/ug-upgrade/after-linklib-list.txt")))

Compare it with the listing before. The five names are the same. The
#cmd("TTRC") and the user data of each member are not. The members are new
copies. If the listing is the same as before, the copy did not happen. The
listing was taken after the install job.

*The start.* Start UFSD, and then the server with the old procedure and the old
Parmlib member:

#screen(raw(read("../ex/ug-upgrade/start-new.txt")))

The message #cmd("HTTPD000I") carries the version of the build, and
#cmd("HTTPD001I") says that the server is ready. The four #cmd("HTTPD036I")
lines are the routes of the member. If the version is not the one you
installed, look at the #cmd("STEPLIB") (@ug-upgrade-before). The capture is of
a start between the install job and the accept job.

The old procedure has #cmd("STCGRP=USER"), so #cmd("HTTPD004I") in this capture
names that group. A new copy of the sample names #cmd("STARTED"). Neither
decides the group of the server (@ug-upgrade-review).

*A request.* #cmd("HTTPD001I") does not say that the files are there. Send a
request for a page of the document root, as in @ug-first. A 200 shows that
HTTPD, UFSD and the converted disk work together. A 503 with
#cmd("HTTPD043W") on the console means that HTTPD gets no session from UFSD
(@ug-static-noufsd).

The stamp in #cmd("HTTPD000I") is shown as #cmd("nnnnnnn"): the package of the
capture was built before the release was published, so yours differs. The line
#cmd("RAKF0004 INVALID ATTEMPT TO ACCESS SYSTEM:  USER:HTTPPRB") comes from the
test of the security system at the start. It is expected on TK5 before Update 6
(RAKF 1.2.x), TK5 Update 6 (RAKF 2.1.1) and MVS/CE (measured on MVS/CE 3.0.0
with RAKF 2.0.0), and "Starting HTTPD" in @ug-install explains it. If
the line #cmd("HTTPD042W") appears instead, the upgrade did not cause it: look
at the tables of RAKF (@ug-security-open).

== Accepting the Upgrade <ug-upgrade-accept>

#idx("accept job")
#idx("ACCEPT")
Goal: SMP has accepted the new level in the distribution zone, the old modules
are gone from #cmd("HTTPD.AHTTPLOD"), and the staging library is scratched. Do
this when you have tried the new level (@ug-upgrade-verify). The accept job is
the same job as in @ug-install-accept, and it is the point without a way back,
so it is a job of its own.

Nothing in the job needs editing. Submit it as you submitted the install job.
Its four steps are #cmd("GUARD"), #cmd("NOTAPPL"), #cmd("ACCEPT") and
#cmd("CLEANUP"). The job log of the upgrade:

#screen(raw(read("../ex/ug-upgrade/accept-joblog.txt")))

*The gate.* The #cmd("GUARD") step is a #cmd("LIST CDS SYSMOD(THTP470)"). It
ends with 0 when the new function is in the target zone and with 4 when it is
not. It does not look at the return code of the install job, and that is why the
0004 of the #cmd("APPLY") does not matter here. With 4, the #cmd("NOTAPPL") step
runs and ends the job with 8, and #cmd("ACCEPT") and #cmd("CLEANUP") do not run.
With 0, #cmd("NOTAPPL") is flushed, as in the capture. The output of the
step:

#screen(raw(read("../ex/ug-upgrade/accept-guard.txt")))

The status of the function is #cmd("REC  APP"): applied, not accepted.

*ACCEPT.* The step does the same work on the distribution library as the
#cmd("APPLY") did on the target library:

#screen(raw(read("../ex/ug-upgrade/accept-smp.txt")))

Five #cmd("HMA2240") lines delete the old modules from #cmd("AHTTPLOD"), and
five #cmd("HMA2380") lines copy the new ones in. The step ends with 00.

*CLEANUP.* The last step scratches the staging library. It runs only when
#cmd("GUARD") and #cmd("ACCEPT") both ended with 0:

#screen(raw(read("../ex/ug-upgrade/accept-cleanup.txt")))

*A second run.* The staging library is gone, so a second submission of the job
ends in a JCL error at the #cmd("ACCEPT") step, and nothing is accepted twice.
@ug-install-accept shows the capture. The accept job runs once per release.

*The SMP record after the accept job.* Run the list job of
@ug-upgrade-verify again. Both zones have moved:

#screen(raw(read("../ex/ug-upgrade/after-smp-list.txt")))

The new SYSMOD #cmd("THTP470") has the status #cmd("REC  APP  ACC") in the
target zone and #cmd("REC  APP  ACC  RGN") in the distribution zone. The old
SYSMOD #cmd("THTP460") shows only #cmd("DELBY = THTP470") in both zones, and
#cmd("HTTPD") has #cmd("LASTUPD = THTP470") in both. The old FMID stays in the
inventory as a mark and is never used again.

== What the SMP Upgrade Deletes <ug-upgrade-deletes>

#idx("predecessor")
The delete covers the load modules of the predecessor and nothing more. SMP
deletes them for the FMID that owns them.

- *In the target library.* The five load modules #cmd("HTTPD"),
  #cmd("HTTPDSRV"), #cmd("HTTPDM"), #cmd("HTTPDMTT") and #cmd("ABEND0C1"),
  from #cmd("HTTPD.LINKLIB"), then the new ones are copied in (the
  #cmd("HMA2240") and #cmd("HMA2380") lines of the APPLY, in the install job).
- *In the distribution library.* The same five, from #cmd("HTTPD.AHTTPLOD")
  (the same messages in the ACCEPT, in the accept job).
- *In the inventory.* The predecessor #cmd("THTP460") becomes a mark with the
  line #cmd("DELBY"). The listing shows it for the CDS after the install job,
  and for the ACDS after the accept job. The load module entries move to the new
  FMID in the same two steps.

The upgrade does not delete the procedure, the Parmlib member, the webroot
disk, the RAKF entries and the mounts of UFSD. The sample library is not
SMP's: the first step of the job scratches it, and the package brings the new
one. The capture shows a library of only five members, so this
book does not show what SMP does with a foreign member in
#cmd("HTTPD.LINKLIB"). The library belongs to SMP. Keep other modules, such as
mvsMF, in a library of their own.

*What was verified.* The FMID rule comes from the project file. The entry
#cmd("[smp] prefix = \"THTP\"") makes the build derive the FMID and the
predecessor from the version, #cmd("THTP470") and #cmd("THTP460") here. A
package build of 4.7.0 produced #cmd("++FUNCTION(THTP470)") and
#cmd("++VER(Z038) DELETE(THTP460)"). The other rows of the table in
@ug-upgrade-hops come from the project file and from the measured installs of
the releases. The step output in this chapter is from the upgrade 4.6.0 to
4.7.0 (the run is described at the start of the chapter). After it,
#cmd("THTP470") is a #cmd("FUNCTION") with the line
#cmd("DELETE VER(001) = THTP460"), #cmd("THTP460") shows
#cmd("DELBY = THTP470") and no modules, and #cmd("HTTPD.LINKLIB") holds the
five members of the package.

== Upgrading from HTTPD 4.0.x <ug-upgrade-40x>

#idx("4.0.x")
The libraries of 4.0.x carry the version in their names. One of them is
#cmd("HTTPD.V4R0M1.LINKLIB"). From 4.1.0 on, the names carry no version. The hop
from 4.0.x to 4.1.0 is the one where the names change, and so it is the one
hop that needs the allocation job. Every hop after it does not.

+ Take the package of 4.1.0. Run its allocation job. It creates
  #cmd("HTTPD.LINKLIB") and #cmd("HTTPD.AHTTPLOD") (@ug-install).
+ Make the new #cmd("HTTPD.LINKLIB") available to the started task. Put it
  into the #cmd("STEPLIB") of the procedure in place of the old library, and
  make it authorized, with an APF entry or through RAKF ("Authority" in
  @ug-install). The volume matters: the APF entry names it.
+ Send the XMIT files, edit the install job and submit it, as in
  @ug-upgrade-upload and @ug-upgrade-job. The #cmd("APPLY") step deletes #cmd("THTP400") from the
  new, empty library without a complaint, copies the five modules in, and ends
  with 0004. There is no accept job: the install job of this package accepts
  the function itself.
+ Install 4.2.0, 4.3.0, 4.4.0 and 4.5.0 in turn, each with its install job,
  which accepts the function as well. Then install 4.6.0 with its install job
  and its accept job, as in @ug-upgrade-job and @ug-upgrade-accept. These hops
  skip the allocation job.
+ Upgrade to 4.7.1 as in @ug-upgrade-hop.

The install of 4.1.0 leaves the old libraries as they were. After the
crossing, check these points:

- *mvsMF.* The old library held the module #cmd("MVSMF"). The new
  #cmd("HTTPD.LINKLIB") does not, and it should not. Install mvsMF from its own
  package into a library of its own, and put the library into the
  #cmd("STEPLIB") behind #cmd("HTTPD.LINKLIB") or into the link list. Without
  it, a request for a route of mvsMF gets an error response (@ug-install).
- *The old libraries.* The data sets #cmd("HTTPD.V4R0M*.*") stay on the
  volume. Scratch them yourself, when the new server runs and nothing names
  them any more. List the data sets first, and check the #cmd("STEPLIB"), the
  APF list and the link list. Look at the names before you scratch: an old
  webroot data set may carry a name of the same pattern. The document root disk
  is not a library of the product. It holds your content and the UFSD mount
  names it. Do not scratch it with them.
- *The procedure.* Compare it with the sample (@ug-upgrade-review).

*The JES2 DDs.* The procedure of 4.0.0 had no #cmd("HASPCKPT") and
#cmd("HASPACE1") statements. mvsMF 1.3.0 and earlier open the two data sets by
their DD names in the task of the server, and without the statements they
answer a job list with status 500 and a request for one job with status 404.
The sample procedure of 4.0.1 has the statements back. From 4.5.0 on, the
sample procedure has them as comment lines, because mvsMF 1.4.0 and later do
not need them. A procedure that you copied from 4.0.0 needs them active when you
run mvsMF 1.3.0 or earlier or a JES2 with a prefix other than #cmd("SYS1")
(@ug-install).

*A clean cut instead.* If you have all the packages, but would rather not
install seven releases in turn, you can remove HTTPD with @ug-remove and then
install the current release with @ug-install. The removal job frees the
FMIDs and scratches the libraries, and the installation is the one for a new
system. Keep a copy of your procedure, your Parmlib member and your webroot disk
first, because @ug-remove treats the parts that SMP never owned in a step of its
own. This way has not been run for this book as a whole.

== Upgrading from HTTPD 3.x <ug-upgrade-3x>

#idx("3.x")
#idx("migration")
HTTPD 3.x was not an SMP install, and the step from 3.x to 4.x is a
migration and not an upgrade. The new server is a new install (@ug-install).
It has a new procedure and a new configuration. This section lists what a
reader of the old documentation needs to know.

The data sets of the new install have the names of @ug-install. If a data set
of the old installation has one of those names, the allocation job cannot
create it. Rename the old data set first. This book does not show the
rename.

*The configuration.* The Lua configuration file is gone. The server reads the
Parmlib member that the DD name #cmd("HTTPPRM") of the procedure names, with
lines of the form #cmd("KEYWORD=VALUE"). Start from the sample member of the
package (#cmd("HTTPPRM0") in #cmd("HTTPD.SAMPLIB")) and move your settings
into it. "The HTTPPRM Keywords" in the _HTTPD Reference_ lists every keyword.
@ug-config explains the file.

*The routes.* A program route is a line #cmd("MOD=PROGRAM /path") with an
optional #cmd("AUTH=mode"). A route without #cmd("AUTH=") is public. Write the
#cmd("AUTH=") on every route (@ug-routes, @ug-security). The 3.x keyword
#cmd("LOGIN") has no place any more. HTTPD ends the start with
#cmd("HTTPD420E") and CC 0008 if the value would have required a login
(#cmd("HTTPD048E")), because the routes would be open without it. An empty
value, or the value #cmd("NONE"), gives #cmd("HTTPD048W") and the start goes on.
HTTPD does not turn the value into route policies: change the routes ("Routes
and Authentication Policy" in the _HTTPD Reference_).

*The parameter CONFIG.* A procedure that passes #cmd("PARM='CONFIG=...'") still
starts. HTTPD ignores the parameter and writes #cmd("HTTPD024W") and
#cmd("HTTPD024I"), which says to use #cmd("S HTTPD,M=MEMBER") to choose a
different member. Remove the parameter from the procedure. The command
#cmd("F HTTPD,D CONFIG") shows with #cmd("HTTPD133I") which member HTTPD read.

*Static files.* The files are served from a UFS file system through UFSD, and
from nowhere else. A data set as document root is not supported. Put the files
into the webroot and have UFSD mount it (@ug-install, @ug-static).

*What is gone.* These features of 3.x are not in 4.x:

#tab(caption: [Features of HTTPD 3.x that are not in 4.x])[
  #table(columns: (1.7in, 1fr),
    [Feature], [What to use now],
    [The embedded FTP server], [The standalone FTPD, as a started task of its
      own.],
    [MQTT telemetry], [Nothing replaces it. The server writes SMF records.],
    [The Lua engine], [HTTPLUA, a module of its own project that you add as a
      route.],
    [The demo modules], [Nothing. The module ABEND0C1 is still in the package,
      and it is inert unless a route names it.],
    [A data set as document root], [A UFS file system, through UFSD.],
    [The in-memory statistics], [SMF records. The keyword #cmd("SMF") has the
      default #cmd("NONE"), so set it if you want records ("The HTTPPRM
      Keywords" and the SMF chapter of the Reference).],
    [HTTPJES2 and HTTPDSL], [The dataset and jobs APIs of mvsMF.],
  )
]

A route that names #cmd("HTTPJES2") or #cmd("HTTPDSL") loads nothing. The start
writes #cmd("HTTPD440W") for a module that is not found, and a request to the
route gets status 503 with #cmd("HTTPD908E") on the console. Delete the line.

*The DD names.* Keep the statements #cmd("HASPCKPT") and #cmd("HASPACE1") in
the procedure when you run mvsMF 1.3.0 or earlier. A module runs in the task of
the server, and these releases of mvsMF open the two data sets by DD name. From
mvsMF 1.4.0 on, the statements are optional: the jobs API allocates
#cmd("SYS1.HASPCKPT") and #cmd("SYS1.HASPACE") itself when the procedure has no
DD. They stay needed on a JES2 whose prefix is not #cmd("SYS1"). Leaving them
in is safe.

*What is new.* HTTP/1.1 with persistent connections and chunked transfer, a
strict parser, and routing by the extension of a file with #cmd("MOD=") (@ug-routes).

*The checklist.* In this order:

+ Install the 4.x package (@ug-install).
+ Copy the sample Parmlib member and the sample procedure, and edit them for
  your system. Remove #cmd("CONFIG=") from the procedure.
+ Start UFSD 2.0, and mount the webroot.
+ Move your routes into the member, each with an #cmd("AUTH=").
+ Install FTPD as a separate task, if you used the FTP server.
+ Decide on #cmd("SMF").
+ Start HTTPD and test with a client (@ug-first).

== After the Upgrade: Review Your Own Files <ug-upgrade-review>

#idx("sample members")
The upgrade replaces the sample library and leaves your copies alone. Nothing
in an old member is wrong because a newer sample exists, but a newer sample
can contain a thing that your member lacks. Compare your member with the new
sample #cmd("HTTPD.SAMPLIB(HTTPPRM0)"), and your
procedure with #cmd("HTTPD.SAMPLIB(HTTPD)"), by eye or with the compare tool
of your system.

*New in 4.7.1.* HTTPD waits for the whole body of a POST. A client that announces
more bytes in #cmd("Content-Length") than it sends, and then waits, gets
#cmd("408 Request Timeout") instead of a run of the module.

*New in 4.7.0.* The sample procedure has #cmd("STCGRP=STARTED"), where it had
#cmd("STCGRP=USER") before. Otherwise the sample members differ from those of
4.6.0 in their comments only. Nothing in your member or in your procedure has to
change for the start. The server runs in the group of the entry of its user,
whatever #cmd("STCGRP") says (@ug-install-rakfsetup). The behaviour of the server changes in these points, and your content, your
routes, your clients and your own modules can be concerned:

- *Who reads a file.* HTTPD 4.7.0 reads each file as the user of the login that
  the request carries, and as _nobody_ without a login. UFSD 2.0 checks the
  owner, the group and the mode of the file. A file that the user may not read
  gets 403. A converted disk keeps the owner, the group and the mode of each
  file, so look at files that not everybody may read (@ug-static-identity).
- *The form of a path.* A path that is not in plain form, such as one with
  #cmd("//"), gets 400 on every route, also on one that runs a module. A client
  or a page that joins #cmd("dir/") and #cmd("/name") is concerned
  (@ug-static-path).
- *The files of the login page.* #cmd("/favicon.")#var("ext") and
  #cmd("/login.")#var("ext") need no login only on a #cmd("LOC") route. On a
  #cmd("MOD") route that matches them, they need the login of that route
  (@ug-security-exempt).
- *The file system session of a module.* The session that
  #cmd("http_get_ufs") returns lasts for one request. A module of your own is
  concerned if it expects the session, a file opened on it or its working
  directory to last into a later request ("Files" in the _HTTPD Reference_).

#idx("REGION", "upgrade")
*REGION in the procedure.* Earlier editions of the manuals advised
#cmd("REGION=16M") for many parallel requests. That advice is withdrawn. If your
procedure has a value above 8M for this reason, set it back to
#cmd("REGION=8M"). If requests then fail for lack of a stack, lower
#cmd("MAXTASK").

*From earlier releases.* If your member comes from a release before 4.6.0, look
for these points as well. The first two matter for the safety of the system.

- *The console route of mvsMF.* Since 4.4.0 the sample member has the route
  #cmd("MOD=MVSMF /zosmf/restconsoles/*") with
  #cmd("AUTH=TOKEN RES=FACILITY:MVSMF.CONSOLE"), before the route
  #cmd("/zosmf/*"). The console service issues operator commands, so the route
  asks for a profile too. #cmd("RES=") on an mvsMF route needs mvsMF 1.4.0 or
  later. From that level on, mvsMF checks READ on the same profile itself and
  refuses every user until the profile exists; the route stays as a first layer.
  The route must come before the catch-all, because the first match wins. A
  member that has only the line #cmd("/zosmf/*") has no check by HTTPD on the
  console service. Add the route, and define the profile in RAKF
  (@ug-security). Without a profile the check of HTTPD permits everybody under
  RAKF, and #cmd("HTTPD425W") says so at the start.
- *The login checks of 4.5.1.* Nothing in your files has to change. The server
  now compares the user that the security system returns with the userid that
  was typed, and refuses the login on a mismatch. It refuses every login of the
  started-task account. At the start it tests the security system once with a
  logon that must fail. On TK5 and MVS/CE this writes
  #cmd("RAKF0004 INVALID ATTEMPT TO ACCESS SYSTEM:  USER:HTTPPRB") to the
  console, and the line is expected. On #cmd("HTTPD042W") the server refuses
  every login until the security software runs correctly and HTTPD has been
  restarted, while routes without a login still answer (@ug-security-open).
- *Server-side includes.* From 4.6.0 #cmd("<!--#echo -->") inserts request
  variables only. A page of yours that printed a variable of the server
  environment with it now gets the #cmd("Oops") comment in that place
  ("Server-side includes" in the _HTTPD Reference_).
- *The AUTH values.* A route without #cmd("AUTH=") is public. Open the member
  and read every #cmd("MOD") and #cmd("LOC") line for it.
- *A route whose profile is missing.* From 4.5.0 the keyword
  #cmd("RES_NOPROFILE=DENY") makes a route with #cmd("RES=") refuse every
  request while its profile does not exist, instead of letting every user who
  is logged in pass. The sample member has it as a comment line, and without it
  nothing changes. Turn it on when the start prints no #cmd("HTTPD425W")
  (@ug-security-noprofile).
- *Resident modules.* From 4.4.0 the keyword #cmd("RESIDENT") has the default
  #cmd("YES"): HTTPD loads each module of a route once at the start and holds
  it until the end. A new level of a module then takes effect at the next
  restart. This matters when you install a new mvsMF. With #cmd("RESIDENT=NO")
  every request fetches the module. A module that is neither reentrant nor
  serially reusable is not held, and the start says so with #cmd("HTTPD441W").
- *The procedure.* It names the library in the #cmd("STEPLIB") and the Parmlib
  member in the #cmd("HTTPPRM") statement. From 4.0.1 on it had the two JES2
  data sets, and from 4.5.0 on it has them as comment lines. Your own active
  statements keep working, so you need not change them. If you run mvsMF 1.4.0
  or later on a JES2 with the prefix #cmd("SYS1"), you may comment them out. If
  you keep them, check that #cmd("UNIT") and #cmd("VOL=SER") match your own JES2
  procedure.
- *Routes for a directory.* One line, such as #cmd("LOC=/docs/*"), covers the
  directory #cmd("/docs/") with its index page and everything below it. With two
  lines with a login, #cmd("LOC=/docs/") above #cmd("LOC=/docs/*"), the path
  #cmd("/docs/") answers 404. Remove the first line. An index file that a
  #cmd("MOD") route claims is not sent for its directory either
  (@ug-static-index).

"The HTTPPRM Keywords" in the _HTTPD Reference_ has a section on the keywords
that are no longer valid. A member from an earlier release starts, except for a
retired #cmd("LOGIN") that required a login.

== Your Lua Scripts Under HTTPLUA 1.0.0 <ug-upgrade-lua>

#idx("HTTPLUA", "upgrade")#idx("Lua script", "upgrade")
HTTPLUA 1.0.0 differs from the builds before it in what a script may do. It is
also built with LIBC/370 (libc370) 2.30.3, a newer level of the C library, so
some Lua functions give another result for the same script. Check your scripts
for these points.

=== System Functions Are Disabled

#idx("CGILUA_SYSFUNCS", "upgrade")
#cmd("os.cmd()"), #cmd("os.herc()"), #cmd("os.storage()"), #cmd("os.execute()")
and #cmd("os.wtor()") return #cmd("nil") and a message unless the configuration
of the server enables them. An earlier build runs them for every script. If your
scripts need one of them, enable the functions (@ug-security-lua-sysfunc).

=== Lua Source Only

#idx("precompiled chunk", "upgrade")
A precompiled chunk (#cmd("LUAC") output or the result of #cmd("string.dump()"))
is refused, whichever way it is loaded (@ug-trouble-lua). An earlier build runs
it. Install the source of every such script and module.

=== The Data Sets That require() Searches

#idx("require()", "upgrade")#idx("CGILUA_PATH", "upgrade")
Without #cmd("CGILUA_PATH") or #cmd("LUA_PATH"), #cmd("require()") searches
#cmd("LUA370.LUA"), #cmd("LUA370.LOCAL.LUA") and #cmd("LUA370.SHARE.LUA"). An
earlier build also searches data sets named after the user ID of the server, such
as #cmd("userid.LUA"), before them. If you keep modules in such a data set, name
it in #cmd("CGILUA_PATH") (@ug-security-lua-require).

=== Data Sets From HTTPLUA 1.1.0 On

From HTTPLUA 1.1.0 on, a script needs a logged-in user to access data sets
(@ug-security-lua-next).

=== A Smaller C Stack

#idx("C stack overflow", "upgrade")
HTTPLUA 1.0.0 takes 128 KB of C stack for each request. An earlier build takes
256 KB. Calls that nest on the C stack, such as #cmd("pcall()"), metamethods,
#cmd("string.gsub()") callbacks and #cmd("require()"), now reach fewer levels
before they end with the error #cmd("C stack overflow"). Check scripts that
nest such calls deeply (@ug-trouble-lua).

=== Local Time in os.time

#idx("os.time")#idx("os.date")#idx("time zone", "in a Lua script")
#cmd("os.time{...}") reads the table as local time, the time that
#cmd("os.date(\"*t\")") gives. An earlier build reads the table as GMT. The two
differ by the time zone offset. HTTPLUA takes the offset from the variable
#cmd("TZ") in the DD name #cmd("SYSENV") or #cmd("ENVIRON") of the HTTPD
procedure, and from the system if there is no #cmd("TZ"). Where the offset is
zero, nothing changes.

- A script that adds or subtracts the offset itself to make up for the old
  behaviour must stop doing so.
- A script that fills the table with GMT values, for example from
  #cmd("os.date(\"!*t\")") or from a date in a request header, now has to add
  the offset. Here #cmd("gmt") is such a table:

#screen(```lua
local now = os.time()
local offset = now - os.time(os.date("!*t", now))
local t = os.time(gmt) + offset
```)

#cmd("os.time()") without a table gives the current time, as before.

=== Numbers

#idx("number format", "in a Lua script")#idx("float", "in a Lua script")
A Lua float, such as the result of #cmd("/") or #cmd("^"), is now written with
at most 14 significant digits, as C writes it. An earlier build takes the 14 as
the number of digits after the decimal point, so a value of 1 or more comes out
longer, and a large value has all its zeros in the exponent form:

#tab(caption: [How a float is written])[
  #table(columns: (1.6in, 1fr, 1fr),
    [Expression], [Earlier build], [HTTPLUA 1.0.0],
    [#cmd("1e20")], [#cmd("1.00000000000000E+20")], [#cmd("1e+20")],
    [#cmd("math.sqrt(2)")], [#cmd("1.41421356237309")],
    [#cmd("1.4142135623731")],
  )
]

Check a script whose output a client reads digit by digit, and a script that
compares numbers as text.

Some results that were wrong are right now. #cmd("2 ^ 10") is #cmd("1024.0"),
for example, where an earlier build gives #cmd("1023.99999999999979"). The file
#cmd("CHANGELOG.md") of HTTPLUA (github.com/mvslovers/httplua) lists what else
differs.

=== Blanks in Data Set Names

#idx("os.remove()")#idx("os.rename()")#idx("os.listcat()")#idx("os.dslist()")
#idx("data set name", "blanks in")
In #cmd("os.remove()"), #cmd("os.rename()"), #cmd("os.listcat()") and
#cmd("os.dslist()"), a data set name or a level must not contain blanks. Blanks
at its end are ignored. A name or a level with a blank before it or inside it
is refused:

- #cmd("os.remove()") and #cmd("os.rename()") return #cmd("nil"), a message with
  #cmd("Invalid argument") and the number 22.
- #cmd("os.listcat()") and #cmd("os.dslist()") return a table whose
  #cmd("count") is 0.

Check a script that builds such a name from several parts.

=== Temporary Files

#idx("io.tmpfile")#idx("os.tmpname")#idx("S213")#idx("503", "Lua script")
With an earlier build, requests that run at the same time can use each other's
temporary data sets. A request whose script calls #cmd("io.tmpfile()") or
#cmd("os.tmpname()") can then end with the status 503 and the abend code S213.
HTTPLUA 1.0.0 is free of this: each call gets a name of its own. Your scripts
need no change for it.

== Problems at Upgrade <ug-upgrade-problems>

#idx("problems")
@ug-trouble has the general table. These are the ones that belong to an
upgrade.

#tab(caption: [Problems at upgrade])[
  #table(columns: (1.9in, 1fr),
    [What you see], [What it is and what to do],
    [The #cmd("APPLY") step ends with 0004.], [The normal result. The deleted
      FMID has no backup entry (#cmd("HMA2461")). The accept job does not look
      at it (@ug-upgrade-accept).],
    [The accept job: #cmd("GUARD") ends with 4 and #cmd("NOTAPPL") with 8.], [The
      new level is not applied: the install job did not run, or its
      #cmd("APPLY") failed. Nothing was accepted and nothing was scratched. List
      the level (@ug-upgrade-verify) and run the install job first.],
    [The accept job ends in a JCL error at the #cmd("ACCEPT") step, with
      #cmd("HTTPD.HTTPLOAD") not found.], [The job ran before: the staging
      library is gone. Nothing was accepted twice. Check the list
      (@ug-upgrade-accept).],
    [The accept job: #cmd("ACCEPT") ends with 12 and #cmd("HMA4012 ... NOT FOUND ON SMPPTS LIBRARY").], [A #cmd("REJECT") of the new level ran between the
      two jobs. #cmd("REJECT") is not refused there, and it deletes the received
      SYSMOD (@ug-remove-applied). Do not submit it.],
    [#cmd("RESTORE") of the new level ends with 12 and #cmd("HMA2452").], [SMP
      refuses it, because the new level deletes the old one. There is no way
      back through SMP (@ug-remove-applied).],
    [Every step ends with 0000, but the #cmd("APPLY") has no #cmd("HMA2240") and
      no #cmd("HMA2380").], [A release was skipped. The SYSMOD does not own
      the modules and copied nothing. The library still holds the old modules.
      List the level (@ug-upgrade-before) and do not go on.],
    [The job waits, and the console shows #cmd("IEF861I") and #cmd("IEF099I").],
    [HTTPD still runs and has the library open. Stop it with #cmd("P HTTPD")
      and wait for #cmd("$HASP395 HTTPD ENDED").],
    [A RECEIVE step fails.], [The upload was not binary, or the record format
      is wrong. Send the file again (@ug-install).],
    [Every request for a file gets 503, and the console shows
      #cmd("HTTPD043W").], [UFSD does not run, or it is a UFSD 1.x. Start
      UFSD 2.0 (@ug-upgrade-ufsd). A restart of HTTPD is not needed.],
    [Every request for a file gets 404, and UFSD reported #cmd("UFSD041E").],
    [The Parmlib member of UFSD still names a disk of format 1. Name the
      converted disk (@ug-upgrade-ufsd).],
    [A file that was served before gets 403.], [The user of the request may not
      read it (@ug-static-identity).],
    [A file request of mvsMF fails with 404 or 500, while its data set requests
      work.], [The level of mvsMF is not built for UFSD 2.0
      (@ug-upgrade-ufsd).],
    [The version in #cmd("HTTPD000I") is the old one.], [The
      #cmd("STEPLIB") names another library first, or an old copy of the
      module is in the link list. Check both.],
    [The start ends with #cmd("HTTPD420E") and CC 0008.], [A route lost its
      policy: a retired #cmd("LOGIN") (#cmd("HTTPD048E")), an unknown
      #cmd("AUTH=") value or a route that cannot be registered. Read all
      the messages before it.],
    [#cmd("RAKF0004 ... USER:HTTPPRB") at the start.], [Expected on TK5 and
      MVS/CE since 4.5.1: the test of the security system. No user
      #cmd("HTTPPRB") needs to exist.],
    [#cmd("HTTPD042W") at the start, and every login is refused.], [The
      security software accepts any user ID. On RAKF 1.2.x (TK5 before Update 6)
      the user table is
      missing or was rejected at the IPL. Correct the tables, IPL, and restart
      HTTPD (@ug-security-open). Until then the server refuses every login.],
    [#cmd("HTTPD440W") at the start.], [A route names a module that HTTPD does
      not find in the #cmd("STEPLIB") or the link list. After a move from
      4.0.x, mvsMF is the likely one.],
    [#cmd("HTTPD002I") says #cmd("AUTHORIZED BY SVC"), and you expect
      #cmd("AUTHORIZED BY LIBRARY"). Or #cmd("HTTPD012E") at the start.], [The
      library is not the one the APF entry names, for example the new library
      of a move from 4.0.x on another volume. HTTPD falls back to the SVC of
      RAKF. Without RAKF it ends with #cmd("HTTPD012E") ("Authority" in
      @ug-install).],
    [A job list of mvsMF answers 500. A request for one job or its spool
      answers 404 "job not found" although the job exists.], [mvsMF 1.3.0 or
      earlier, or a JES2 with a prefix other than #cmd("SYS1"), and the
      procedure lacks #cmd("HASPCKPT") and #cmd("HASPACE1"). Add the two
      statements (@ug-install).],
  )
]

To take HTTPD out of the system, follow @ug-remove.
