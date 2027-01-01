#import "bookmaster/bookmaster.typ": *

#show: book.with(
  title: "HTTPD for MVS 3.8j",
  subtitle: "User's Guide",
  short-title: "HTTPD User's Guide",
  product: "HTTPD",
  number: "ML07-0001-1",
  date: "October 2026",
  authors: ("Mike Großmann",),
  edition: [
    #text(font: head-font, weight: "bold", size: 11pt)[First Edition (October 2026)]

    This edition applies to Version 4 Release 7 of HTTPD, the HTTP server for
    MVS 3.8j (httpd 4.7.1), and to all subsequent releases and modifications
    until otherwise indicated in new editions. No session in it was captured with
    4.7.1.

    The console sessions that show a start of the server or its version were
    captured on TK5 systems, throwaway containers, from test packages of 4.7.0
    built on a workstation before the release was published. The build stamp in
    them is shown as #raw("nnnnnnn"). A start of the published package of 4.7.0
    was not captured for this edition. The start on a system without a user
    table, in the chapter on security, comes from such a package on a TK5
    Update 5 system. Two banners in the chapter on removing HTTPD come from
    older builds: they show 4.4.0 and #raw("4.5.0-DEV"). The other console and
    client sessions may come from builds of 4.5.0, 4.5.1 and 4.6.0 and of the
    4.7.0 development source.
    The sessions in the chapters on installing and upgrading HTTPD, the starts
    apart, come from test packages of 4.7.0 as well, with UFSD 2.0.0-rc1, the
    release candidate of UFSD 2.0: the first installation on a TK5 Update 6 system that had no
    HTTPD of SMP, and the upgrade from the published 4.6.0 to 4.7.0 on another
    TK5 Update 6 system. Of the section on TK5 Update 6, the list of the SYSMOD
    comes from the first of these runs. The others come from a TK5 Update 6
    system and a build of the 4.6.0 development source. The session of the
    allocation job on a system that still ran HTTPD comes from the one-job
    package of 4.5.1.
    The sessions in the chapter on removing HTTPD were captured on
    release 4.4.0 on a TK5 system. The exceptions are the section on a
    development build, which comes from builds of 4.5.0, and the sessions of
    #cmd("RESTORE") and #cmd("REJECT"), which come from the runs of 4.7.0. The
    removal job for 4.5.0 was run on a TK5 system as well. The removal job for
    4.5.1 was run on an MVS/CE system that held the released 4.5.0 and on a TK5
    system that held 4.5.1. The removal job for 4.6.0 was run on a TK5 system
    that had installed 4.6.0 first and on one that had been upgraded to it, and
    so was the removal job for 4.7.0. The chapters name what they measured.

    The start captures that show the group #raw("STARTED"), also the one in the
    chapter on installing, were recorded with a build of the 4.7.0 source on
    LIBC/370 2.30.5 and the sample procedure of 4.7.0, with UFSD 2.0.0, on a TK5
    Update 6 throwaway container. The procedure had the Parmlib of that system,
    #raw("SYS2.SYSINLIB"), and the library of mvsMF added. The start without a
    user table comes from the same build, with UFSD 2.0.0, on a TK5 Update 5
    container. The start after the upgrade, in the chapter on upgrading, comes
    from a package of the same build on a TK5 Update 6 system that SMP had
    upgraded from the published 4.6.0, between the install job and the accept
    job.

    Comments on this book may be addressed to the issue tracker of the
    mvslovers/httpd repository on GitHub.

    © Copyright Mike Großmann 2026. This book is part of HTTPD and is
    distributed under the MIT License.
  ],
)

#part("index.html", title: [HTTPD User's Guide])[
#titlepage()
#contents()
#figures()

#heading(numbering: none)[About This Book] <about>

This book shows how to install, configure and run HTTPD (httpd), the HTTP
server for MVS 3.8j: how to put it on a system, how to describe routes and
server modules in the configuration member, how HTTPD authenticates a client
with the security system, how it serves files, how an operator starts,
queries and stops it, how to write a server module of one's own, and how to
upgrade and remove it. Every configuration keyword, console command,
interface function, record layout and message in full is the subject of the
companion volume, the _HTTPD Reference_.

The book describes HTTPD 4.7, as it comes with the release. HTTPREXX and
HTTPLUA, the server modules for REXX Server Pages and for Lua, are projects of
their own, and their repositories describe them.

== The Examples in This Book

The console screens and the client sessions in this book are output that was
recorded from a running HTTPD. None of them was typed by hand. Before they were
printed, some values were replaced: passwords by asterisks, session tokens by
#cmd("<token>"), the digits of job and task numbers by #cmd("n"), the build
stamp after the version by #cmd("nnnnnnn"), the names and addresses of the test
systems by #cmd("localhost"), #cmd("mvs.example.org") and the address #cmd("192.0.2.17") of the documentation range, and the home
directory of the user by #cmd("$HOME"). The addresses in the examples are
therefore not real addresses.

== How This Book Is Organized

#deflist(width: 1.35in,
  [Chapter 1], [“Introducing HTTPD”.],
  [Chapter 2], [“Installing HTTPD”.],
  [Chapter 3], [“A First Request”.],
  [Chapter 4], [“Configuring HTTPD”.],
  [Chapter 5], [“Routes and Server Modules”.],
  [Chapter 6], [“Authentication and Security”.],
  [Chapter 7], [“Serving Files”.],
  [Chapter 8], [“Operating HTTPD”.],
  [Chapter 9], [“Writing a Server Module”.],
  [Chapter 10], [“Upgrading HTTPD”.],
  [Chapter 11], [“Removing HTTPD”.],
  [Chapter 12], [“Troubleshooting”.],
  [Appendix A], [“Glossary”.],
)

== Related Publications

#deflist(width: 1.35in,
  [ML07-0002], [_HTTPD Reference_: the Parmlib keywords, the route syntax,
    the console commands, the started task, the HTTP behaviour and limits,
    the server module interface, the display modules, the SMF records and the
    messages of HTTPD.],
  [ML05-0001], [_UFSD User's Guide_: the file system server that holds the
    document tree HTTPD serves.],
  [ML02-0001], [_MBT User's Guide_: the build tool that builds HTTPD and
    packages its releases.],
)

#mainmatter()
]
#set page(numbering: "1")

#part("ug-intro.html", include "guide/ug-intro.typ")
#part("ug-install.html", include "guide/ug-install.typ")
#part("ug-first.html", include "guide/ug-first.typ")
#part("ug-config.html", include "guide/ug-config.typ")
#part("ug-routes.html", include "guide/ug-routes.typ")
#part("ug-security.html", include "guide/ug-security.typ")
#part("ug-static.html", include "guide/ug-static.typ")
#part("ug-ops.html", include "guide/ug-ops.typ")
#part("ug-module.html", include "guide/ug-module.typ")
#part("ug-upgrade.html", include "guide/ug-upgrade.typ")
#part("ug-remove.html", include "guide/ug-remove.typ")
#part("ug-trouble.html", include "guide/ug-trouble.typ")

#show: appendices
#part("ug-glossary.html", include "guide/ug-glossary.typ")

#part("index-terms.html", title: [Index])[
#heading(numbering: none)[Index]
#make-index()
]
