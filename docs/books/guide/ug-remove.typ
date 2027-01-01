#import "../bookmaster/bookmaster.typ": *

= Removing HTTPD <ug-remove>

#idx("removal")
#idx("uninstall")
This chapter takes HTTPD off an MVS 3.8j system and frees its FMID. It covers
the SMP inventory, the load and distribution libraries, and the parts that SMP
never owned: the procedure, the Parmlib member, the RAKF entries and the
document root disk. The last section shows how to check that the work
happened.

If you want a newer release, you are in the wrong chapter. A release deletes
its predecessor when it is installed (@ug-upgrade). Running this chapter first
would scratch the libraries that the new release installs into.

SMP has its own commands for taking a function out, #cmd("RESTORE") and
#cmd("REJECT"), and they do not do what the SMP manuals lead you to expect
here. The route that works in every state is the #cmd("UCLIN") job of
@ug-remove-uclin. Where you stand decides what else is possible:

#tab(caption: [What SMP offers, by the jobs you have run])[
  #table(columns: (1.9in, 1.1in, 1fr),
    [You have run], [#cmd("RESTORE")], [The #cmd("UCLIN") job],
    [The install job and the accept job], [Refused], [Works],
    [The install job only, as a first installation], [Works
      (@ug-remove-applied)], [Works],
    [The install job only, as an upgrade], [Refused (#cmd("HMA2452"))],
    [Works],
  )
]

#note[*Which release the sessions come from.* The sessions in this chapter were
measured on release 4.4.0 (the FMID #cmd("THTP440")) on a TK5 system. The FMID
of a release is #cmd("THTP") and the three digits of its version. HTTPD 4.5.0 is
#cmd("THTP450"), and it deletes #cmd("THTP440"). HTTPD 4.5.1 is
#cmd("THTP451"), and it deletes #cmd("THTP450"). HTTPD 4.6.0 is
#cmd("THTP460"), and it deletes #cmd("THTP451") and #cmd("THTP450"). HTTPD 4.7.0
is #cmd("THTP470"), and it deletes #cmd("THTP460"). HTTPD 4.7.1 is
#cmd("THTP471"), and it deletes #cmd("THTP470") and #cmd("THTP460")\; the rule
is in the _HTTPD Reference_, in "The Started Task and the Package", section
"The FMID". The job in this chapter is the 4.4.0 job. @ug-remove-45 tells what
changes for 4.5.0, @ug-remove-451 what changes for 4.5.1, @ug-remove-46 what
changes for 4.6.0, @ug-remove-47 what changes for 4.7.0 and @ug-remove-471 what
changes for 4.7.1. Each says what that form of the job did when it was run, or
that it was not run. If
you installed a development build of HTTPD, read @ug-remove-dev too.

The sessions of @ug-remove-restore were measured on 2026-12-26 on throwaway TK5
containers with a test package of 4.7.0 that mbt 3.2.0 built on a workstation
(FMID #cmd("THTP470") deleting #cmd("THTP460")). It is not
the package that the CI builds for the release, because that one did not exist
yet.]

== What HTTPD Put on the System <ug-remove-what>

#tab(caption: [What release 4.4.0 installed])[
  #table(columns: (1.8in, 1fr),
    [Item], [Name],
    [FMID], [#cmd("THTP440")],
    [Load modules], [#cmd("HTTPD"), #cmd("HTTPDSRV"), #cmd("HTTPDM"),
      #cmd("HTTPDMTT"), #cmd("ABEND0C1")],
    [Target library], [#cmd("HTTPD.LINKLIB")],
    [Distribution library], [#cmd("HTTPD.AHTTPLOD")],
    [Sample library], [#cmd("HTTPD.SAMPLIB") (SMP does not own it)],
    [Document root disk], [#cmd("HTTPD.WEBROOT.UFS") (SMP does not own it)],
  )
]

The names of the data sets carry no version, so there is one HTTPD
installation on a system, whichever release put it there. The staging library
#cmd("HTTPD.HTTPLOAD") is not on the list. The last step of the accept job
scratches it, but only if the #cmd("ACCEPT") ended with return code 0. Until
you submit the accept job it is there, and a failed accept job leaves it. Step 4
scratches it then.

*Earlier releases left their FMIDs behind.* One release has one FMID, and an
id is spent once. Each release deletes its predecessor, and SMP keeps the id of
the deleted function in both zones as a mark. SMP lists the mark as
#cmd("TYPE") #cmd("FUNCTION") with #cmd("DELBY") naming the later id, and its
#cmd("LIST") of such an id ends with return code 0, not 4. A system that took
four upgrades carries four of these marks. A removal that names only the
current release and its predecessor leaves the older marks in the inventory for
good. The SYSMOD of 4.5.0 carries #cmd("DELETE(THTP440)"), so a system that
took 4.5.0 as its first install holds #cmd("THTP440") as a mark as well, with
#cmd("DELBY = THTP450") in the CDS and in the ACDS. The same holds for
#cmd("THTP450") on a system that took 4.5.1 as its first install, with
#cmd("DELBY = THTP451"), and for #cmd("THTP451") and #cmd("THTP450") on a system
that took 4.6.0 as its first install, with #cmd("DELBY = THTP460"), and for
#cmd("THTP460") on a system that took 4.7.0 as its first install, with
#cmd("DELBY = THTP470"), and for #cmd("THTP470") and #cmd("THTP460") on a system
that took 4.7.1 as its first install, with #cmd("DELBY = THTP471"). The job in
this chapter therefore names every FMID that HTTPD has ever spent, from
#cmd("THTP400") to #cmd("THTP440") (to #cmd("THTP450") in the form of
@ug-remove-45, to #cmd("THTP451") in the form of @ug-remove-451, to
#cmd("THTP460") in the form of @ug-remove-46, to #cmd("THTP470") in the form of
@ug-remove-47, to #cmd("THTP471") in the form of @ug-remove-471). You need not
know which releases your system has seen.

== Step 1: Stop the Server <ug-remove-stop>

#idx("P HTTPD")
#idx("stop", "before removal")
Stop the started task from the console. The server writes its shutdown
messages and the statistics of the run, and the task ends.

#screen(raw(read("../ex/ug-remove/stop-httpd.txt")))

#cmd("HTTPD098I") starts the stop and #cmd("HTTPD099I") ends it. Between them
the server writes one line for the listener thread and one for each worker.
The messages are in the _HTTPD Reference_, in 'Messages', section "A Healthy
Start and Stop". #cmd("$HASP250 HTTPD IS PURGED") shows that JES2 has dropped
the task.

If you run a second HTTPD on another port, stop that one as well. It loads
from a library that step 4 scratches.

== Step 2: Cut the FMIDs out of the SMP Inventory <ug-remove-uclin>

#idx("UCLIN")
#idx("DEL SYSMOD")
#idx("SMP", "removal")
#idx("SMPAPP")
The job below edits the CDS (what is applied) and the ACDS (what is accepted).
It touches no library. It is long on purpose. This is the job as it ran on the
measured system. #cmd("SMPAPP") is the SMP procedure of TK5. If your system
names it differently, change the two #cmd("EXEC") statements.

#screen(raw(read("../ex/ug-remove/uclin-job.txt")))

Save the job as #cmd("uclin.jcl") and submit it the way the install job is
submitted (@ug-install-job). With FTP:

#screen(raw(read("../ex/ug-remove/submit-ftp.txt")))

The job has 35 #cmd("DEL") statements, 20 against the CDS and 15 against the
ACDS. In each zone they fall into these groups.

+ Five #cmd("DEL SYSMOD(THTP440) MOD(...)") statements. They take the five
  modules out of the entry of the FMID.
+ Five #cmd("DEL MOD(...)") statements. They remove the module entries.
+ Five #cmd("DEL LMOD(...)") statements, in the CDS only. They remove the load
  module entries.
+ Five #cmd("DEL SYSMOD(...)") statements, one for each id from
  #cmd("THTP440") down to #cmd("THTP400"). They remove the function entries,
  and with them the marks of the deleted releases.

Every #cmd("DEL") stands in a #cmd("UCLIN")/#cmd("ENDUCL") pair of its own,
and a #cmd("RESETRC .") follows every #cmd("ENDUCL ."). The reason is the way
SMP treats a #cmd("DEL") for an entry that the zone does not hold.

- The #cmd("DEL") is an error. SMP writes #cmd("HMA2532") (the entry does not
  exist) and #cmd("HMA2560") (update not complete), and the block ends with
  return code 8.
- An error stays in force for the rest of the step. Every later
  #cmd("UCLIN") of the same step is answered with #cmd("HMA2293") (control
  statement ignored due to previous error), and its #cmd("DEL") statements are
  discarded without a trace.
- #cmd("RESETRC .") after each block lifts the error. A new #cmd("EXEC") step
  starts clean as well.

The job needs this because it names every FMID that HTTPD has spent, and no
system has seen all of them.

=== Reading the return codes <ug-remove-rc>

On the measured system, the job log says this.

#screen(raw(read("../ex/ug-remove/uclin-joblog.txt")))

The #cmd("UCLIN") step ends with return code 8 and the #cmd("LIST") step with
4\. Both are the expected result on this system. The system held #cmd("THTP440"),
#cmd("THTP430") and the mark of #cmd("THTP420"), but it had never seen
#cmd("THTP410") or #cmd("THTP400"). The next screen counts the messages in the
SMP output of the #cmd("UCLIN") step.

#screen(raw(read("../ex/ug-remove/uclin-hma-summary.txt")))

Of the 35 statements, 31 ended with #cmd("HMA2550") (update complete). Four
ended with #cmd("HMA2532") and #cmd("HMA2560"): #cmd("THTP410") and
#cmd("THTP400"), in each of the two zones. There is no #cmd("HMA2293"), because
each block has its own #cmd("RESETRC .").

A return code of 8 here does not say that the removal failed, and a return
code of 0 would not say that it worked. The #cmd("LIST") of the next step
tells. If a #cmd("DEL") that you expected to work shows an error other than
#cmd("HMA2532"), read the complete SMP output of the #cmd("UCLIN") step. It
holds the messages between the statements.

== Step 3: Read the LIST <ug-remove-list>

#idx("LIST")
#idx("SMP", "LIST")
The second step of the job lists the five ids in both zones. This listing is
the result of the removal, not the return code of the job. This is the output
on the measured system.

#screen(raw(read("../ex/ug-remove/uclin-smp-list.txt")))

Each of the ten #cmd("LIST") statements must answer with the stanza "THE
FOLLOWING SELECTED ENTRIES WERE NOT FOUND OR WERE NOT ELIGIBLE FOR
PROCESSING", naming the id, and the step ends with return code 4. Return code
4 and an empty list mean that the FMID is free. Read all ten. The CDS and the
ACDS are separate inventories, and an id that is gone from one and present in
the other is not free.

A stanza that lists #cmd("TYPE") #cmd("FUNCTION") with #cmd("DELBY") is an id
that is still there. SMP answers it with return code 0, so it does not lift the
return code of the step above the 4 that you expect. This is why you read the
stanzas and not the return code of the step.

== Step 4: Scratch the Libraries <ug-remove-scratch>

#idx("IDCAMS")
#idx("scratch")
#idx("HTTPD.LINKLIB", "removal")
#idx("HTTPD.AHTTPLOD", "removal")
#note[*List the members first.* #cmd("HTTPD.LINKLIB") is the STEPLIB of the
started task, and it holds whatever was copied into it. The package puts five
modules there. A server module of another product, for example #cmd("MVSMF"),
can be in the same library. SMP does not know such a module, and the scratch
takes it with it. List the members (ISPF 3.4 or IEHLIST) and install again what
belongs to something else.]

The UCLIN job edited the inventory only. Both libraries are still catalogued,
and the allocation job of a later install would fail on them. This job scratches
them.

#screen(raw(read("../ex/ug-remove/scratch-job.txt")))

The job log shows that the step ran.

#screen(raw(read("../ex/ug-remove/scratch-joblog.txt")))

The return code says that the job ran. IDCAMS says what it did.

#screen(raw(read("../ex/ug-remove/scratch-idcams.txt")))

#cmd("IDC0550I") names the entry that was deleted, once for each library.
#cmd("HTTPD.SAMPLIB") is not in this job. The next install scratches it by
itself (the step #cmd("DELOLD") of the install job). Scratch it too if you want
a clean system, once you have copied what you want out of it.

If you never submitted the accept job, or it failed, the staging library
#cmd("HTTPD.HTTPLOAD") is still there. Scratch it the same way:

#screen(```
  DELETE HTTPD.HTTPLOAD NONVSAM SCRATCH PURGE
```)

If you put the library into the APF list (the entry in
#cmd("SYS1.PARMLIB(IEAAPF00)")), remove the entry for #cmd("HTTPD.LINKLIB")
too.

== Step 5: The Parts that SMP Never Owned <ug-remove-rest>

#idx("removal", "procedure")
#idx("removal", "RAKF")
#idx("removal", "webroot")
The UCLIN job and the scratch job do not touch these. They are yours.

*The procedure.* Delete the member #cmd("HTTPD") from the procedure library
that you copied it to, for example #cmd("SYS2.PROCLIB(HTTPD)").

*The Parmlib member.* Delete the member that the procedure names in its symbol
#cmd("M") (#cmd("HTTPPRM0") in the sample) from the data set that its symbol
#cmd("D") names. The _HTTPD Reference_ shows the procedure in "The Started Task
and the Package", section "The Procedure". Keep a copy if you want to look at
your routes again later.

*The RAKF entries.* The user of the started task (#cmd("HTTPD") in the sample
procedure) is in the RAKF user table. The routes with #cmd("RES=") can have
profiles. @ug-security shows the definitions that HTTPD needs. Take care in
this step: remove the HTTPD user only if no other product uses it, and remove a
profile only if no other product uses it. A profile of a route can belong to a
server module of another product, for example mvsMF.

With RAKF 2.0.0 or later, use the commands (@ug-install-rakfsetup), for example
#cmd("DELUSER HTTPD") for the user and
#cmd("RDELETE HTTPD.ADMIN CLASS(FACILITY)") for a profile. With RAKF 1.2.x,
remove the lines from #cmd("USERS") and #cmd("PROFILES") in
#cmd("SYS1.SECURE.CNTL") by hand. Then reload with #cmd("S RAKFUSER") and
#cmd("S RAKFPROF") and look for #cmd("RAKFUIDS4  USER TABLE UPDATED") and
#cmd("RAKFPROF7  RAKF PROFILES UPDATED") before the next IPL.

*The document root disk.* The mount of #cmd("HTTPD.WEBROOT.UFS") belongs to
UFSD, not to HTTPD. Remove the #cmd("MOUNT") statement that names it from the
Parmlib member of UFSD. Unmount the disk or stop UFSD before you scratch the
data set (see the documentation of UFSD). Then scratch it with IDCAMS, as you
scratched the libraries.

#screen(```
  DELETE HTTPD.WEBROOT.UFS NONVSAM SCRATCH PURGE
```)

No SMP job removes the document root disk. The files that you put into it are
in it. Copy out what you want before you scratch it.

== Step 6: Check That It Is Gone <ug-remove-verify>

#idx("LISTCAT")
#idx("verify", "removal")
A return code says that a job ran. It does not say that the work happened.
Check the result in two places.

*SMP.* The #cmd("LIST") of step 3 is the check for the inventory. You can run
it again at any time. On a clean system every stanza answers "not found".

*The catalog.* List what is left under the high-level qualifier.

#screen(```
  LISTCAT LEVEL(HTTPD)
```)

This is the answer on the measured system, after the scratch job.

#screen(raw(read("../ex/ug-remove/after-listcat.txt")))

Neither #cmd("HTTPD.LINKLIB") nor #cmd("HTTPD.AHTTPLOD") is in the list. The
list still shows ten entries. Only #cmd("HTTPD.SAMPLIB") is a data set of the
package, and step 4 left it in place on purpose. The other nine are not data
sets that the package creates, and this chapter does not touch them. On your
system, check each remaining name before you scratch it. Expect
#cmd("HTTPD.WEBROOT.UFS") and #cmd("HTTPD.SAMPLIB") in the list until you
scratch them yourself.

== Running the Job Twice <ug-remove-again>

The job can run again. On a system where no id is left, the #cmd("UCLIN") step
ends with return code 8 for the missing entries and writes no #cmd("HMA2550"),
and the #cmd("LIST") gives the same answer. After the removal no zone holds the
id, so the same release can be installed again.

== What Changes for HTTPD 4.5.0 <ug-remove-45>

#idx("THTP450")
HTTPD 4.5.0 has the FMID #cmd("THTP450") and deletes #cmd("THTP440"). The job
above is the 4.4.0 job. For 4.5.0, make these changes in both zones.

- Add one block for #cmd("THTP450") to each zone. It has four lines:
  #cmd("UCLIN CDS .") (#cmd("UCLIN ACDS .") in the ACDS),
  #cmd("DEL SYSMOD(THTP450) ."), #cmd("ENDUCL .") and #cmd("RESETRC .").
- In the five #cmd("DEL SYSMOD(THTP440) MOD(...)") blocks, name #cmd("THTP450")
  in place of #cmd("THTP440"). The modules of a 4.5.0 system belong to the
  newest FMID. The block #cmd("DEL SYSMOD(THTP440) .") stays.
- Add #cmd("LIST CDS SYSMOD(THTP450) .") and
  #cmd("LIST ACDS SYSMOD(THTP450) .") to the #cmd("LIST") step.

*What was measured.* The 4.5.0 form of the job has 37 #cmd("DEL") statements.
It was run on a TK5 system that held #cmd("THTP450"), #cmd("THTP440"), #cmd("THTP430") and
#cmd("THTP420"). The #cmd("UCLIN") step ended with return code 8, from four
#cmd("HMA2532") for #cmd("THTP400") and #cmd("THTP410"), two for each. 33
statements ended with #cmd("HMA2550"), and there was no #cmd("HMA2293"). The
#cmd("LIST") step ended with return code 4, and all six ids were not found in
the CDS and in the ACDS. After the scratch of the two libraries, the install of
a package build of 4.5.0 (@ug-install) ran without an error.

The next four sections are for HTTPD 4.5.1, 4.6.0, 4.7.0 and 4.7.1.

== What Changes for HTTPD 4.5.1 <ug-remove-451>

#idx("THTP451")
HTTPD 4.5.1 has the FMID #cmd("THTP451") and deletes #cmd("THTP450"). The job of
@ug-remove-45 is the 4.5.0 job. For 4.5.1, make these changes in both zones.

- Add one block for #cmd("THTP451") to each zone, with the four lines of the
  block for #cmd("THTP450"), and put it ahead of the block
  #cmd("DEL SYSMOD(THTP450) .").
- Add five #cmd("DEL SYSMOD(THTP451) MOD(...)") blocks, ahead of the five blocks
  that name #cmd("THTP450"), and keep those five. The modules of a 4.5.1 system
  belong to #cmd("THTP451"), and those of a 4.5.0 system to #cmd("THTP450"). The
  job names both, so that you need not know which release the system holds.
- Add #cmd("LIST CDS SYSMOD(THTP451) .") and
  #cmd("LIST ACDS SYSMOD(THTP451) .") to the #cmd("LIST") step, each ahead of the
  #cmd("THTP450") statement of its zone.

The job has 49 #cmd("DEL") statements then, 27 against the CDS and 22 against
the ACDS, and the #cmd("LIST") step has fourteen statements.

*What was measured.* The 4.5.1 form of the job was run on an MVS/CE system with
SMP 4 (#cmd("HMASMP LVL 04.48")). The system held the released #cmd("THTP450")
with its five modules, and the marks of #cmd("THTP440") and #cmd("THTP430"). It
had been brought there by installing the 4.4.0 package and then the 4.5.0
package. It held no entry for #cmd("THTP451"), #cmd("THTP420"),
#cmd("THTP410") or #cmd("THTP400"). The #cmd("UCLIN") step ended with return code
8\. 31 statements ended with #cmd("HMA2550"), and 18 ended with #cmd("HMA2532")
and #cmd("HMA2560"), nine in each zone: the five
#cmd("DEL SYSMOD(THTP451) MOD(...)") blocks, #cmd("DEL SYSMOD(THTP451)"), and
the blocks for #cmd("THTP420"), #cmd("THTP410") and #cmd("THTP400"). There was no
#cmd("HMA2293"). The #cmd("LIST") step ended with return code 4, and all 14
statements answered "not found". #cmd("LIST CDS MOD(...)"),
#cmd("LIST CDS LMOD(...)") and #cmd("LIST ACDS MOD(...)") for the five modules
answered "not found" as well. On this system the #cmd("THTP450") blocks did the
work and the #cmd("THTP451") blocks found nothing.

*A system that holds THTP451.* The 4.5.1 form of the job was run on a TK5
system that held #cmd("THTP451"), installed from the package of 4.5.1 as an
upgrade from 4.5.0. The modules belong to #cmd("THTP451") and #cmd("THTP450") is
a mark, so the five #cmd("DEL SYSMOD(THTP450) MOD(...)") blocks of each zone are
the ones that find nothing, ten in all. They do not end with #cmd("HMA2532")
like the blocks of the system above. SMP writes #cmd("HMA3572") for them, as it
does for a mark that lists no module (@ug-remove-dev). The #cmd("UCLIN") step
ended with return code 8 and the #cmd("LIST") step with return code 4. The job
reported #cmd("HMA2550") 35 times, #cmd("HMA2532") 4 times and #cmd("HMA3572")
10 times, and there was no #cmd("HMA2293"). All 14 #cmd("LIST") statements of
the job and all 15 statements for the modules and load modules answered "not
found", so the removal was complete. Scratching the libraries, allocating them
again and installing the same package ended with return code 0000 in every step,
with ten #cmd("HMA2380") lines and the banner of 4.5.1, and #cmd("THTP450") was a
mark again.

*What was not measured.* A system at 4.4.0 or older was not run. Its modules belong to an FMID that no
#cmd("MOD") block names, and whether the #cmd("DEL MOD") and
#cmd("DEL SYSMOD") statements remove them cleanly is not known.

The next three sections are for HTTPD 4.6.0, 4.7.0 and 4.7.1. The sections
after them are about
#cmd("RESTORE") and #cmd("REJECT"), and about the case where a system holds an
FMID that the job does not name, because a development build put it there.

== What Changes for HTTPD 4.6.0 <ug-remove-46>

#idx("THTP460")
HTTPD 4.6.0 has the FMID #cmd("THTP460") and deletes #cmd("THTP451") and
#cmd("THTP450"). The job of @ug-remove-451 is the 4.5.1 job. For 4.6.0, make
these changes in both zones.

- Add one block for #cmd("THTP460") to each zone, with the four lines of the
  block for #cmd("THTP451"), and put it ahead of the block
  #cmd("DEL SYSMOD(THTP451) .").
- Add five #cmd("DEL SYSMOD(THTP460) MOD(...)") blocks, ahead of the five blocks
  that name #cmd("THTP451"), and keep those and the five that name
  #cmd("THTP450").
- Add #cmd("LIST CDS SYSMOD(THTP460) .") and
  #cmd("LIST ACDS SYSMOD(THTP460) .") to the #cmd("LIST") step, each ahead of the
  #cmd("THTP451") statement of its zone.

The job has 61 #cmd("DEL") statements then, 33 against the CDS and 28 against
the ACDS, and the #cmd("LIST") step has sixteen statements.

*What was measured.* The 4.6.0 form of the job was run on two TK5 systems with
SMP 4 (#cmd("HMASMP LVL 04.48")). On both, the #cmd("UCLIN") step ended with
return code 8 and the #cmd("LIST") step with return code 4, there was no
#cmd("HMA2293"), all 16 #cmd("LIST") statements answered "not found", and so did
all 15 statements for the modules and load modules.

- A system that took 4.6.0 as its first install, accepted: 31 statements ended
  with #cmd("HMA2550"), 10 with #cmd("HMA2532") (the ids #cmd("THTP400") to
  #cmd("THTP440"), which it never held) and 20 with #cmd("HMA3572") (the
  #cmd("DEL SYSMOD ... MOD") blocks of the two marks, #cmd("THTP451") and
  #cmd("THTP450"), in both zones).
- A system that had been upgraded from 4.3.0 release by release to 4.6.0: 37
  statements ended with #cmd("HMA2550"), 4 with #cmd("HMA2532")
  (#cmd("THTP400") and #cmd("THTP410") in each zone) and 20 with
  #cmd("HMA3572").

On the upgraded system, the two libraries were then scratched and allocated
again, and the released package of 4.5.0 installed with return code 0000 in
every step.

The 4.6.0 form was not run on a system whose modules belong to 4.5.1 or 4.5.0.
The blocks for #cmd("THTP451") and #cmd("THTP450") are those of the 4.5.1
form.

== What Changes for HTTPD 4.7.0 <ug-remove-47>

#idx("THTP470")
HTTPD 4.7.0 has the FMID #cmd("THTP470") and deletes #cmd("THTP460"). The job of
@ug-remove-46 is the 4.6.0 job. For 4.7.0, make these changes in both zones.

- Add one block for #cmd("THTP470") to each zone, with the four lines of the
  block for #cmd("THTP460"), and put it ahead of the block
  #cmd("DEL SYSMOD(THTP460) .").
- Add five #cmd("DEL SYSMOD(THTP470) MOD(...)") blocks, ahead of the five blocks
  that name #cmd("THTP460"), and keep those and the ten that name
  #cmd("THTP451") and #cmd("THTP450").
- Add #cmd("LIST CDS SYSMOD(THTP470) .") and
  #cmd("LIST ACDS SYSMOD(THTP470) .") to the #cmd("LIST") step, each ahead of the
  #cmd("THTP460") statement of its zone.

The job has 73 #cmd("DEL") statements then, 39 against the CDS and 34 against
the ACDS, and the #cmd("LIST") step has eighteen statements. The README of the
installation package prints the job in full.

*What was measured.* The 4.7.0 form of the job was run on two TK5 systems with
SMP 4 (#cmd("HMASMP LVL 04.48")). On both, the #cmd("UCLIN") step ended with
return code 8 and the #cmd("LIST") step with return code 4, there was no
#cmd("HMA2293"), all 18 #cmd("LIST") statements answered "not found", and so did
all 15 statements for the modules and load modules.

- A system that took 4.7.0 as its first install, accepted: 29 statements ended
  with #cmd("HMA2550"), 34 with #cmd("HMA2532") and 10 with #cmd("HMA3572"). The
  34 name what the system never held: the ids from #cmd("THTP400") to
  #cmd("THTP451"), and the #cmd("DEL SYSMOD ... MOD") blocks of #cmd("THTP451")
  and #cmd("THTP450"), in both zones. The 10 are the
  #cmd("DEL SYSMOD(THTP460) MOD(...)") blocks of the mark.
- A system that had taken 4.6.0 as its first install and was then upgraded to
  4.7.0, accepted: 33 statements ended with #cmd("HMA2550"), 10 with
  #cmd("HMA2532") (#cmd("THTP400") to #cmd("THTP440") in each zone) and 30 with
  #cmd("HMA3572") (the #cmd("DEL SYSMOD ... MOD") blocks of the marks
  #cmd("THTP460"), #cmd("THTP451") and #cmd("THTP450"), in both zones).

The 4.7.0 form was not run on a system whose modules belong to 4.6.0 or to an
earlier release.

== What Changes for HTTPD 4.7.1 <ug-remove-471>

#idx("THTP471")
HTTPD 4.7.1 has the FMID #cmd("THTP471") and deletes #cmd("THTP470") and
#cmd("THTP460"). The job of @ug-remove-47 is the 4.7.0 job. For 4.7.1, make these
changes in both zones.

- Add one block for #cmd("THTP471") to each zone, with the four lines of the
  block for #cmd("THTP470"), and put it ahead of the block
  #cmd("DEL SYSMOD(THTP470) .").
- Add five #cmd("DEL SYSMOD(THTP471) MOD(...)") blocks, ahead of the five blocks
  that name #cmd("THTP470"), and keep the other #cmd("MOD") blocks.
- Add #cmd("LIST CDS SYSMOD(THTP471) .") and
  #cmd("LIST ACDS SYSMOD(THTP471) .") to the #cmd("LIST") step, each ahead of the
  #cmd("THTP470") statement of its zone.

The job has 85 #cmd("DEL") statements then, 45 against the CDS and 40 against
the ACDS, and the #cmd("LIST") step has twenty statements. The README of the
installation package prints the job in full. The 4.7.1 form of the job was not
run.

== RESTORE and REJECT <ug-remove-restore>

#idx("RESTORE")
#idx("REJECT")
Once the accept job has run, SMP refuses both commands. This was measured on
a TK5 system after the accept job of the 4.7.0 package. The job names no
#cmd("HTTPLOAD") statement, because the accept job scratched that library, and
a statement that names it ends the job in a JCL error before SMP starts. For
4.7.1, name #cmd("THTP471") where the jobs of this section name
#cmd("THTP470").

#screen(```
//HTTPDRST JOB (SYS),'HTTPD RESTORE',
//             CLASS=A,MSGCLASS=H,MSGLEVEL=(1,1),
//             REGION=4096K
//RESTORE EXEC SMPAPP
//HMASMP.HTPLINK  DD  DISP=SHR,DSN=HTTPD.LINKLIB
//HMASMP.AHTTPLOD DD  DISP=SHR,DSN=HTTPD.AHTTPLOD
//SMPCNTL  DD  *
 RESTORE S(THTP470) DIS(WRITE) .
/*
```)

#screen(raw(read("../ex/ug-remove/restore-accepted.txt")))

The return code is 12, and #cmd("HMA2452") says why: the function was accepted.
Nothing is changed. A #cmd("REJECT") is refused as well, with
#cmd("HMA2462"): accepting removed the SYSMOD from the SMP library of received
SYSMODs, which #cmd("REJECT") works from.

#screen(raw(read("../ex/ug-remove/reject-twice.txt")))

=== Between the install job and the accept job <ug-remove-applied>

#idx("applied, not accepted")
After the install job and before the accept job the function is applied and
not accepted, and SMP still offers more than #cmd("UCLIN"), with a catch each
way.

*#cmd("RESTORE") works on a first installation.* With the job above, plus the
statement #cmd("//HMASMP.HTTPLOAD DD DISP=SHR,DSN=HTTPD.HTTPLOAD") (the staging
library exists), it ends with 0 and takes the five modules out of
#cmd("HTTPD.LINKLIB"):

#screen(raw(read("../ex/ug-remove/restore-applied-first.txt")))

The function is gone from the target zone and from the SMP library of received
SYSMODs, so a #cmd("REJECT") afterwards has nothing to do and you need none.
The libraries stay. The install job can be submitted again as it is, and its
#cmd("DELOLD") step scratches the staging library and the sample library first.
An accept job submitted after the #cmd("RESTORE") stops in its #cmd("GUARD"):
the step ends with 4, #cmd("NOTAPPL") ends the job with 8, and nothing is
accepted (@ug-install-accept).

*#cmd("RESTORE") is refused on an upgrade.* With the previous release already
accepted, the same job ends with 12 and changes nothing:

#screen(raw(read("../ex/ug-remove/restore-applied-upgrade.txt")))

The new level deletes the old one, and SMP will not undo that. The new level
cannot be taken out through SMP with the old one put back. The way out is the
#cmd("UCLIN") job of this chapter, and then an installation of the release you
want.

*Do not #cmd("REJECT") between the two jobs.* It is not refused. It ends with 4
and #cmd("HMA4081 SYSMOD THTP470 NOT APPLIED OR NOT ACCEPTED"), and it deletes
the SYSMOD from the SMP library of received SYSMODs while the target zone
still holds it as applied:

#screen(raw(read("../ex/ug-remove/reject-applied.txt")))

The accept job then fails. #cmd("GUARD") still ends with 0, because the
function is applied, and #cmd("ACCEPT") ends with 12, because SMP cannot find
the SYSMOD any more. #cmd("CLEANUP") does not run.

#screen(raw(read("../ex/ug-remove/accept-after-reject.txt")))

A second #cmd("REJECT") answers with #cmd("HMA2462"), as in the capture above.
The way out is the #cmd("UCLIN") job and a fresh install job. It was run on a
first install with the 4.7.0 form of the job (@ug-remove-47): the
#cmd("UCLIN") step ended with 8 and the #cmd("LIST") step with 4, and after the
scratch of the libraries the allocation job, the install job and the accept job
ran through.

*The #cmd("UCLIN") job works on an upgrade that is applied and not accepted,
too.* The 4.5.1 form of the job ran on a TK5 system that held #cmd("THTP451") applied over an accepted
#cmd("THTP450"). The #cmd("UCLIN") step ended with return code 8: 30 statements
ended with #cmd("HMA2550"), 14 with #cmd("HMA2532"), and five with
#cmd("HMA3572"): the five #cmd("DEL SYSMOD(THTP450) MOD(...)") blocks of the
target zone, where #cmd("THTP450") is only a mark. The distribution zone still
held #cmd("THTP450") with its modules, so its blocks worked. There was no
#cmd("HMA2293"). The #cmd("LIST") step ended with return code 4. Then scratch
the libraries as step 4 says, including #cmd("HTTPD.HTTPLOAD"), which the
accept job would have scratched.

== A Development Build with a Later FMID <ug-remove-dev>

#idx("development build")
#idx("THTP450", "development build")
A development build of the source tree is packaged under the FMID of the
release that the tree is heading for. A build of 4.5.0-dev carries
#cmd("THTP450"), a build of 4.5.1-dev #cmd("THTP451"), a build of 4.6.0-dev
#cmd("THTP460") and a build of 4.7.0-dev #cmd("THTP470"). The job of
@ug-remove-471 names all four, and #cmd("THTP471") as well, so run the job that
the README of the installation package prints. A development build under #cmd("THTP451"),
#cmd("THTP460") or #cmd("THTP470") is covered by the same blocks as the release
of that id, and that was not run.

A development build of a later release carries a later id, which that job does
not name. If you installed such a package with SMP, the rest of this section is
for you.

*How to read the ids in this section.* The sessions were measured before 4.5.0
was released. They used the job of @ug-remove-uclin on systems that held the
development build #cmd("THTP450"). For a development build of a later release,
read #cmd("THTP450") below as the id of that build and #cmd("THTP440") as
#cmd("THTP471"). This reading was not measured.

*What the job does on such a system.* The sessions of this section were
measured with SMP 4 (#cmd("HMASMP LVL 04.48")) on two systems. The TK5 system
held 4.3.0 and 4.4.0, installed by SMP, before the development build was
installed over them. The MVS/CE system was fresh. On both, the job of the
4.4.0 chapter ends with condition code 8, and it removes the modules but not the
development build. The five #cmd("DEL SYSMOD(THTP440) MOD(...)") blocks of each
zone fail, because on such a system #cmd("THTP440") is only a mark with
#cmd("DELBY") naming #cmd("THTP450") and lists no modules.

#screen(raw(read("../ex/ug-remove/dev-old-job-del.txt")))

The #cmd("DEL MOD") and #cmd("DEL LMOD") blocks end with #cmd("HMA2550"). The
module entries are gone from both zones, and so are the ids that the job names
and the system held. #cmd("THTP450") stays in both zones, and its #cmd("MOD")
list still names the five modules, whose entries no longer exist. The
libraries are not touched. #cmd("LIST CDS MOD(...)") now answers that the
module is not found, so the modules look free, and only the function itself
shows what is left. This is the TK5 system, without the page headers of the
listing.

#screen(raw(read("../ex/ug-remove/dev-thtp450-stanza.txt")))

*Why the leftover matters.* The install job of the 4.4.0 package receives the
SYSMOD, and then #cmd("APPLY") and #cmd("ACCEPT") both end with return code 12.
Nothing is installed. The cause is the mark: after the development build,
#cmd("THTP440") is a function that #cmd("THTP450") deleted. The server still
starts, and it prints the banner of the development build. This is the control
run on the TK5 system: the 4.4.0 package installed over the development build,
with no removal in between.

#screen(raw(read("../ex/ug-remove/dev-control-apply.txt")))

*Find out which id the system carries.* Run this under the SMP procedure of
your system (#cmd("SMPAPP") on TK5).

#screen(```
  //HTTPDLST JOB (SYS),'HTTPD LIST',
  //             CLASS=A,MSGCLASS=H,MSGLEVEL=(1,1),
  //             REGION=4096K
  //LISTM   EXEC SMPAPP
  //SMPCNTL  DD  *
   LIST CDS MOD(HTTPD) .
  /*
  //
```)

This is the answer of the TK5 system with the development build, without the
page headers.

#screen(raw(read("../ex/ug-remove/dev-list-mod.txt")))

#cmd("FMID = THTP471") is the release 4.7.1, and #cmd("FMID = THTP470"),
#cmd("THTP460"), #cmd("THTP451") or #cmd("THTP450") is an earlier release or a
development build that carries its id. The job of @ug-remove-471 names all five.
An id later than #cmd("THTP471") means that you are in the right section. #cmd("THTP400"),
#cmd("THTP410"),
#cmd("THTP420"), #cmd("THTP430") and #cmd("THTP440") are releases that the job
removes, and this section is not yours either. Only #cmd("THTP450") has been
measured as a development build, and an id later than #cmd("THTP471") was not
run. A package that was built with a throwaway id of its own is the same case
with another name, and that was not measured. Read your id wherever this
section says #cmd("THTP450").

*Change the job in three places*, in both zones. They are the changes of
@ug-remove-45, with the placement that the measured job had.

+ Add a block for #cmd("THTP450"): #cmd("UCLIN CDS .") (#cmd("UCLIN ACDS .") in
  the ACDS), #cmd("DEL SYSMOD(THTP450) ."), #cmd("ENDUCL .") and
  #cmd("RESETRC ."). Put it ahead of the block #cmd("DEL SYSMOD(THTP440) .").
  Each zone has one more block then. The job as printed for 4.4.0 grew from 35
  to 37 #cmd("DEL") statements, 21 against the CDS and 16 against the ACDS. For
  a later release the job of @ug-remove-47 grows from 73 to 75, 40 against the
  CDS and 35 against the ACDS.
+ In the five #cmd("DEL SYSMOD(THTP440) MOD(...)") blocks, name #cmd("THTP450")
  in place of #cmd("THTP440"). The modules of such a system belong to the newest
  id. The block #cmd("DEL SYSMOD(THTP440) .") stays.
+ Add #cmd("LIST CDS SYSMOD(THTP450) .") and #cmd("LIST ACDS SYSMOD(THTP450) .")
  to the #cmd("LIST") step, each ahead of the #cmd("THTP440") statement of its
  zone. The step has twelve statements then, twenty for a later release.

*What the changed job does.* It was measured on the two systems above and in
four further runs. Every statement that names #cmd("THTP450") ends with
#cmd("HMA2550"), in both zones: the ten #cmd("DEL SYSMOD(THTP450) MOD(...)")
blocks and the two #cmd("DEL SYSMOD(THTP450)"). The #cmd("UCLIN") step still
ends with condition code 8 whenever the job names an id that the system does
not hold, as @ug-remove-rc describes. How many such ids there are depends on the
marks the system carries. The runs gave four (#cmd("THTP410") and
#cmd("THTP400") in each zone) on TK5 after 4.3.0, 4.4.0 and the development
build, six on MVS/CE with 4.4.0 before the development build, and eight on
fresh systems. Because of #cmd("RESETRC .") the job runs to its end in every
case. Do not wait for condition code 0. The #cmd("LIST") is the result: all
twelve statements answer that the id is not found, as in @ug-remove-list, and
the eleven #cmd("LIST") statements for modules and load modules do the same.
This is the first of the twelve, without the page headers.

#screen(raw(read("../ex/ug-remove/dev-list-after.txt")))

*The libraries still hold the development build.* #cmd("UCLIN") does not touch
them. On the TK5 system #cmd("HTTPD.LINKLIB") and #cmd("HTTPD.AHTTPLOD") each
still listed the five modules #cmd("ABEND0C1"), #cmd("HTTPD"), #cmd("HTTPDM"),
#cmd("HTTPDMTT") and #cmd("HTTPDSRV") after the job. If you install a release
next, do not scratch the libraries and do not run the allocation job. Run the
install job of the release package. If you only remove HTTPD, go on with
@ug-remove-scratch. That step scratches those two libraries and not
#cmd("HTTPD.DEV.LINKLIB"), which is yours to scratch, and it was not run after
a development build.

*Installing a release afterwards.* Measured with the 4.4.0 package on both
systems, after the changed job and without the allocation job. Every step of
the install job ended with condition code 0, #cmd("APPLY") included.
#cmd("APPLY") reported ten #cmd("HMA2380") lines, one for each of the five
modules in each of the two libraries. These are two of them. They show the DD
name #cmd("LINKLIB"), which releases up to 4.6.0 used. 4.7.0 reports
#cmd("HTPLINK").

#screen(raw(read("../ex/ug-remove/dev-copy-lines.txt")))

The #cmd("LIST") of the module then shows #cmd("FMID = THTP440") and
#cmd("RMID = THTP440"), and #cmd("THTP450") is not found. #cmd("THTP430") is
now a function with #cmd("DELBY = THTP440"), also on a system that never held
it. That mark is the release's own and not a leftover of the development build.
After the start, the console shows the release.

#screen(raw(read("../ex/ug-remove/dev-banner-release.txt")))

*A banner with #cmd("-DEV") after a successful install* means that the server
was loaded from another library. This is the banner of a development build, from
the start after the control run, where the install had failed.

#screen(raw(read("../ex/ug-remove/dev-banner-dev.txt")))

A development build is deployed to #cmd("HTTPD.DEV.LINKLIB") by default, and a
procedure whose #cmd("STEPLIB") names that library ahead of #cmd("HTTPD.LINKLIB")
loads the module from there. Neither the SMP deletion nor the install of the
release touches #cmd("HTTPD.DEV.LINKLIB"). Read the #cmd("STEPLIB") of your
procedure. If it names that library, take it out, or scratch the library when
you no longer need it, and start HTTPD again. This was not measured with HTTPD:
the development builds of the runs were installed from the SMP package.

#note[*What has not been measured.* The runs did not stop HTTPD before the
jobs (@ug-remove-stop), so the server ran while SMP replaced the modules, and
it was restarted after the install. A development build installed directly
over a system that holds 4.3.0 or older, and a system with a history older than
4.3.0, were not run, and neither were the steps that scratch the libraries
and finish the removal after a development build. The release install over a system that only the unchanged
job of @ug-remove-uclin has cleaned, with #cmd("THTP450") still in the
inventory, was not run either; the control run above is the nearest case.]
