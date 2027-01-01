#import "../bookmaster/bookmaster.typ": *

= Installing HTTPD <ug-install>

#idx("installation")
This chapter installs HTTPD on an MVS 3.8j system (TK4-, TK5, MVS/CE or a
Hercules build of your own) from the release package. The installation is done
by SMP Release 4, the SMP that comes with MVS 3.8j, not SMP/E. SMP keeps a
record of what was installed. So there is a defined way to replace it with the
next release (@ug-upgrade) and a defined way to take it out (@ug-remove).

#idx("THTP471")
This chapter installs HTTPD 4.7.1. Its FMID is #cmd("THTP471"), and it deletes
#cmd("THTP470") and #cmd("THTP460"). The captures and the control statements in
this chapter are those of 4.7.0: where they name #cmd("THTP470"), your release
names #cmd("THTP471"), and where its SYSMOD deletes #cmd("THTP460") only, yours
deletes #cmd("THTP470") as well. No session was captured with 4.7.1.

The captures in this chapter come from a first install of release 4.7.0 on a
TK5 system, with exceptions that the text names. The package was built from the
source of 4.7.0 before the release was published, so the build stamp in the
start-up banner is not the one of the published package
(@ug-install-start).

The captures of the upload, the submit, the allocation job, the install job,
the SMP lists and the accept job were taken on 2026-12-26 on a
throwaway TK5 Update 6 container (SMP 4, #cmd("HMASMP LVL 04.48")). UFSD had
been upgraded there to 2.0.0-rc1, the release candidate of UFSD 2.0, because
2.0.0 was not published yet. The #cmd("HTTPD.LINKLIB") that Update 6 comes with
was renamed first, so the system had no load library of HTTPD. Its
#cmd("HTTPD.SAMPLIB") was still there. The package was a test build of the 4.7.0 source by mbt 3.2.0 on a
workstation, with the FMID #cmd("THTP470") deleting #cmd("THTP460"). It was not the package
that the CI builds for the release, which did not exist yet. In that run every
step of the install job and of the accept job ended with return code 0000, the
APPLY and the ACCEPT each copied five modules, and the SMP record showed the
FMID #cmd("THTP470") as applied and then as accepted. The second run of the
accept job comes from the same container, after further installs. The capture of the
allocation job on a system that was still running HTTPD is older. It comes from
the one-job package of 4.5.1. The RAKF captures come from MVS/CE; the sessions
of #cmd("ADDUSER HTTPD") and #cmd("LISTUSER HTTPD") come from MVS/CE 4.1.2. Of the
captures of @ug-install-tk5u6, the SMP list comes from the run above. The
others come from a throwaway TK5 Update 6 container on 2026-12-25, with a test
package built from the development source of 4.6.0.

The start in @ug-install-start comes from a later build of the 4.7.0 source with
UFSD 2.0.0, on a TK5 Update 6 container that SMP had upgraded from the published
4.6.0.

The file names in your package carry the number of your release. The steps do
not change from one release to the next.

Report a problem as an issue at https://github.com/mvslovers/httpd/issues.
Add the two build stamps that HTTPD writes at the start (#cmd("HTTPD000I") and
#cmd("HTTPD005I"), @ug-install-start), the console messages and, for an
installation problem, the job output. Questions go to the Discord server of
the project.

The names of the data sets carry no version. #cmd("HTTPD.LINKLIB") is the same
name in every release. The #cmd("STEPLIB") of the procedure and an APF entry
are written once. The price is that two releases cannot be installed side by
side. An upgrade replaces what is there, and there is no way back to the
previous release once the accept job has run: it accepts the new level, and SMP
refuses a #cmd("RESTORE") of an accepted function. Until then the new level is
applied and not accepted, and that is the time to try it.

The installation is a sequence of tasks. Each one has a goal, what you type,
what comes back and what can go wrong:

+ Download the files of the release and check them
  (@ug-install-download).
+ Read what is in the package (@ug-install-files) and what the system needs
  (@ug-install-prereq).
+ Send the two XMIT files to MVS (@ug-install-upload).
+ Stop a running HTTPD, if there is one (@ug-install-stop).
+ On TK5 Update 6, set the shipped library aside (@ug-install-tk5u6).
+ Allocate the product data sets (@ug-install-alloc).
+ Edit and submit the install job (@ug-install-job), read the result
  (@ug-install-result) and verify the work (@ug-install-verify).
+ Put the procedure and the Parmlib member in place (@ug-install-proc).
+ Define the user and the profiles in RAKF (@ug-install-rakfsetup).
+ Put the webroot disk on the system and mount it (@ug-install-webroot).
+ Start HTTPD (@ug-install-start).
+ When you have tried it, accept the SYSMOD with the accept job
  (@ug-install-accept).

If SMP installed an older HTTPD on this system, do not use this chapter. Use
@ug-upgrade. TK5 Update 6 also has an HTTPD, but SMP did not install it: that is
a first installation, and this chapter is the right one (@ug-install-tk5u6).
The FMID of this release, #cmd("THTP471"), deletes #cmd("THTP470") and
#cmd("THTP460") (@ug-upgrade-hops).

== Downloading and Checking the Files <ug-install-download>

#idx("download")
#idx("checksum")
#idx("SHA256SUMS")
Goal: the files of the release are on your workstation, and they are the files
that the release holds.

The releases are on https://github.com/mvslovers/httpd/releases. For an
installation you need the package archive (@ug-install-files). From HTTPD 4.6.0
on, the file #cmd("SHA256SUMS") of a release holds the SHA-256 checksum of every
other file of the release: the package archives, the load XMIT, the library
archive and the two manuals.

Download #cmd("SHA256SUMS") into the same directory as the other files. If you
downloaded every file of the release, type in that directory:

#screen(```
sha256sum -c SHA256SUMS
```)

If you downloaded only some of the files, type:

#screen(```
sha256sum -c --ignore-missing SHA256SUMS
```)

The command answers with one line for each file that it checks: the name of the
file and #cmd("OK").

The command #cmd("sha256sum") is part of GNU coreutils, as on Linux.

*What can go wrong.* A file that is answered with #cmd("FAILED") is not the file
of the release. Download it again. A line with #cmd("FAILED open or read") names
a file that is not in the directory; #cmd("--ignore-missing") leaves such files
out.

Check the package archive before you unpack it. The files inside the archive
have no lines of their own: the checksum of the archive covers them.

== What Is in the Package <ug-install-files>

#idx("package", "contents")
The package is the archive #cmd("httpd-4.7.1-dist.zip") (or
#cmd("httpd-4.7.1-dist.tar.gz")). It has seven files. In their names, 4.7.1 is
the release. The webroot image has no version in its name.

#tab(caption: [The files of the installation package])[
  #table(columns: (2.7in, 1fr),
    [File], [What it is],
    [#cmd("README.md")], [The installation guide as a text file.],
    [#cmd("httpd-4.7.1-load.xmit")], [The five load modules, in a form that
      TSO RECEIVE reads. A little over 800,000 bytes.],
    [#cmd("httpd-4.7.1-samplib.xmit")], [The sample library: the procedure of
      the started task, a Parmlib member and the job that allocates the
      webroot disk. About 22,000 bytes.],
    [#cmd("httpd-4.7.1-alloc.jcl")], [Allocates the two libraries that SMP
      installs into. Run it once, on a system that has no HTTPD.],
    [#cmd("httpd-4.7.1-inst.jcl")], [The install job: TSO RECEIVE of both
      XMIT files, then SMP RECEIVE and APPLY. It ends after the APPLY.],
    [#cmd("httpd-4.7.1-accept.jcl")], [The accept job: SMP ACCEPT, then it
      scratches the staging library. You submit it when you have tried the
      product (@ug-install-accept).],
    [#cmd("httpd-webroot.img")], [The webroot disk: a 1 MB file system image
      of disk format 2 with the welcome page. It is not part of the SMP
      installation (@ug-install-webroot).],
  )
]

The load XMIT holds five load modules. Only the first is the server:

#tab(caption: [The load modules])[
  #table(columns: (1.3in, 1fr),
    [Module], [What it is],
    [#cmd("HTTPD")], [The server. It is the only module that the started task
      names.],
    [#cmd("HTTPDSRV")], [A display module for a browser. Route
      #cmd("/.dsrv").],
    [#cmd("HTTPDM")], [A display module for a terminal client. Route
      #cmd("/.dm").],
    [#cmd("HTTPDMTT")], [A display module for the master trace table. Route
      #cmd("/.dmtt").],
    [#cmd("ABEND0C1")], [A module that abends on purpose, for testing. Route
      #cmd("/.abend").],
  )
]

Nothing uses the last four until a #cmd("MOD=") line in the Parmlib member
names them, and the shipped member has those lines as comments. They are
diagnostic tools and need an #cmd("AUTH=") on the route. "The Display
Modules" in the _HTTPD Reference_ describes them.

The sample library holds three members:

#tab(caption: [The members of the sample library])[
  #table(columns: (1.3in, 1fr),
    [Member], [What it is],
    [#cmd("HTTPD")], [The procedure of the started task
      (@ug-install-proc).],
    [#cmd("HTTPPRM0")], [A Parmlib member to copy and edit.],
    [#cmd("HTTPWEBR")], [A job that allocates the data set for the webroot
      disk (@ug-install-webroot).],
  )
]

The installation creates these data sets. Their names are the same in every
release:

#tab(caption: [The data sets of the installation])[
  #table(columns: (1.9in, 1fr),
    [Data set], [Role],
    [#cmd("HTTPD.LINKLIB")], [The load library. SMP owns it. The
      #cmd("STEPLIB") of the procedure names it, and it can be on the APF
      list. Allocated by the allocation job.],
    [#cmd("HTTPD.AHTTPLOD")], [The distribution library: the copy that SMP
      keeps for the accepted level. Allocated by the allocation job, and filled
      by the accept job.],
    [#cmd("HTTPD.HTTPLOAD")], [The staging library. TSO RECEIVE creates it,
      SMP reads the modules from it, and the last step of the accept job
      scratches it. Until you submit the accept job it stays on the disk.],
    [#cmd("HTTPD.SAMPLIB")], [The sample library. TSO RECEIVE creates it. It
      is a plain library that SMP does not own.],
    [#cmd("HTTPD.WEBROOT.UFS")], [The webroot disk. The job #cmd("HTTPWEBR")
      allocates it. SMP does not own it, and no upgrade touches it.],
  )
]

== What You Need <ug-install-prereq>

#idx("prerequisites")
- MVS 3.8j on Hercules, with SMP 4 in working order: the procedures
  #cmd("SMPREC") and #cmd("SMPAPP") and the #cmd("SYS1.SMP*") data sets. They
  are there on TK4-, TK5 and MVS/CE as delivered.
- RAKF, for the logins (@ug-install-rakf). This one is not optional.
- UFSD, only if you want to serve static files (@ug-install-ufsd).
- mvsMF, only if you want the REST API that the shipped Parmlib member routes
  to (@ug-install-mvsmf).
- A user ID that may submit jobs, change the procedure library of the started
  tasks and change a PARMLIB.
- A way to send a file to the host in binary (@ug-install-upload).
- Disk space for the four data sets of SMP and TSO RECEIVE. The allocation job
  asks for 5 cylinders for each of the two libraries. The staging library is
  about the size of the load XMIT and goes away again at the end of the accept
  job.

=== UFSD Is Optional <ug-install-ufsd>

#idx("UFSD")
HTTPD serves static files from the file system of UFSD, and from nowhere
else. The setting #cmd("DOCROOT") names a path in that file system. Without
UFSD there is nothing to serve statically.

Nothing about the installation needs UFSD. The SYSMOD declares no
prerequisite. HTTPD does not contact UFSD when it starts and writes no message
about it. The server starts and listens, and every #cmd("MOD=") route works.
Only the requests for static files fail, and the first one of them writes a
warning:

#screen(```
HTTPD043W UFSD NOT REACHABLE OR A DIFFERENT LEVEL, FILES UNAVAILABLE
```)

HTTPD asks UFSD for a session when it looks for a file, and the warning says
that UFSD gave none. The usual cause is that UFSD does not run, or that it is
of the other line (see below). From the message the two cases look alike, and so they do to the client.
The request gets the status #cmd("503 Service Unavailable") and the body
#cmd("503 file system not available: UFSD not reachable or a different level"),
not a 404. HTTPD writes the warning at most once in 60 seconds, however many
requests come. It asks for a session again with each request, so the files are
served again as soon as UFSD runs, without a restart of HTTPD. That holds also
for a connection that stayed open while UFSD was stopped (@ug-static-noufsd).

Beware of one thing: #cmd("HTTPD001I") says #cmd("READY - SERVING /www") also
when UFSD is not there. The message names the document root and does not say
that the file system is there. If you want a server without static files, put
#cmd("UFS=0") in the Parmlib member. That skips the file system and the
warning, and every request for a file gets a 404 ("The HTTPPRM Keywords" in
the _HTTPD Reference_).

If you want static files, UFSD must run before HTTPD, as a started task of its
own. HTTPD 4.7 needs UFSD 2.0.0 or later, of the 2.x line. A release
candidate of 2.0.0 is below that minimum. UFSD 1.x does not work with it, and
the other way round: this HTTPD gets no session from a UFSD 1.x, and HTTPD
4.6.0 or earlier gets none from a UFSD 2.0. The build for UFSD 1.5.x is HTTPD
4.6.0. The _UFSD User's Guide_ installs UFSD.

The SYSMOD does not carry this minimum, because a prerequisite (#cmd("REQ")) of
SMP4 means one exact level: the level is yours to check. A UFSD 2.0 mounts disks
of format 2 only, and so the document root disk must be of that format
(@ug-install-webroot).

HTTPD writes #cmd("HTTPD044W UNABLE TO INITIALIZE FILE SYSTEM") when it cannot
get the storage for its file system handle at the start. The message does not
say anything about UFSD. A server that wrote it serves no file, and every
request for a file gets a 404.

=== mvsMF Is Optional <ug-install-mvsmf>

#idx("mvsMF")
The shipped Parmlib member has four active routes, and all of them go to the
server module #cmd("MVSMF"): #cmd("/zosmf/info"),
#cmd("/zosmf/services/authenticate"), #cmd("/zosmf/restconsoles/*") and
#cmd("/zosmf/*").

HTTPD loads a server module by name with the LINK SVC. The module must be in
the #cmd("STEPLIB") of the started task or in the link list. Install mvsMF
from its own package, which has its own guide, and put its library there. If
HTTPD does not find the module, a request for one of the four paths gets an
error response, and the console shows

#screen(```
HTTPD908E EXTERNAL PROGRAM MVSMF ...
```)

(the rest of the line says why). If you do not use mvsMF, comment out or
delete the four lines. Then no request reaches a module.

=== RAKF Is Required for Logins <ug-install-rakf>

#idx("RAKF")
HTTPD has no user database. A login with a user ID and a password is verified
by RAKF, and the access to a protected resource is checked against RAKF
profiles under the identity of the user who is logged in (@ug-security). The
started task itself also needs a user ID in RAKF (@ug-install-rakfsetup). On a
system without RAKF nobody can log in, and no setting turns that off.

RAKF needs valid tables, and loads them at the IPL. Check the tables before
the IPL (@ug-install-rakfsetup). What an invalid user table does depends on the
level of RAKF. With RAKF 1.2.x (TK5 before Update 6) the system accepts every
user ID. HTTPD 4.5.1 and later notice this at the start, write
#cmd("HTTPD042W") and refuse all logins (@ug-security-open). Install HTTPD
4.5.1 or later there. With RAKF 2.1.1 (TK5 Update 6) the system does not come
up (@ug-security-open).

=== Authority <ug-install-auth>

#idx("authorization")
#idx("APF")
The load module #cmd("HTTPD") is linked with AC(1), and the server needs
APF authorization, because without it the LINK SVC and the security calls are
not available. SMP copies the module and does not bind it again, so the
attribute stays. There are two ways to get the authorization.

*Through the APF list.* Put every library that the #cmd("STEPLIB") of the
procedure names into #cmd("SYS1.PARMLIB(IEAAPF00)"): #cmd("HTTPD.LINKLIB"), and
with it each library that is concatenated to it, for example
#cmd("MVSMF.LINKLIB") of mvsMF. A #cmd("STEPLIB") with one library that is not
in the list is not authorized at all. Each line has the data set name and the
volume serial, separated by a blank. The previous last line gets a trailing
comma. MVS 3.8j reads the APF list at the IPL only, and there is no dynamic
APF list on TK5, so the entry costs one IPL. The name of the library does
not change in later releases, so it costs only that one. The start shows

#screen(```
HTTPD002I AUTHORIZED BY LIBRARY (MODULE KEY 0)
```)

*Through RAKF.* RAKF supplies the SVC 244, and HTTPD calls it itself at the
start to get authorized. You need RAKF anyway. With RAKF 2, the group of the
user #cmd("HTTPD") also needs READ on the profile #cmd("SVC244")
(@ug-install-rakfsetup). The start shows

#screen(```
HTTPD002I AUTHORIZED BY SVC (MODULE KEY 8)
```)

The capture of @ug-install-start is this second case.

#idx("APF", "write access to the libraries")
An entry in the APF list covers the whole library, not only HTTPD. Any program
that is stored there with AC(1) runs authorized. Let only users whom you trust
write to the libraries in the list.

An APF entry on MVS 3.8j names the data set and the volume. The entry does
not only permit a volume, it dictates one. The allocation job puts
#cmd("HTTPD.LINKLIB") on the volume that its parameter #cmd("TGTVOL") names
(@ug-install-alloc). If that is not the volume of the entry, you get a library
that exists, holds the right module and is not authorized. Set #cmd("TGTVOL")
to the volume of the entry, on the #cmd("EXEC") statement at the end of the
allocation job:

#screen(```
//ALLOC   EXEC SMPALLOC,TGTVOL=your-apf-volume,DLBVOL=your-other-volume,
//             COND=(0,NE,CHECK)
```)

Nothing reports the mismatch, because HTTPD recovers from it: it falls back to
the SVC and comes up authorized. The only place where the two ways can be told
apart is #cmd("HTTPD002I"). So #cmd("AUTHORIZED BY SVC") on a system where you
added an APF entry is not a decision of the site but a symptom.

If neither way gives the authorization, the start writes

#screen(```
HTTPD012E HTTPD UNABLE TO DYNAMICALLY OBTAIN APF AUTHORIZATION
```)

The first word after the message number is the name of the program. There is
no #cmd("HTTPD002I"), and the step ends with a return code that is not zero.
"The Started Task and the Package" in the _HTTPD Reference_ has the whole
story of the authorization, also for the modules that run in the task.

== Sending the Two XMIT Files <ug-install-upload>

#idx("upload", "XMIT")
#idx("FTP")
Goal: the two XMIT files exist as data sets on the MVS system. Both are
sequential data sets with fixed blocks of 80 bytes (#cmd("RECFM=FB"),
#cmd("LRECL=80")), and both must arrive in binary. A text transfer changes
the bytes, and then TSO RECEIVE cannot read the file. The data set names are
your choice. The captures use #cmd("HERC01.HTTPD.LOAD.XMIT") and
#cmd("HERC01.HTTPD.SAMP.XMIT").

*By FTP.* If FTPD or another FTP server runs on the system, switch to
binary and send both files:

#screen(raw(read("../ex/ug-install/upload-ftp.txt")))

Read the capture from the top. After #cmd("binary") the server answers
#cmd("Representation type is Image"), which is the binary mode. Each
#cmd("put") ends with #cmd("250 Transfer completed successfully"). The byte
count must equal the size of the file on your disk. The listing at the end
shows the result on the host: #cmd("FB"), 80, a block size of 3120, and 19
tracks for the load XMIT. If the record format or the length is something
else, the transfer was not binary.

*By mvsMF and zowe.* If mvsMF runs, the zowe CLI can upload a file to a data
set in binary mode. If you upgrade, use FTP instead: mvsMF is the server that
you have to stop.

*By IND\$FILE.* A 3270 emulator with the IND\$FILE transfer can send the file in
binary, without line-end conversion. Allocate the data set first as
#cmd("FB") with a record length of 80, so that the label has the right
record format.

#note[Only the FTP route is captured in this book. The zowe and IND\$FILE
routes are described here without a session.]

*What can go wrong.* A text transfer, or a data set with another record format.
The RECEIVE step of the install job then fails. Send the file again in binary,
into a data set that does not yet exist.

== Stopping a Running HTTPD <ug-install-stop>

#idx("stop")
Goal: nothing has HTTPD's libraries open. Skip this task on a system where no
HTTPD runs. On TK5 Update 6 you need it, although the installation is a first
one.

A running HTTPD has #cmd("HTTPD.LINKLIB") open through its #cmd("STEPLIB"),
and the install job writes into it. A job that cannot get the library waits.
The console shows the wait, the stop and the end of the wait:

#screen(raw(read("../ex/ug-install/alloc-exists-console.txt")))

The first lines are the wait: #cmd("IEF861I") and #cmd("IEF863I") name the
data set that the job cannot get, and #cmd("IEF099I") says the job waits.
Stop HTTPD with #cmd("P HTTPD"). The job goes on as soon as the task has
ended.

The stop is a normal MVS stop. The message #cmd("HTTPD098I") starts it, the
threads end one by one (#cmd("HTTPD060I")), and #cmd("HTTPD416I") prints the
counters of the run. #cmd("HTTPD099I") says that the shutdown is complete,
and #cmd("$HASP395 HTTPD ENDED") is the line that tells you the address space
is gone. Wait for it before you go on. There is no
#cmd("F HTTPD,SHUTDOWN"), although the comments in the procedure still list it
("Console Commands" in the _HTTPD Reference_).

The capture is older than the two-job package. It shows the allocation job of
the one-job package of 4.5.1, run a second time on a system that already had
the libraries. The two-job package was not run against a running HTTPD, so
where exactly its jobs wait was not measured. Wait for #cmd("$HASP395 HTTPD ENDED") before you submit the install job in any case.

== Setting the Shipped HTTPD Aside on TK5 Update 6 <ug-install-tk5u6>

#idx("TK5 Update 6")
#idx("first installation")
Goal: the HTTPD that TK5 Update 6 comes with is out of the way, and the
installation can run as a first installation. Skip this task on every other
system.

Update 6 has HTTPD 4.5.1 installed, but not by SMP. A list of the SYSMOD and of
the load module finds nothing:

#screen(raw(read("../ex/ug-install/tk5u6-smp-list.txt")))

So this is not an upgrade, and @ug-upgrade does not apply. You install the
release that you want directly, without the releases in between.

#idx("UFSD", "upgrade")
*Upgrade UFSD to 2.0 first.* HTTPD 4.7 works with UFSD 2.0 only, and Update 6
comes with UFSD 1.5.2. Before the first step here, follow "TK5 Update 6" in
"Upgrading to UFSD 2.0.0" of the _UFSD User's Guide_. It stops HTTPD and
converts the webroot disk.

*The file requests of mvsMF stop working with this upgrade.* Update 6 comes
with mvsMF 1.4.1. With HTTPD 4.7.0 and UFSD 2.0, its data set and job requests
work, but a list of a directory answers with the status 404 and the read of a
file with 500. The file requests come back with mvsMF 1.6.0, which is built for
UFSD 2.0. If you cannot do without them, stay on UFSD 1.5.2 until you have it.

#tab(caption: [What TK5 Update 6 has, and what you do with it])[
  #table(columns: (2.4in, 1fr),
    [On the system], [What you do],
    [#cmd("HTTPD.LINKLIB"), the five load modules], [Rename it to
      #cmd("HTTPD.OLD.LINKLIB"), here.],
    [#cmd("HTTPD.SAMPLIB")], [Nothing. The install job replaces it
      (#cmd("DELOLD"), @ug-install-job). Rename it first if you changed a
      member.],
    [#cmd("SYS2.PROCLIB(HTTPD)")], [Keep it, see below.],
    [#cmd("SYS2.SYSINLIB(HTTPPRM0)")], [Keep it. It is the Parmlib member of
      this system.],
    [RAKF: user #cmd("HTTPD"), profile #cmd("MVSMF.CONSOLE")], [Keep them. Skip
      @ug-install-rakfsetup.],
    [#cmd("HTTPD.WEBROOT.UFS"), mounted at #cmd("/www")], [It is of format 1.
      The upgrade to UFSD 2.0 converts it (@ug-install-webroot).],
    [#cmd("MVSMF.LINKLIB")], [Leave it. It is the library of mvsMF.],
  )
]

*What you type.* First send the two XMIT files (@ug-install-upload) and stop the
server (@ug-install-stop). Then submit a job that renames the library with
IDCAMS:

#screen(```
//HTTPDREN JOB (SYS),'HTTPD RENAME',
//             CLASS=A,MSGCLASS=H,MSGLEVEL=(1,1),
//             REGION=4096K
//RENAME   EXEC PGM=IDCAMS
//SYSPRINT DD  SYSOUT=*
//SYSIN    DD  *
  ALTER HTTPD.LINKLIB NEWNAME(HTTPD.OLD.LINKLIB)
/*
```)

*What comes back.*

#screen(raw(read("../ex/ug-install/tk5u6-rename.txt")))

Now go on with @ug-install-alloc, with #cmd("TGTVOL=TK5RES") and
#cmd("DLBVOL=TK5DLB"), and with the install job (@ug-install-job). Every step of
the install job ends with 0000, the #cmd("APPLY") included: there is no previous
level for SMP to delete.

*Keep the procedure.* Do not copy the sample procedure over the one of Update 6.
That one has the library of mvsMF in its #cmd("STEPLIB") and takes the Parmlib
member from #cmd("SYS2.SYSINLIB") (shown without the comment lines):

#screen(```
//HTTPD    PROC M=HTTPPRM0,
//            D='SYS2.SYSINLIB',
//            STCUSER=HTTPD,
//            STCGRP=USER
//HTTPD    EXEC PGM=HTTPD,REGION=8M,TIME=1440,
//            PARM='STCUSER=&STCUSER STCGROUP=&STCGRP'
//STEPLIB  DD  DISP=SHR,DSN=HTTPD.LINKLIB
//         DD  DISP=SHR,DSN=MVSMF.LINKLIB
```)

The #cmd("STCGRP=USER") of that procedure only changes the group that the
message #cmd("HTTPD004I") shows. The server runs in the group of the entry of
the user #cmd("HTTPD") (@ug-install-rakfsetup).

The sample has neither the library of mvsMF nor that Parmlib data set. The
capture shows the sample procedure, copied to the
name #cmd("HTTPDNEW") and started twice, the second time with the Parmlib data
set of the system:

#screen(raw(read("../ex/ug-install/tk5u6-sample-proc.txt")))

The first start fails in the JCL, because TK5 has no #cmd("SYS2.PARMLIB"). The
second one runs, but without mvsMF: a request under #cmd("/zosmf/") gets 503.
The procedure that is on the system works unchanged with the new library.

Then start HTTPD (@ug-install-start), and accept the SYSMOD when you have tried
it (@ug-install-accept). Update 6 has no APF entry for HTTPD, so
#cmd("HTTPD002I") says #cmd("AUTHORIZED BY SVC").

*What can go wrong: the server is still running.* The allocation job then waits
with #cmd("IEF099I") until HTTPD has ended (@ug-install-stop).

*What can go wrong: you want the old server back.* HTTPD 4.5.1 works with UFSD
1.x only: on UFSD 2.0 it answers a page with the status 404. So UFSD goes back
to 1.5.2 as well (see "The Way Back to 1.5.2" in the _UFSD User's Guide_). As
long as #cmd("HTTPD.OLD.LINKLIB") exists, stop HTTPD, swap the two names, and
start HTTPD when UFSD 1.5.2 runs again. The swap:

#screen(raw(read("../ex/ug-install/tk5u6-back.txt")))

SMP still records the new release then. Rename the libraries back before you run
another SMP job for HTTPD.

== Allocating the Product Data Sets <ug-install-alloc>

#idx("allocation")
Goal: the two libraries that SMP installs into exist and are cataloged. Run
the allocation job #cmd("httpd-4.7.1-alloc.jcl") once, on a system that has no
HTTPD from SMP yet. It allocates a program library with undefined records
(#cmd("RECFM=U"), #cmd("BLKSIZE=15040")) for each of #cmd("HTTPD.LINKLIB") and
#cmd("HTTPD.AHTTPLOD"). Each has 5 cylinders as primary space, 2 as secondary
and 20 directory blocks. These two libraries are the data sets of this chapter
that SMP owns.

*Name the volumes.* The job allocates on the volumes that you name, never on
whatever #cmd("SYSDA") happens to pick. It is a procedure, #cmd("SMPALLOC"),
with two parameters:

#tab(caption: [The volume parameters of the allocation job])[
  #table(columns: (1.1in, 1fr, 1in),
    [Parameter], [Volume of], [Default],
    [#cmd("TGTVOL")], [#cmd("HTTPD.LINKLIB"), the library SMP installs into],
      [#cmd("MVSRES")],
    [#cmd("DLBVOL")], [#cmd("HTTPD.AHTTPLOD"), the distribution library that
      the accept job fills], [#cmd("SMP000")],
  )
]

The defaults are the volumes of an MVS/CE system, as the header of the job
says. On MVS/CE the job ran with the defaults, and both steps ended with 0000. *On TK5 write #cmd("TGTVOL=TK5RES") and
#cmd("DLBVOL=TK5DLB")*, on the #cmd("EXEC") statement at the end of the job:

#screen(```
//ALLOC   EXEC SMPALLOC,TGTVOL=TK5RES,DLBVOL=TK5DLB,COND=(0,NE,CHECK)
```)

Leave the #cmd("COND") as it is. On another system write the volumes that you
want the libraries on. If the library is to be on the APF list, #cmd("TGTVOL")
is the volume of the entry (@ug-install-auth). A volume that is not mounted
does not fail the job, it holds it: the console shows #cmd("IEF238D ... REPLY DEVICE NAME OR 'CANCEL'"). Reply #cmd("CANCEL"), correct the volume and submit
the job again. The header of the job says so; that case was not run here.

The job has two steps:

#tab(caption: [The steps of the allocation job])[
  #table(columns: (1.1in, 1fr),
    [Step], [What it does],
    [#cmd("CHECK")], [Looks in the catalog for both libraries. It ends with 0
      when neither exists, and with 8 when either does.],
    [#cmd("ALLOC")], [Allocates the two libraries. It runs only when
      #cmd("CHECK") ended with 0.],
  )
]

Submit the job. The step and its return code are in the job log:

#screen(raw(read("../ex/ug-install/alloc-joblog.txt")))

Both steps ended with #cmd("RC= 0000"). On a system without HTTPD libraries
the output of #cmd("CHECK") says that neither is in the catalog. That is the
answer the job wants:

#screen(raw(read("../ex/ug-install/alloc-check.txt")))

The system messages of the step #cmd("ALLOC") say where the data sets went:

#screen(raw(read("../ex/ug-install/alloc-sysmsg.txt")))

Read #cmd("IEF285I"). Both data sets are #cmd("CATALOGED"), and
#cmd("VOL SER NOS=") names the volumes you asked for. Write down the volume of
#cmd("HTTPD.LINKLIB") if you use the APF list.

*What can go wrong: the data set exists.* Run the job on a system that has the
names already, and #cmd("CHECK") finds them:

#screen(raw(read("../ex/ug-install/alloc-exists-check.txt")))

The step ends with 8, #cmd("ALLOC") is skipped, and nothing is allocated. The
job log and the system messages show it:

#screen(raw(read("../ex/ug-install/alloc-exists-joblog.txt")))

#screen(raw(read("../ex/ug-install/alloc-exists-sysmsg.txt")))

The job ends with return code 8. That is the right answer on a system that has
the libraries, and it is why an upgrade skips this task. If you never installed
HTTPD by SMP and the names exist, somebody else owns them (TK5 ships an HTTPD in
#cmd("HTTPD.LINKLIB")). SMP cannot replace what it does not own. On TK5
Update 6 follow @ug-install-tk5u6. For other such systems the installation guide
in the package, the file #cmd("README.md"), has the steps.

The job has no #cmd("DELETE") step on purpose. After the accept job the
distribution library holds the accepted copy of every module. A rerun that
scratched it would leave the SMP records saying "accepted" with an empty
library behind them, and nothing would tell you. If you must start over, cut
the FMID out with UCLIN (@ug-remove), and then delete the data sets by hand.
An accepted function cannot be rejected or restored.

*What can go wrong: SB37.* The space is in cylinders on purpose. A primary
in tracks reaches the 16-extent limit long before the volume is full, and the
abend that follows reads like a full volume.

== Editing and Submitting the Install Job <ug-install-job>

#idx("install job")
Goal: the install job runs with the names of your two XMIT data sets. Open
#cmd("httpd-4.7.1-inst.jcl"). The only lines that you have to change are the
two #cmd("RECEIVE") statements, in the steps #cmd("RECV1") and
#cmd("RECV2"). They name the data sets that you sent. The capture is the
difference between the shipped job and the edited one:

#screen(raw(read("../ex/ug-install/inst-jcl-edit.txt")))

Keep the rest. The job has six steps and ends after the APPLY:

#tab(caption: [The steps of the install job])[
  #table(columns: (1.1in, 1fr),
    [Step], [What it does],
    [#cmd("DELOLD")], [Deletes #cmd("HTTPD.HTTPLOAD") and
      #cmd("HTTPD.SAMPLIB"), the two targets of the next steps. TSO RECEIVE
      refuses to merge into an existing data set, and without this step the
      job would run only once.],
    [#cmd("RECV1")], [TSO RECEIVE of the load XMIT into
      #cmd("HTTPD.HTTPLOAD").],
    [#cmd("RECV2")], [TSO RECEIVE of the sample XMIT into
      #cmd("HTTPD.SAMPLIB").],
    [#cmd("RECV")], [SMP RECEIVE. The SYSMOD travels inside the job and
      goes into the SMP inventory.],
    [#cmd("APPLYCHK")], [SMP APPLY with CHECK: a dry run that changes
      nothing.],
    [#cmd("APPLY")], [SMP APPLY: copies the five modules into
      #cmd("HTTPD.LINKLIB").],
  )
]

The ACCEPT is not in this job. It is the accept job, which you submit when you
have tried the product (@ug-install-accept). Until then the function is
applied and not accepted, and the staging library #cmd("HTTPD.HTTPLOAD") stays
on the disk.

The steps depend on each other through condition codes. The step #cmd("RECV")
runs if #cmd("RECV2") ended with 0. #cmd("APPLYCHK") runs if #cmd("RECV")
ended with 0, and #cmd("APPLY") runs if #cmd("APPLYCHK") ended with 0. So the
apply does not start when the dry run found a problem.

The SYSMOD is part of the job as an inline data set, in a
#cmd("DD DATA,DLM=@@") statement. It is plain text, so there is no third file
to send and no third data set to allocate. The terminator is #cmd("@@") and
not the usual #cmd("/*"), because the SYSMOD contains statements that start
with #cmd("//") and a copy statement that ends with #cmd("/*").

The job carries a note at the step #cmd("APPLYCHK"), and it holds for the
#cmd("APPLY") and for the accept job as well: the DDs that override one of the
procedure #cmd("SMPAPP") must come before the DDs that the step adds. In the wrong order, SMP quietly uses the
data set of the procedure, and the messages still name the one you wanted. Do
not reorder those statements.

Submit the job. From a workstation, FTP can do it with the file type JES:

#screen(raw(read("../ex/ug-install/submit-ftp.txt")))

The command #cmd("quote site filetype=jes") switches the FTP server to job
submission. The #cmd("put") then sends the file to the internal reader of JES,
and the line #cmd("250-It is known to JES as JOBnnnnn") names the job. You can
also submit the job from TSO, from the mvsMF job API or from a card reader.
Under a minute later the job is done.

== Reading the Result <ug-install-result>

#idx("return code")
Goal: know whether the install job did its work. The step table is in the job
log, with the time of each step. The job ends after the APPLY, so there are six
steps, and on a first installation every one ends with #cmd("RC= 0000"):

#screen(raw(read("../ex/ug-install/inst-joblog.txt")))

The return codes mean this:

- *0000.* The step did what it says.
- *0004.* A warning. It is normal in one place: the #cmd("APPLY") step of an
  upgrade ends with 0004 (@ug-upgrade). A first installation ends with 0000
  in every step.
- *0008 or higher.* The step failed. The conditions stop the later steps, so
  the first step with a high code is the one to read.

The messages of every step are in the job output. The steps in order:

*DELOLD.* The step ends with 0000, although the capture looks like a failure:

#screen(raw(read("../ex/ug-install/inst-delold.txt")))

The first delete says #cmd("NOT DELETED") and ends with condition code 8,
because #cmd("HTTPD.HTTPLOAD") does not exist yet. The statement
#cmd("SET MAXCC=0") then makes the step end with 0. This is normal and not an
error. The second delete removed an old #cmd("HTTPD.SAMPLIB"), which this
system had from TK5 Update 6. On a system without one, it says
#cmd("NOT DELETED") too. Members that you edited in an old sample library are
gone with it.

*RECV1 and RECV2.* TSO RECEIVE unpacks an XMIT file into a data set:

#screen(raw(read("../ex/ug-install/inst-recv-load.txt")))

The line #cmd("Receive into 'HTTPD.HTTPLOAD' successful") is the one to
find. The name after #cmd("Receiving") is the name the XMIT had on the
machine where it was made, and it is not the name of your data set. The
sample library has the same shape:

#screen(raw(read("../ex/ug-install/inst-recv-samplib.txt")))

*RECV.* SMP reads the SYSMOD from the inline data set and stores it. The
output repeats the statements and ends with a return code. In it you see the
function #cmd("THTP470"), the statement
#cmd("++VER(Z038) DELETE(THTP460)"),
and one #cmd("++MOD") statement for each of the five modules.

#screen(raw(read("../ex/ug-install/inst-smp-receive.txt")))

*APPLYCHK.* The dry run. Its output has the same reports as the real run and
changes nothing.

*APPLY.* The real work. Look for the five #cmd("HMA2380") lines:

#screen(raw(read("../ex/ug-install/inst-smp-apply.txt")))

Each #cmd("HMA2380 COPY SUCCESSFUL") line names a module, the DD name of the
library, #cmd("HTPLINK"), and the SYSMOD, and ends with #cmd("RETURN CODE=00"). The five
lines are the proof that five modules were copied. The final line
#cmd("HMA2050 ... HIGHEST RETURN CODE IS 00") is only a summary. The copy is
done by IEBCOPY, which SMP starts. Its output lists the same members and says
how many tracks and directory blocks of the library are still unused:

#screen(raw(read("../ex/ug-install/inst-apply-iebcopy.txt")))

#idx("HTPLINK", "DD name")#idx("LINKLIB", "DD name")
*Two DD names for one library.* From 4.7.0, SMP installs
#cmd("HTTPD.LINKLIB") through the DD name #cmd("HTPLINK"). Releases up to 4.6.0
used #cmd("LINKLIB"), which in the SMP procedures is the DD of
#cmd("SYS1.LINKLIB"). SMP keeps the DD name with every module that it installs,
so it deletes the modules of 4.6.0 through #cmd("LINKLIB"). The jobs therefore
have both #cmd("//HMASMP.LINKLIB") and #cmd("//HMASMP.HTPLINK"), and both name
#cmd("HTTPD.LINKLIB"). Do not take one of them out. Without the
#cmd("LINKLIB") statement, an upgrade deletes the members with the five module
names in #cmd("SYS1.LINKLIB"), with the same messages and return codes as a
good run.

The job stops here. There is no #cmd("ACCEPT") and no #cmd("CLEANUP") in it.

The system of these captures had never had #cmd("THTP460") installed by SMP.
The report says #cmd("THTP460 DELETED") all the same: SMP lists the FMID that
the statement #cmd("++VER DELETE") names, whether or not the system holds it.
When the install job is done, the target zone of SMP holds it as a mark with
the line #cmd("DELBY = THTP470") (@ug-install-verify). The distribution zone
gets its mark from the accept job.

*Between the two jobs.* The function is received and applied, and not
accepted. This is the state in which you try the product:

#tab(caption: [The system after the install job and after the accept job])[
  #table(columns: (1.9in, 1fr, 1fr),
    [], [After the install job], [After the accept job],
    [#cmd("HTTPD.LINKLIB")], [The five new modules.], [The same.],
    [#cmd("HTTPD.AHTTPLOD")], [Empty on a first installation. On an upgrade
      it still holds the previous release.], [The modules of this release.],
    [#cmd("HTTPD.HTTPLOAD")], [There.], [Scratched.],
    [#cmd("HTTPD.SAMPLIB")], [There.], [There.],
    [#cmd("LIST CDS SYSMOD(THTP470)")], [#cmd("STATUS = REC  APP")],
      [#cmd("STATUS = REC  APP  ACC")],
    [#cmd("LIST ACDS SYSMOD(THTP470)")], [Not found.],
      [#cmd("STATUS = REC  APP  ACC  RGN")],
    [#cmd("RESTORE")], [Works on a first installation. Refused on an upgrade
      (#cmd("HMA2452")).], [Refused.],
    [#cmd("REJECT")], [Do not: it removes the SYSMOD from the SMP library of
      received SYSMODs, and the accept job then fails.], [Refused.],
  )
]

@ug-remove says what each of them does, with the captures of the messages.

== Verifying the Install <ug-install-verify>

#idx("verification")
Goal: prove that the modules are in the library and that SMP knows them. A
return code says that the job ran. It does not say that the work happened.

*The members of the library.* List the directory of #cmd("HTTPD.LINKLIB"). In
TSO, #cmd("LISTDS 'HTTPD.LINKLIB' MEMBERS") does it. The utility IEHLIST
prints more. Its output for the library of the capture:

#screen(raw(read("../ex/ug-install/verify-linklib-list.txt")))

There must be five members: #cmd("ABEND0C1"), #cmd("HTTPD"), #cmd("HTTPDM"),
#cmd("HTTPDMTT") and #cmd("HTTPDSRV"). The last line says that 19 of the 20
directory blocks are completely unused. The first line names the volume where
the library is.

*The SMP record.* Ask SMP for the SYSMOD and for one load module. The job is
the procedure #cmd("SMPAPP") with these control statements:

#screen(```
//LISTCDS  EXEC SMPAPP
//SMPCNTL  DD  *
 RESETRC .
 LIST CDS SYSMOD(THTP470) .
 LIST CDS LMOD(HTTPD) .
 LIST ACDS SYSMOD(THTP470) .
/*
```)

The output, for the state after the install job:

#screen(raw(read("../ex/ug-install/verify-smp-list.txt")))

Read the capture for five facts. The status is #cmd("REC  APP"): the SYSMOD
is received and applied, and not accepted yet. The line #cmd("DELETE VER(001)")
names the predecessor that the SYSMOD replaces. The line #cmd("MOD =") lists
the five modules. And #cmd("LASTUPD = THTP470") for the load module
#cmd("HTTPD"), with #cmd("SYSTEM LIBRARY = HTPLINK"), says that the module in
the load library comes from this level. The last list asks the distribution
zone, and the entry is not there: the list ends with return code 4 and names
#cmd("THTP470") among the entries that were not found. That is right until the
accept job has run (@ug-install-accept).

If the member list is short, or the status lacks #cmd("APP"), the install did
not do its work, whatever the return codes said.

*The predecessor.* The SYSMOD names #cmd("THTP460") as the FMID it deletes,
so SMP keeps a mark for it, also on a system that never had it. A list of
#cmd("SYSMOD(THTP460)") shows the type #cmd("FUNCTION") and the line
#cmd("DELBY = THTP470"), with no status and no modules. Ask for it in the CDS
with #cmd("LIST CDS SYSMOD(THTP460)") and in the ACDS with
#cmd("LIST ACDS SYSMOD(THTP460)"). After the install job the CDS has the mark
and the ACDS has not. After the accept job both zones have it. A mark is not a
sign of an old release on the system.

== The Procedure and the Parmlib Member <ug-install-proc>

#idx("procedure")
#idx("PARMLIB")
Goal: the procedure #cmd("HTTPD") is in a procedure library of the started
tasks, and a Parmlib member exists for it. The sample library has both. TK5
Update 6 has both already: keep them, and do not copy the samples over them
(@ug-install-tk5u6). Copy
the procedure with IEBGENER:

#screen(```
//COPY     EXEC PGM=IEBGENER
//SYSPRINT DD  SYSOUT=*
//SYSUT1   DD  DISP=SHR,DSN=HTTPD.SAMPLIB(HTTPD)
//SYSUT2   DD  DISP=SHR,DSN=SYS2.PROCLIB(HTTPD)
//SYSIN    DD  DUMMY
```)

#cmd("SYS2.PROCLIB") is an example. Use the procedure library of the started
tasks on your system. Copy #cmd("HTTPPRM0") the same way into the Parmlib.
In the shipped member all keywords are comments, except the four mvsMF routes
of @ug-install-mvsmf. Edit it for your system ("The HTTPPRM Keywords" in the
_HTTPD Reference_ describes every keyword, and @ug-config the way to choose
them).

The procedure starts with four symbolics:

#screen(```
//HTTPD    PROC M=HTTPPRM0,
//            D='SYS2.PARMLIB',
//            STCUSER=HTTPD,
//            STCGRP=STARTED
```)

#deflist(width: 1.0in,
  [#cmd("M")], [The member of the Parmlib. The default is #cmd("HTTPPRM0").
    Start with another member by #cmd("S HTTPD,M=HTTPPRM1").],
  [#cmd("D")], [The data set of the Parmlib. The default is
    #cmd("SYS2.PARMLIB"). Check that the data set named by D exists on your
    system. If you use another one, change the default in the procedure, or
    name the data set on every start with #cmd("S HTTPD,D='...'").],
  [#cmd("STCUSER")], [The user ID that the server logs on as at the start
    (@ug-install-rakfsetup).],
  [#cmd("STCGRP")], [The group that the server names at that logon. The
    server gets the group of the entry of the user, whatever this symbol says
    (@ug-install-rakfsetup). The name of the symbolic is #cmd("STCGRP"), but
    the keyword in the PARM is #cmd("STCGROUP"): a symbolic parameter name is
    at most 7 characters long.],
)

The program statement is

#screen(```
//HTTPD    EXEC PGM=HTTPD,REGION=8M,TIME=1440,
//            PARM='STCUSER=&STCUSER STCGROUP=&STCGRP'
```)

The #cmd("REGION=8M") is the stock value. Keep it. If module requests fail for
lack of storage, lower #cmd("MAXTASK"): "The Started Task and the Package" in the
_HTTPD Reference_ gives the sizes, and "Troubleshooting" the symptom.

The PARM is separated by blanks, not by commas. A #cmd("CONFIG=") in the PARM
is a leftover of an old release. It gives #cmd("HTTPD024W") and
#cmd("HTTPD024I"), and the server takes its configuration from the DD
#cmd("HTTPPRM") as usual.

*The data definitions.* The procedure ships with these DD statements:

#tab(caption: [The DD statements of the procedure])[
  #table(columns: (1.5in, 1fr),
    [DD], [Purpose],
    [#cmd("STEPLIB")], [#cmd("HTTPD.LINKLIB"). The load library of the server
      and of its modules. The package build writes the name into the
      procedure.],
    [#cmd("SYSUDUMP"), #cmd("SNAP")], [Dump output.],
    [#cmd("HTTPDERR"), #cmd("HTTPDOUT"), #cmd("HTTPDBG"), #cmd("HTTPSTAT")],
      [Output of the server, to the spool.],
    [#cmd("HTTPDIN")], [Dummy.],
    [#cmd("HTTPPRM")], [The Parmlib member: #cmd("DSN=&D(&M)"),
      #cmd("DISP=SHR"), #cmd("FREE=CLOSE").],
    [#cmd("HASPCKPT"), #cmd("HASPACE1")], [Comment lines. The JES2 checkpoint
      and the spool. Optional: see below.],
  )
]

Do not add the DDs #cmd("SYSPRINT"), #cmd("SYSTERM") and #cmd("SYSIN"). The
server refuses to start with them: #cmd("HTTPD014E"), #cmd("HTTPD015E") and
#cmd("HTTPD016E") name them. The messages #cmd("HTTPD017W"), #cmd("HTTPD018W")
and #cmd("HTTPD019W") report that #cmd("HTTPDOUT"), #cmd("HTTPDERR") or
#cmd("HTTPDIN") is missing, and they also stop the start. "Messages" in the
_HTTPD Reference_ lists them.

*HASPCKPT and HASPACE1.* HTTPD itself never opens them. They are for the
server modules. A module runs in the task of HTTPD and has no allocations of
its own, and the jobs API of mvsMF reads the JES2 checkpoint and spool in that
task. The shipped procedure has both statements as comment lines, and you
need them in two cases only:

- You run mvsMF 1.3.0 or earlier. It opens the two data sets by their DD names.
  Without the statements, a job list answers 500, and a request for one job by
  name and id answers 404 "job not found", a spool read included, although the
  job exists. The console shows
  #cmd("MVSMF201E UNABLE TO OPEN THE JES2 CHECKPOINT AND SPOOL DATA SETS").
- The JES2 of your system builds its data set names with a prefix other than
  #cmd("SYS1") (its #cmd("$DSNPRFX") value). From mvsMF 1.4.0 on, the jobs API
  allocates #cmd("SYS1.HASPCKPT") and #cmd("SYS1.HASPACE") itself when the
  procedure has no DD, and it looks only for these names.

In both cases, remove the two comment marks. The values in the shipped lines
(#cmd("UNIT=3350") with #cmd("VOL=SER=MVS000") and #cmd("VOL=SER=SPOOL1")) are
site values. Compare them with the JES2 procedure of your system before the
first start, and change them to what JES2 uses. With mvsMF 1.4.0 or later on a
system with the prefix #cmd("SYS1"), leave the lines as they are. A DD in the
procedure wins over the allocation, so active lines do no harm either.
"The JES2 data sets" in the _HTTPD Reference_ has the details.

*Missing HTTPPRM.* If the DD #cmd("HTTPPRM") does not exist, the server writes

#screen(```
HTTPD020W CANNOT OPEN DD:HTTPPRM -- USING DEFAULTS
```)

and starts with built-in defaults: port 8080 and no routes. A member that
opens and cannot be read to the end gives #cmd("HTTPD038E"), and the server
does not start.

== Defining the Users and Profiles in RAKF <ug-install-rakfsetup>

#idx("RAKF", "users and profiles")
Goal: RAKF knows the identity of the started task and the profiles that the
shipped routes name. This task has two parts, and the first matters more.

#idx("ADDUSER")#idx("ALTUSER")#idx("CONNECT")#idx("DELUSER")#idx("LISTUSER")
#idx("ADDSD")#idx("RDEFINE")#idx("PERMIT")#idx("RDELETE")#idx("LISTP")
*Use the RAKF commands, not an editor.* From RAKF 2.0.0 on, you change users
and profiles with the TSO commands of RAKF. Edit the members #cmd("USERS") and
#cmd("PROFILES") of #cmd("SYS1.SECURE.CNTL") by hand only with an older RAKF,
which has no such commands.

Which RAKF do you have? TK4- and TK5 before Update 6 have RAKF 1.2.x. MVS/CE
4.1.2 has RAKF 2.1.0. TK5 Update 6 has RAKF 2.1.1, with the user and the
profile of the shipped routes already defined: skip this task there
(@ug-install-tk5u6). One thing is left to do there: set your own password for
the user #cmd("HTTPD") with #cmd("ALTUSER HTTPD PASSWORD(password)"), run by a
user with the SPECIAL authority, and enter #cmd("S RAKFUSER")
(@ug-install-u6users tells how to run the command). For users of your own, see
there too. If you are not sure, run one of the commands: a RAKF without them answers
#cmd("IKJ56500I COMMAND ... NOT FOUND").

#tab(caption: [What you use, by level of RAKF])[
  #table(columns: (1.0in, 1fr, 1fr),
    [], [RAKF 1.2.x (TK4-, TK5 before Update 6)], [RAKF 2.0.0 or later],
    [Users], [Edit the member #cmd("USERS")], [#cmd("ADDUSER"),
      #cmd("ALTUSER"), #cmd("CONNECT"), #cmd("DELUSER")],
    [Profiles], [Edit the member #cmd("PROFILES")], [#cmd("ADDSD"),
      #cmd("RDEFINE"), #cmd("PERMIT"), #cmd("RDELETE")],
    [Show], [Read the members], [#cmd("LISTUSER"), #cmd("LISTP")],
    [Password], [In clear text in #cmd("USERS")], [Kept as a hash],
  )
]

The commands run in a TSO session or in a TSO batch job, under a user with the
SPECIAL authority who is connected to the group #cmd("RAKFADM"). The job has
this frame, with the commands behind #cmd("SYSTSIN"), each one starting in
column 1:

#screen(```
//RAKFCMD  JOB (1),'RAKF CMD',CLASS=A,MSGCLASS=H,GROUP=RAKFADM
//TSO      EXEC PGM=IKJEFT01,DYNAMNBR=20
//SYSPRINT DD SYSOUT=*
//SYSTERM  DD SYSOUT=*
//SYSIN    DD DUMMY
//SYSTSPRT DD SYSOUT=*
//SYSTSIN  DD *
LISTUSER HTTPD
/*
```)

#cmd("SYSTSPRT") repeats each command, a password included. After you have read
the output of a job that sets a password, purge it.

A command changes the table on disk only. #cmd("S RAKFUSER") loads the users,
#cmd("S RAKFPROF") the profiles. #cmd("LISTUSER") and #cmd("LISTP") show what
RAKF has loaded, so use them after the reload. These two need APF
authorization. A system on which they are not in the table of authorized TSO
commands ends them with the abend S047\; the documentation of RAKF says how to
add them.

=== The User of the Started Task

#idx("SVC244", "group of the started task")
RAKF 1.2.x (TK5 before Update 6) has no table of started tasks. Every started
task runs under the same account, #cmd("STC") in the group #cmd("STCGROUP").
RAKF 2 (MVS/CE, TK5 Update 6) gives a started task the user that has the name
of its procedure, and that same account when there is no such user. On the
stock profiles the group #cmd("STCGROUP") holds ALTER on every data set on the
system. HTTPD sets its identity at the start. It logs on the user #cmd("STCUSER") in the group
#cmd("STCGRP") with RACINIT, without a password, and writes

#screen(```
HTTPD004I STC IDENTITY SET TO HTTPD/STARTED VIA RACINIT
```)

The capture of @ug-install-start shows it. The group in this message is the one
that the server asked for, not necessarily the group that it runs in (see
below). If the user is not defined, the
logon fails. The server writes #cmd("HTTPD004W") with the user, the group and
a return code, and goes on. It then runs as the account it inherited, with
far more access than you meant. A warning is all you get, and that is the
danger. So a start without #cmd("HTTPD004I") is not a good start.

*With RAKF 2.0.0 or later* add the user with #cmd("ADDUSER"):

#screen(raw(read("../ex/ug-install/rakf-adduser.txt")))

The command wants a password. HTTPD never uses it, because it logs on without
one, but the account exists and can be tried. Choose a password of your own
instead of #cmd("CHANGEME"). Then enter #cmd("S RAKFUSER") and look for
#cmd("RAKFUIDS4  USER TABLE UPDATED"). #cmd("LISTUSER") shows the user:

#screen(raw(read("../ex/ug-install/rakf-listuser.txt")))

#idx("password", "of the user HTTPD")
*Change the password of a user that was there before you.* MVS/CE 4.1.2 and
TK5 Update 6 come with the user #cmd("HTTPD") already defined, in the group
#cmd("STARTED"), with a password that you did not choose. The user table that is
published with RAKF has this user too, with a password that anybody can read
there. Set a password of your own with
#cmd("ALTUSER HTTPD PASSWORD(password)") and enter #cmd("S RAKFUSER"). HTTPD
itself needs no password. Whoever knows the password of this user can run work
with the access of its group, SVC 244 included.

*The group needs SVC 244.* With RAKF 2 the task already runs under the user
#cmd("HTTPD") when HTTPD asks for its APF authorization with SVC 244
(@ug-install-auth). The group of that user therefore needs READ on the profile
#cmd("SVC244") in the class #cmd("FACILITY"), unless every library of the
#cmd("STEPLIB") is on the APF list. The group #cmd("STARTED") has it in the profiles of MVS/CE
4.1.2 and of TK5 Update 6. If your profiles do not give it, you can permit it.
A #cmd("PERMIT") for a group is for every user of the group, not only for
#cmd("HTTPD"), so look first who is in #cmd("STARTED"). Then run
#cmd("PERMIT SVC244 CLASS(FACILITY) ID(STARTED) ACCESS(READ)") and
#cmd("S RAKFPROF"). With the user in the group #cmd("USER") and no APF entry,
HTTPD 4.5.1 on MVS/CE 4.1.2 ends with #cmd("HTTPD012E"). Changing
#cmd("STCGRP") in the procedure does not help. To move a user that is in another
group, delete it with #cmd("DELUSER HTTPD") and add it again.

*Without the commands*, on RAKF 1.2.x, add a line to the member
#cmd("SYS1.SECURE.CNTL(USERS)"). The columns are fixed: the user ID in 1 to 8,
the group in 10 to 17, the password in 19 to 26, the Operations flag in 28 and
the Special flag in 30. The first two lines of the example are a ruler and are
not part of the member. Replace the placeholder password:

#screen(```
         1         2         3
123456789012345678901234567890
HTTPD    STARTED  pppppppp N
```)

- The table keeps passwords in clear text, so give READ on
  #cmd("SYS1.SECURE.CNTL") only to the people who administer RAKF.
- A blank password is refused when the table is loaded. #cmd("S RAKFUSER") ends
  with #cmd("RAKFUIDS2 INPUT DATA INVALID OR OUT OF SEQ."), then
  #cmd("RAKFUIDSX ** PROGRAM TERMINATED **") and an abend U0200. The echo of the
  card always shows #cmd("********") in the password column, empty or not, so
  the echo does not help. Nothing in the table is updated. When this happens at
  the IPL, RAKF 1.2.x has no user table and accepts every user ID. HTTPD 4.5.1
  and later write #cmd("HTTPD042W") then and refuse all logins
  (@ug-security-open).
- Keep the table in ascending order, as RAKF requires.
- *After every change*, enter #cmd("S RAKFUSER") and look for
  #cmd("RAKFUIDS4  USER TABLE UPDATED") before the next IPL.

Whatever the level of RAKF:

- Give the user no Operations authority (#cmd("NOOPERATIONS") is the default of
  #cmd("ADDUSER"), #cmd("N") in the table). With it the account has access to
  data sets without a profile.
- Do not use the user ID #cmd("HTTPPRB") or #cmd("STC") for a person. HTTPD
  uses #cmd("HTTPPRB") for its own test logon at the start, and refuses a
  login as #cmd("STC") (@ug-security-open).
- The server runs in the group of the entry of the user, with every level of
  RAKF. The group that #cmd("STCGRP") names does not change that: it only
  changes what #cmd("HTTPD004I") shows. To give the server another group,
  change the entry of the user. Keep the two equal, so that the message tells
  the truth. RAKF also counts the other groups that the user is connected to. If
  you change the group to confine the server, look at those too.

#note[*A defect* (httpd\#612): #cmd("HTTPD004I") shows the group that the server
asked for, not the group that it runs in. Read the group of the user with
#cmd("LISTUSER"), or in the member #cmd("USERS") with RAKF 1.2.x.]

The user needs READ on the Parmlib data set and on whatever HTTPD opens before
a client identity exists. The stock rule for data sets gives that. If you
narrowed it, give the group READ on the Parmlib data set, or the start fails.

Another name or group goes into the start command:
#cmd("S HTTPD,STCUSER=name,STCGRP=group"), or into the defaults of the
procedure.

=== The Profiles

Every route of the Parmlib member that has a #cmd("RES=class:resource")
needs a profile for that resource. The shipped member has one, the mvsMF
console service:

#screen(```
MOD=MVSMF /zosmf/restconsoles/*          AUTH=TOKEN RES=FACILITY:MVSMF.CONSOLE
```)

The profile is checked against the identity of the client on every request,
so the user of the started task needs none of them. A route whose resource has
no profile is not denied. RAKF treats a resource without a profile as
allowed, the check of the resource does nothing, and only the check of
#cmd("AUTH=") is left. HTTPD says so at the start:

#screen(```
HTTPD425W NO PROFILE FOR FACILITY:MVSMF.CONSOLE -- /zosmf/restconsoles/* NOT GATED
```)

With the shipped member this is what a system without the profile prints.
#cmd("RES=") on an mvsMF route needs mvsMF 1.4.0 or later. From that level on,
mvsMF checks the same profile itself and refuses every user until it exists, so
the warning then concerns only this route. Define it. A start without the
message does not prove that the profile is right. It proves only that the
message is not there, so look at the table.

From HTTPD 4.5.0 the keyword #cmd("RES_NOPROFILE=DENY") turns the permissive
reading into a refusal. Once the profiles are defined and the start prints no
#cmd("HTTPD425W"), add the keyword to the member. A route whose profile is
forgotten or not loaded yet then answers 403, and the start prints
#cmd("HTTPD426W NO PROFILE FOR class:resource -- path REFUSES ALL REQUESTS"),
instead of opening the route to everyone who can log in. Leave it off while a
route still relies on the permissive reading. @ug-security-noprofile has the
details. The shipped member has the keyword as a comment line.

With RAKF 2.0.0 or later, the commands #cmd("RDEFINE") and #cmd("PERMIT")
define a profile.
Run them in a TSO batch step, each one starting in column 1. The capture defines the console profile, a second
one, #cmd("HTTPD.ADMIN"), which a route such as #cmd("LOC=/admin/*") could
name, and a third, #cmd("HTTPD.DENIED"), that is defined and permitted to
nobody:

#screen(raw(read("../ex/ug-security/rakf-define.txt")))

Each #cmd("RDEFINE") writes the universal line of a profile with
#cmd("UACC(NONE)"). Each #cmd("PERMIT") adds a line that gives READ to a group
or a user, here #cmd("ADMIN"). Run #cmd("RDEFINE") first. The profile is not
active yet: the reply says #cmd("Run RAKFPROF to activate the changes"). Choose
the group of the people who may issue operator commands with care. READ on the
console profile means every operator command, and nothing narrows it per
command.

After the reload, #cmd("LISTP HTTPD") and #cmd("LISTP MVSMF") show the profiles
and their permits. #cmd("RDELETE HTTPD.ADMIN CLASS(FACILITY)") deletes a profile
with all its permits.

With RAKF 1.2.x (TK5 before Update 6) these commands do not exist, and the
member
#cmd("SYS1.SECURE.CNTL(PROFILES)") is edited by hand. The columns are fixed:
the class in 1 to 8, the resource in 9 to 52, the group in 53 to 60 and the
permission in 61 to 66. The universal line of a profile has a blank group and
comes first. The lines for the same profiles as above (the first two lines
are a ruler):

#screen(```
         1         2         3         4         5         6
123456789012345678901234567890123456789012345678901234567890123456
FACILITYHTTPD.ADMIN                                         NONE
FACILITYHTTPD.ADMIN                                 ADMIN   READ
FACILITYHTTPD.DENIED                                        NONE
FACILITYMVSMF.CONSOLE                                       NONE
FACILITYMVSMF.CONSOLE                               ADMIN   READ
```)

Merge them into the member in ascending order. A line that is out of order
stops the whole table from loading. After the change, enter #cmd("S RAKFPROF")
and look for #cmd("RAKFPROF7  RAKF PROFILES UPDATED") before the next IPL.

*Reloading.* The tables are read when the RAKF tasks start, so a change needs a
start. The task #cmd("RAKF") reads both tables. #cmd("RAKFPROF") and
#cmd("RAKFUSER") read one each, the profiles and the users. The capture shows
the profile task on MVS/CE:

#screen(raw(read("../ex/ug-install/rakf-reload.txt")))

#cmd("RAKFPROF7  RAKF PROFILES UPDATED") is the line that says the table is
loaded.

*What can go wrong.* A profile for a group the person is not in: the request
is refused with 403. The _HTTPD Reference_ chapter "Routes and Authentication
Policy" has the rules for the route modes, and @ug-security shows how to use
them.

=== Your Own Users <ug-install-u6users>

#idx("ADDUSER")#idx("ALTUSER")#idx("DELUSER")#idx("RAKFUSER")#idx("TK5 Update 6", "users")
Goal: a user of your own can log in to HTTPD. With RAKF 2.0.0 or later, add the
user with #cmd("ADDUSER"), run by a user with the SPECIAL authority such as
#cmd("HERC01") on TK5, in a job as above. On TK5 Update 6:

#screen(raw(read("../ex/ug-install/tk5u6-adduser.txt")))

The user can log in after #cmd("S RAKFUSER") has loaded the table and written
#cmd("RAKFUIDS4  USER TABLE UPDATED"). The same reload is needed after the
other changes:

#tab(caption: [Changing a user with the RAKF commands])[
  #table(columns: (1fr, 2.8in),
    table.header([To], [Command],),
    [set a new password], [#cmd("ALTUSER WEBTEST PASSWORD(password)")],
    [connect the user to one more group], [#cmd("CONNECT WEBTEST GROUP(group)")],
    [delete the user], [#cmd("DELUSER WEBTEST")],
    [show the user], [#cmd("LISTUSER WEBTEST")],
  )
]

Do not add a line by hand. RAKF 2.1 keeps a hash of each password in
#cmd("USERS"), not the password. On RAKF 2.1.1 a line with a password in
columns 19 to 26 is loaded without a message, and the login gets 401. A profile
for your user is defined with #cmd("RDEFINE") and #cmd("PERMIT") as shown
above, and loaded with #cmd("S RAKFPROF").

== The Document Root Disk <ug-install-webroot>

#idx("webroot")
#idx("document root")
Goal: UFSD has a file system mounted at the path of #cmd("DOCROOT"), and the
file system holds the welcome page. Skip the task if you do not use static
files, and if you already have a webroot disk of format 2 that you serve. The
data set #cmd("HTTPD.WEBROOT.UFS"), or the disk that you converted it into, is
very likely your webroot disk, and no upgrade of HTTPD touches it.

A webroot disk that HTTPD 4.6.0 or earlier served is of format 1, and UFSD 2.0
does not mount it. Convert it (see "Converting a Disk of Format 1" in the _UFSD
User's Guide_), or load the shipped image into a new data set and mount that.
The shipped image holds the welcome page only, not the pages that you added.
TK5 Update 6 has such a disk, mounted at #cmd("/www"). The upgrade to UFSD 2.0
on TK5 converts it (see "TK5 Update 6" in the same book).

The package carries the disk as a file, #cmd("httpd-webroot.img"). It is a
1 MB file system image of disk format 2 with 256 blocks of 4096 bytes, and it
holds one page,
#cmd("index.html"): the welcome page. The image travels outside SMP, because
SMP has no element type for a data set with undefined records, and because
site content is the one thing an install must never replace.

*Allocate the data set.* Submit the job #cmd("HTTPWEBR") from the sample
library: submit the member from #cmd("HTTPD.SAMPLIB") itself. Its important
statement is

#screen(```
//WEBROOT  DD  DSN=HTTPD.WEBROOT.UFS,DISP=(NEW,CATLG),
//             UNIT=SYSDA,SPACE=(4096,256),
//             DCB=(DSORG=PS,RECFM=U,BLKSIZE=4096)
```)

#note[UFSD 2.0 mounts file systems of format 2 only and refuses a disk of
format 1 with #cmd("UFSD041E") (see "A Disk of Format 1" in the _UFSD User's
Guide_). The webroot disk of HTTPD 4.7.0 must be of format 2.]

The block size 4096 is not a choice. The image is formatted with it, and UFSD
compares the two when it mounts. A mismatch gives
#cmd("UFSD124E SUPERBLOCK READ/VALIDATION FAILED FOR DSN=HTTPD.WEBROOT.UFS").
The space
is counted in blocks of 4096 and has a primary extent only: the file system is
addressed by block number inside the primary extent, so a block in a secondary
extent would never be reached. The job card has no #cmd("NOTIFY") operand on
purpose. That operand is replaced only by TSO SUBMIT and by mvsMF, and any
other way in gets a JCL error.

*Upload the image.* Use IND\$FILE in binary mode, into the data set that the
job allocated. IND\$FILE takes the record format and the block size from the
label of an existing data set, and it invents some only when the data set is
not there. So allocating first is what pins the block size. FTP in binary mode
and the zowe CLI in binary mode are other ways in. They are not measured for
this data set, so the mount is the test. A text transfer destroys the image.

*Mount it.* The mount belongs to UFSD and not to HTTPD. Put the statement
into the Parmlib member of UFSD (#cmd("UFSDPRM0"), unless you named another):

#screen(```
MOUNT    DSN(HTTPD.WEBROOT.UFS)  PATH(/www)  MODE(RO)
```)

and restart UFSD. The statement is the right one for the default
#cmd("DOCROOT=/www"): it keeps the case of the path and creates the mount
point. The operator form of the command, #cmd("F UFSD,MOUNT DSN=...,PATH=..."),
upper-cases the path (it mounts #cmd("/WWW")) and does not create the
directory. Paths are case sensitive, so the default document root finds
nothing under #cmd("/WWW"). The _UFSD User's Guide_ describes both forms and
the command that lists the mounts.

*Verify.* Start HTTPD (@ug-install-start) and request the root path:

#screen(raw(read("../ex/ug-first/welcome-headers.txt")))

The status is #cmd("200 OK") and the type is #cmd("text/html"). The body is
the welcome page, which says "It works. The mainframe is online." @ug-first
reads such an answer line by line.

*Replacing the disk later.* Stop HTTPD and wait for #cmd("$HASP395 HTTPD ENDED").
Stop UFSD. Upload the new image into the data set that the #cmd("MOUNT")
statement of UFSD names. On TK5 Update 6, after the conversion for UFSD 2.0,
that is #cmd("HTTPD.WEBROOT.UFS2") and not #cmd("HTTPD.WEBROOT.UFS"). Start
UFSD, then HTTPD.

*What can go wrong.* #cmd("UFSD124E") at the mount: the block size is not 4096.
#cmd("UFSD044E"): the data set holds no file system of format 2, for
example because the file was sent in text mode. #cmd("UFSD041E"): the disk is
one of format 1. A #cmd("404") on every request: the
mount point is not the document root, for example #cmd("/WWW") against
#cmd("/www"). #cmd("HTTPD043W") at the first request for a file, and a 503:
UFSD is not running, or it is not of the 2.0 line (see @ug-install-ufsd).

== Starting HTTPD <ug-install-start>

#idx("start")
Goal: the server is up and does what you expect. The checklist before the
first start:

- every library of the #cmd("STEPLIB") is on the APF list, or RAKF is running
  (@ug-install-auth);
- the procedure is in the procedure library, and the HASP data sets are right
  (@ug-install-proc);
- the Parmlib member exists and the DD points at it;
- the user and the profiles are in RAKF and the tables are reloaded
  (@ug-install-rakfsetup);
- UFSD runs and has mounted the webroot, if you use static files.

Start the task from the console:

#screen(```
S HTTPD
```)

A start with another member or another Parmlib is #cmd("S HTTPD,M=HTTPPRM1")
or #cmd("S HTTPD,D='MY.PARMLIB'"). A healthy start looks like this:

#screen(raw(read("../ex/ug-install/start-first.txt")))

Read the lines in order:

#deflist(width: 1.0in,
  [#cmd("HTTPD000I")], [The start. The version and the build stamp. The
    capture shows #cmd("nnnnnnn") in place of the stamp (see below).],
  [#cmd("HTTPD005I")], [The C library that HTTPD is linked with. Send the
    two lines with a problem report.],
  [#cmd("HTTPD002I")], [How the task got its authorization
    (@ug-install-auth).],
  [#cmd("HTTPD004I")], [The identity of the task now: the user #cmd("HTTPD").
    #cmd("STARTED") is the group that the server asked for
    (@ug-install-rakfsetup). Without this line the task runs as the inherited
    account.],
  [#cmd("RAKF0004")], [On TK5 before Update 6 (RAKF 1.2.x), TK5 Update 6 (RAKF
    2.1.1) and MVS/CE (measured on MVS/CE 3.0.0 with RAKF 2.0.0), and only in
    4.5.1 and later: the server tests the security system once, with a logon that must
    fail (see below and @ug-security-open).],
  [#cmd("HTTPD036I")], [One line for each #cmd("MOD=") route.],
  [#cmd("HTTPD054I")], [The server listens on the port.],
  [#cmd("HTTPD061I")], [One line for the socket thread and each worker.],
  [#cmd("HTTPD001I")], [HTTPD is ready. The text after #cmd("SERVING") is the
    document root.],
)

The member of the capture is the shipped one, with its four mvsMF routes.

*The build stamp.* The capture comes from the test package of 4.7.0, built
before the release was published. Its stamp is replaced by #cmd("nnnnnnn") in
the capture, so yours differs. The version in your own #cmd("HTTPD000I") must
be 4.7.0.

*The line from RAKF.* Since 4.5.1 the server tests the security system once at
the start. It logs on the user #cmd("HTTPPRB") with a password that cannot be
right. A system that checks refuses the logon. On TK5 (RAKF 1.2.x before
Update 6, RAKF 2.1.1 with Update 6) and MVS/CE (measured on MVS/CE 3.0.0 with
RAKF 2.0.0) the refusal writes #cmd("RAKF0004 INVALID ATTEMPT TO ACCESS SYSTEM:  USER:HTTPPRB") to the
console, between #cmd("HTTPD004I") and the first #cmd("HTTPD036I"), as the
capture shows. The line is expected, and no user #cmd("HTTPPRB") needs to
exist. The capture comes from TK5 Update 6. With 4.6.0, a first install on a
throwaway MVS/CE system showed the same line in the same place. If the server writes #cmd("HTTPD042W") instead, the security software
has accepted the test logon. On RAKF 1.2.x (TK5 before Update 6) this happens
when the user table is
missing or was rejected at the IPL (@ug-security-open). The server then
refuses every login until the security software runs correctly and HTTPD has
been restarted. Routes that need no login still answer.

A start that does not come up ends the task with a condition code other than
0, and 8 for a refused configuration. A clean stop ends with 0. The messages in front of a refused start say why. The most common
ones:

- #cmd("HTTPD037E HTTPD IS ALREADY ACTIVE ON PORT n, THIS INSTANCE ENDS"):
  another HTTPD already serves the port.
- #cmd("HTTPD030I"): the port is in use. The server waits and tries again.
  After the last try, #cmd("HTTPD030E") ends the instance. The keywords
  #cmd("BIND_SLEEP") and #cmd("BIND_TRIES") set the wait and the number of
  tries. Both default to 10 and are limited to the range 1 to 100.
- #cmd("HTTPD012E"): no APF authorization (@ug-install-auth).
- #cmd("HTTPD411E") followed by #cmd("HTTPD420E"): a route has a mode that does
  not exist.
- #cmd("HTTPD048E"): the retired keyword #cmd("LOGIN") with a value that used
  to require a login. A #cmd("LOGIN") with #cmd("NONE") or no value gives the
  warning #cmd("HTTPD048W") instead. Convert the routes to #cmd("AUTH=").

== Restarting <ug-install-restart>

#idx("restart")
To pick up a change of the Parmlib member, stop and start:

#screen(```
P HTTPD
S HTTPD
```)

Do not start before the stop has finished. Wait for #cmd("$HASP395 HTTPD ENDED").
A start that overlaps the end of the old task finds the port taken
(#cmd("HTTPD030I")). @ug-ops has the operator side: how to watch a running
server, how to change a setting without a restart, and what every command
prints.

== Accepting the SYSMOD <ug-install-accept>

#idx("ACCEPT")
#idx("accept job")
Goal: SMP has accepted the function, and the staging library is gone. Do this
when you have tried the product: the server is started (@ug-install-start),
you logged in and called the routes you use. Until now the function is applied
and not accepted (@ug-install-result).

*Accepting is the step without a way back.* Before it, SMP can still take the
function out with #cmd("RESTORE") (@ug-remove). After it, it cannot. That is
why the accept is a job of its own, #cmd("httpd-4.7.1-accept.jcl"), and not the
end of the install job: the decision is yours, and it comes after you have seen
the server run. Nothing in the job needs editing. It names the same data sets
as the install job.

The job has four steps:

#tab(caption: [The steps of the accept job])[
  #table(columns: (1.1in, 1fr),
    [Step], [What it does],
    [#cmd("GUARD")], [#cmd("LIST CDS SYSMOD(THTP470)"): looks for the function
      in the target zone. It ends with 0 when the function is there and with 4
      when it is not.],
    [#cmd("NOTAPPL")], [Runs only when #cmd("GUARD") ended with a code above 0.
      It ends with 8, so that the job fails in a place that says why.],
    [#cmd("ACCEPT")], [#cmd("ACCEPT S(THTP470) DIS(WRITE)"): copies the
      modules into #cmd("HTTPD.AHTTPLOD"). On an upgrade it deletes the modules
      of the previous release from it first.],
    [#cmd("CLEANUP")], [Scratches the staging library #cmd("HTTPD.HTTPLOAD").
      It runs only when #cmd("GUARD") and #cmd("ACCEPT") both ended with 0.],
  )
]

*The gate is the SMP record, not the return code of the install job.* The
#cmd("GUARD") asks SMP whether #cmd("THTP470") is applied. That is why the job
also works after an upgrade, where the #cmd("APPLY") of the install job ends
with 0004 (@ug-upgrade), and why it stops where it should: when the function is
not applied, the job ends with 8 in #cmd("NOTAPPL"), nothing is accepted and
nothing is scratched. Submit the job as you submitted the install job
(@ug-install-job). The job log of a good run:

#screen(raw(read("../ex/ug-install/accept-joblog.txt")))

#cmd("GUARD") ended with 0000. #cmd("NOTAPPL") shows #cmd("*FLUSH*"): it did not
run, and that is right. #cmd("ACCEPT") and #cmd("CLEANUP") ended with 0000. The
output of #cmd("GUARD") shows the status that it looked at:

#screen(raw(read("../ex/ug-install/accept-guard.txt")))

The output of #cmd("ACCEPT") has five #cmd("HMA2380") lines with
#cmd("LIBRARY=AHTTPLOD"), and it ends with #cmd("HMA2270 ACCEPT PROCESSING SUCCESSFULLY COMPLETED"):

#screen(raw(read("../ex/ug-install/accept-smp.txt")))

The staging library goes away:

#screen(raw(read("../ex/ug-install/accept-cleanup.txt")))

If the #cmd("ACCEPT") fails, #cmd("CLEANUP") does not run, and the staging
library stays. Fix the cause and submit the job again.

*Check the result.* Run the list of @ug-install-verify again. The status is now
#cmd("REC  APP  ACC") in the target zone, and the distribution zone has the
entry, with the five modules:

#screen(raw(read("../ex/ug-install/accept-smp-list.txt")))

*What can go wrong: the function is not applied.* When the install job never
ran, its #cmd("APPLYCHK") failed, or a #cmd("RESTORE") took the function out,
#cmd("GUARD") ends with 4 and #cmd("NOTAPPL") with 8. The capture is of a job
after a #cmd("RESTORE") (@ug-remove):

#screen(raw(read("../ex/ug-install/accept-notappl.txt")))

*What can go wrong: a second run.* The staging library is gone, #cmd("GUARD")
finds the function, because it is still applied, and ends with 0, and the
#cmd("ACCEPT") step cannot allocate its #cmd("HTTPLOAD"). The job ends with a
JCL error, and that is right. Nothing is accepted a second time, and nothing
changes. The accept job runs once per release.

#screen(raw(read("../ex/ug-install/accept-second.txt")))

*Which package this was measured with.* The accept job, its #cmd("GUARD"), the
second run and the job after a #cmd("RESTORE") were measured on a throwaway
TK5 Update 6 container with a test package built by mbt 3.2.0 from the source of
this release (@ug-install). The package that the CI builds for the release did
not exist yet.

== What HTTPD Serves After the Install <ug-install-serves>

#idx("routes", "shipped")
With the shipped member and nothing else installed, HTTPD answers on the port
8080 as follows:

- A request for a path under #cmd("/zosmf/") goes to mvsMF. Two of the four
  routes, #cmd("/zosmf/info") and #cmd("/zosmf/services/authenticate"), have
  #cmd("AUTH=NONE"). The other two need a login token (#cmd("AUTH=TOKEN")).
  Without mvsMF installed, each of these requests gives an error response and
  the message #cmd("HTTPD908E").
- Every other path is a request for a static file, from the document root. With
  the webroot disk mounted, a request for #cmd("/") returns the welcome page.
  Without UFSD, such a request gets a 503 (@ug-install-ufsd).
- A path that no route claims is public. A route without #cmd("AUTH=") is
  public too. So do not add a route without a mode.

The display modules are not reachable. Nothing names them until you add a
#cmd("MOD=") line. @ug-first sends the first requests. @ug-config and
@ug-routes change what is served, and @ug-security says who may fetch it.

== Problems at Installation <ug-install-problems>

#idx("problems", "installation")
@ug-trouble has the general table. The ones that belong to the install:

#tab(caption: [Problems of the installation])[
  #table(columns: (2.2in, 1fr),
    [What you see], [What it means and what to do],
    [A job waits with #cmd("IEF099I")], [A running HTTPD has the library. Stop
      it with #cmd("P HTTPD") (@ug-install-stop).],
    [The allocation job ends with 8 and #cmd("ALLOC") did not run], [The
      names exist. Nothing was allocated (@ug-install-alloc). On TK5 Update 6
      see @ug-install-tk5u6.],
    [TK5 Update 6: #cmd("IEF453I ... JCL ERROR") at the start, or
      #cmd("HTTPD908E") for mvsMF], [The sample procedure replaced the one of
      the system (@ug-install-tk5u6).],
    [The allocation job holds with #cmd("IEF238D")], [A volume is not mounted.
      Reply #cmd("CANCEL"), correct #cmd("TGTVOL") or #cmd("DLBVOL") and submit
      again (@ug-install-alloc).],
    [The accept job ends with 8 in #cmd("NOTAPPL")], [The SYSMOD is not applied
      (@ug-install-accept).],
    [The accept job ends with a JCL error, #cmd("HTTPLOAD - DATA SET NOT FOUND")], [The accept job has run before. Nothing is left to accept
      (@ug-install-accept).],
    [The RECEIVE step ends with a return code that is not zero], [The XMIT
      file was sent in text mode, or its record format is not FB 80
      (@ug-install-upload).],
    [All steps end with 0 but #cmd("HTTPD.LINKLIB") has no members], [A return
      code says that the job ran. List the members and the SMP record
      (@ug-install-verify).],
    [#cmd("HTTPD012E") at the start], [No APF authorization and no SVC
      (@ug-install-auth).],
    [#cmd("HTTPD002I AUTHORIZED BY SVC") although the library is on the APF
      list], [The library is on another volume than the APF entry, or another
      library of the #cmd("STEPLIB") is not in the list (@ug-install-auth).],
    [No #cmd("HTTPD004I"), or #cmd("HTTPD004W") instead], [The user of the
      task is not defined in RAKF, or the logon failed
      (@ug-install-rakfsetup).],
    [#cmd("HTTPD042W") at the start, and every login gets 401], [RAKF 1.2.x
      (TK5 before Update 6) accepts any user ID, because its user table is missing or was rejected.
      Correct the tables, IPL, and restart HTTPD (@ug-security-open).],
    [#cmd("HTTPD425W") or #cmd("HTTPD426W") at the start], [A route names a
      resource that has no profile (@ug-install-rakfsetup).],
    [#cmd("HTTPD043W") at the first request for a file, and a 503], [UFSD is
      not running, or it is not of the 2.0 line (@ug-install-ufsd).],
    [#cmd("UFSD124E") at the mount], [The webroot data set has not the block
      size 4096 (@ug-install-webroot).],
    [#cmd("UFSD044E") at the mount], [The data set holds no file system of
      format 2, for example because the image was sent in text mode
      (@ug-install-webroot).],
    [#cmd("UFSD041E") at the mount], [The webroot disk is of format 1, as
      HTTPD 4.6.0 and earlier used it (@ug-install-webroot).],
    [#cmd("HTTPD020W") at the start], [The DD #cmd("HTTPPRM") is missing
      (@ug-install-proc).],
    [#cmd("HTTPD014E"), #cmd("HTTPD015E") or #cmd("HTTPD016E") at the start],
      [The procedure has a DD that it must not have (@ug-install-proc).],
  )
]

To take HTTPD out of the system again, follow @ug-remove.
