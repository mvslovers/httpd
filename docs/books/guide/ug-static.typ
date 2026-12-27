#import "../bookmaster/bookmaster.typ": *

= Serving Files <ug-static>

#idx("static files")
HTTPD answers a request that no route claims by sending a file from its
document root. This chapter shows where those files are, how they get there,
and what HTTPD makes of a request for one: the content type, the directory
rules, the path rules and the methods it accepts. The sessions use #cmd("curl")
as in @ug-first. The Reference describes the same rules as a list. It is the
chapter "HTTP Behaviour and Limits" in the _HTTPD Reference_, and the
keywords are in "The HTTPPRM Keywords".

== Where the Files Are <ug-static-docroot>

#idx("document root")
#idx("DOCROOT")
#idx("UFS")
#idx("UFSD")
HTTPD does not read files from MVS data sets. It reads them from a UFS file
system, which UFSD provides. The Parmlib keyword #cmd("DOCROOT") names the
directory in that file system where the files are. The default is
#cmd("/www"). HTTPD puts the value in front of the path of the request:
a request for #cmd("/hello.txt") reads the file #cmd("/www/hello.txt").

Message #cmd("HTTPD001I") names the document root when HTTPD is ready
(@ug-first-console). A request for a file that is not there gets a 404
(@ug-first-404). A request for a file that the user may not read gets a 403
(@ug-static-identity).

Two parts make the document root:

- *A disk image.* The UFS file system lives in an MVS data set. The release of
  HTTPD includes an image with the welcome page. You build an image of your
  own with the host tool #cmd("ufsd-utils") (@ug-static-image).
- *A mount.* UFSD attaches the image to the path #cmd("/www"). The mount is
  a statement in the Parmlib member of UFSD, not of HTTPD
  (@ug-static-mount).

The keyword #cmd("DOCROOT") has three rules. The value must start with a
slash, or HTTPD ignores it without a message and keeps the old value. HTTPD
removes one slash at the end of a longer value. HTTPD keeps at most 127
characters. The Reference has the details.

== Building a Web Root Image <ug-static-image>

#idx("web root image")
#idx("ufsd-utils")
#idx("HTTPD.WEBROOT.UFS")
To publish your own files, build an image on a workstation. The host tool
#cmd("ufsd-utils") of UFSD does it in three commands. The first creates an
empty image. The second copies a directory tree into it. The third lists what
is in it:

#screen(raw(read("../ex/ug-static/image-build.txt")))

The tool must be #cmd("ufsd-utils") 2.0.0 or later. It writes disk format 2 by
default, and UFSD 2.0 mounts no other format. Read the output of the first
command as follows. The image is 1 MB. It has 256 blocks of 4096 bytes in one
cylinder group, and the group has 128 inodes. The size of the image limits how
many files and how much data it holds, and a larger image has more inodes. Use
#cmd("--size") to make it larger, and see the _UFSD User's Guide_ for the other
options. Format 2 stores the owner of a file as a number. The root directory
gets the user number 0 and the group number 0, and the command refuses
#cmd("--owner") and #cmd("--group"), which belong to format 1.

The output of #cmd("cp -r") has one line for each file and each directory. At
the end of each file line the tool says #cmd("txt") or #cmd("bin"). It stores
a text file in EBCDIC, in the code page IBM-1047, and a binary file as it is.
HTTPD translates a UFS text file back with the same table
(@ug-static-xlate).

The create command suggests the next step, uploading the image with
#cmd("ufsd-utils upload"). The data set that takes the image is a
sequential data set with the record format U and a block size of 4096, the
block size of the image. The job #cmd("HTTPWEBR") in the sample library
allocates such a data set under the name #cmd("HTTPD.WEBROOT.UFS"). The upload
must be binary. @ug-install has the whole procedure, with the
installation of the image that ships with HTTPD.

== Mounting the Image <ug-static-mount>

#idx("MOUNT")
#idx("UFSD", "mount")
UFSD mounts the image at the start from its own Parmlib member. The statement
for the data set above and the default document root is:

#screen(```
MOUNT    DSN(HTTPD.WEBROOT.UFS)  PATH(/www)  MODE(RO)
```)

#cmd("MODE(RO)") mounts the image for reading. HTTPD only reads. The path in
the statement must be the value of #cmd("DOCROOT"), letter for letter.
Start UFSD before HTTPD, so that the first request finds the file system.
@ug-install shows the installation of the image, and the _UFSD User's Guide_
describes the Parmlib member and the operator commands. UFSD changes an
operator command to upper case before it reads it. A mount point such as
#cmd("/www") therefore comes from the Parmlib statement (@ug-install).

To replace the content, stop HTTPD and UFSD, upload the new image to the data
set that the #cmd("MOUNT") statement names, and start UFSD, then HTTPD. After a
disk of format 1 was converted, that data set has another name: on TK5 Update 6
it is #cmd("HTTPD.WEBROOT.UFS2"). @ug-ops describes stopping and starting.

== Changing the Document Root <ug-static-change>

#idx("DOCROOT", "changing")
The document root need not be the root of the mounted file system. If the
image has a directory #cmd("docs"), the member below serves that directory as
the whole site:

#screen(raw(read("../ex/ug-config/docroot-subdir-prm.txt")))

After the restart, the path #cmd("/") reads #cmd("/www/docs/index.html"):

#screen(raw(read("../ex/ug-config/docroot-subdir-root.txt")))

The file #cmd("/www/docs/manual.txt") is now the path #cmd("/manual.txt"):

#screen(raw(read("../ex/ug-config/docroot-subdir-file.txt")))

A file outside the new root is not found, although it is in the image:

#screen(raw(read("../ex/ug-config/docroot-subdir-outside.txt")))

The file #cmd("/www/hello.txt") exists, but the new document root is
#cmd("/www/docs"). A change of #cmd("DOCROOT") takes effect at the next start
of HTTPD (@ug-config).

== Directory Requests <ug-static-dirs>

#idx("directory request")
#idx("index.html")
#idx("default.html")
A path that ends in a slash names a directory. HTTPD does not list a
directory. It looks for the file #cmd("index.html") in it, and if that is not
there, for #cmd("default.html"). A directory with an index file answers with
the file:

#screen(raw(read("../ex/ug-static/dir-index.txt")))

A directory without #cmd("index.html") and #cmd("default.html") gets a 404.
The text repeats the path of the request:

#screen(raw(read("../ex/ug-static/dir-noindex.txt")))

A directory that the user may not search, or an index file that the user may not
read, gets a 403 in place of this 404 (@ug-static-identity).

A directory in a path without the closing slash is not a file, and HTTPD does
not add the slash for the client. It does not answer with a redirect:

#screen(raw(read("../ex/ug-static/dir-noslash.txt")))

So a link to a directory has to end in a slash. The path #cmd("/docs") gets
the answer above, and the path #cmd("/docs/") gets the index file.

The other way round, a slash at the end always means a directory. A file name
with a slash behind it is not found:

#screen(raw(read("../ex/ug-static/file-slash.txt")))

=== Index Files and Routes <ug-static-index>

#idx("index file", "route")
An index file has a path of its own, such as #cmd("/docs/index.html"), and a
route can claim that path. For the directory URL #cmd("/docs/") HTTPD sends the
file only in one of these cases:

- No route claims the path of the file.
- The route of the file has no program and asks for no login.
- The route of the file is the same line that claims the directory URL.

Otherwise HTTPD passes over the file. It goes on from #cmd("index.html") to
#cmd("default.html"), and when neither can be sent, the answer is 404, also to
a user who is logged in. It is a 403 instead if UFSD refused the user a file
that HTTPD did try to open (@ug-static-identity). This has two effects on the
member:

- Protect a directory with one line, such as #cmd("LOC=/docs/*"). Two lines
  with a login, one for #cmd("/docs/") and one for #cmd("/docs/*"), are two
  routes (@ug-routes-directory).
- An index file that a #cmd("MOD") route claims is not sent for the directory
  URL, and HTTPD does not run the module for that URL either. A request that
  names the file goes to the module.

== Content Types <ug-static-mime>

#idx("MIME types")
#idx("Content-Type")
#idx("file extension")
HTTPD chooses the #cmd("Content-Type") from the extension of the file name:
the text after the last dot in the last part of the path. If that part has no
dot, HTTPD looks at the whole path. The comparison
ignores case, so #cmd("LOGO.PNG") and #cmd("logo.png") are the same.

#tab(caption: [Some content types])[
  #table(columns: (1.4in, 2.4in, 1fr),
    [Extension], [Content-Type], [Sent as],
    [#cmd("html"), #cmd("htm")], [#cmd("text/html")], [text],
    [#cmd("css")], [#cmd("text/css")], [text],
    [#cmd("js")], [#cmd("application/x-javascript")], [text],
    [#cmd("txt")], [#cmd("text/plain")], [text],
    [#cmd("xml")], [#cmd("text/xml")], [text],
    [#cmd("svg")], [#cmd("image/svg+xml")], [text],
    [#cmd("png")], [#cmd("image/png")], [binary],
    [#cmd("jpg"), #cmd("jpeg")], [#cmd("image/jpeg")], [binary],
    [#cmd("gif")], [#cmd("image/gif")], [binary],
    [#cmd("ico")], [#cmd("image/x-icon")], [binary],
    [#cmd("pdf")], [#cmd("application/pdf")], [binary],
    [#cmd("zip")], [#cmd("application/zip")], [binary],
    [any other, or none], [#cmd("text/plain")], [text],
  )
]

The whole table is in "HTTP Behaviour and Limits" in the _HTTPD Reference_.
Three captures show the effect. A style sheet is text and has its type:

#screen(raw(read("../ex/ug-static/css.txt")))

A PNG image has its type, and the body is sent as it is stored. The capture
shows only the headers:

#screen(raw(read("../ex/ug-static/png.txt")))

A file whose extension is not in the table is sent as #cmd("text/plain"), also
when the file is JSON:

#screen(raw(read("../ex/ug-static/json.txt")))

#note[*Unknown extensions are text.* HTTPD translates every file with an
unknown extension as text, and a binary file of that kind arrives damaged.
Keep to the extensions in the table for binary files, or rename the file.]

=== Text, Binary and the Code Page <ug-static-xlate>

#idx("code page", "static files")
#idx("CODEPAGE")
#idx("text and binary")
The last column of the table says how HTTPD sends the body.

- *Text.* HTTPD translates every byte from EBCDIC to ASCII. It uses the table
  for IBM-1047, whatever the Parmlib keyword #cmd("CODEPAGE") says.
- *Binary.* HTTPD sends the bytes as they are stored in the image.

The keyword #cmd("CODEPAGE") selects the table for the status line, the
headers and the text of the responses that HTTPD writes itself, and for the
decoding of the request (see "Paths" below). It has no effect on the content
of a file. So a text file in the image has to be in IBM-1047. The tool
#cmd("ufsd-utils") writes the files of a text type in that code page
(@ug-static-image). The chapter @ug-config tells how to set #cmd("CODEPAGE").

#idx("HTTPLUA")#idx("code page", "Lua scripts")
The rule for static files does not apply to a Lua script. HTTPLUA reads a
script as it is stored and does not translate it. The script, and each module
that it loads with #cmd("require"), must be in the code page CP037.
#cmd("ufsd-utils cp"), with or without #cmd("-t"), does not store it like that.
How to store a script, and which #cmd("CODEPAGE") its output needs, is in
"Putting a script into UFS" in the README of HTTPLUA
(github.com/mvslovers/httplua).
#idx("LUAC")#idx("string.dump()")#idx("precompiled chunk")
HTTPLUA 1.0.0 loads Lua source only. A precompiled script, such as the output of
#cmd("LUAC") or of #cmd("string.dump()"), is refused
(@ug-trouble-lua).

=== Server Side Includes <ug-static-ssi>

#idx("SSI")
#idx("server side includes")
HTTPD scans a file of the type #cmd("text/html") or
#cmd("text/x-server-parsed-html") for server side includes while it sends it.
These are the extensions #cmd("htm"), #cmd("html"), #cmd("shtm") and
#cmd("shtml"). A directive such as #cmd("<!--#include virtual=\"/part.html\" -->")
is replaced by the text it names. Because the final size is not known, the
response has no #cmd("Content-Length") and uses chunked transfer, as the
response of the welcome page in @ug-first-welcome does. The directives and
their limits are in "HTTP Behaviour and Limits" in the _HTTPD Reference_.

An include reads its file as the user of the request, like the page itself
(@ug-static-identity). The status line is sent before the page is scanned, so
a part that the user may not read is not a 403. The page has the comment of a
part that is not there in its place (the Reference has the text).

Any other file, also a file with the extension #cmd("txt"), is sent without a
scan.

== Paths <ug-static-path>

#idx("path", "decoding")
#idx("percent encoding")
#idx("path traversal")
#idx("plain form", "path")#idx("400 Bad Request")
HTTPD does six things to the path of a request before it joins it to the
document root:

- It cuts off the query. The text after the first question mark is not part of
  the file name.
- It decodes the path. Each #cmd("%xx") becomes the character with that
  hexadecimal value, translated through the table of #cmd("CODEPAGE"). A plus
  sign stays a plus sign in the path. To ask for a blank in a file name, write
  #cmd("%20"). A percent sign that is not followed by two hexadecimal digits,
  and the escape #cmd("%00"), stay as they are.
- It takes the path only in plain form. A path in plain form begins with
  #cmd("/"), holds no #cmd("//"), and has no part between two slashes, or after
  the last one, that is #cmd(".") or #cmd(".."). One slash at the end is plain
  and means a directory (@ug-static-dirs). The check is on the decoded path, so
  #cmd("%2e%2e") and #cmd("%2f") do not get round it. Any other path gets the
  status 400, and HTTPD closes the connection. From HTTPD 4.7.0 on this holds
  for every route, also for one that runs a module (@ug-routes).
- It refuses a path with two dots in a row, anywhere in a name, with a 404. A
  file name such as #cmd("a..b.txt") cannot be served.
- It refuses a name that is too long. The document root and the decoded path
  together can be at most 251 characters. With the document root
  #cmd("/www"), that leaves 247 characters for the path. A longer request
  gets a 404.
- It looks at the extension for the content type (@ug-static-mime).

A path with two slashes in a row is not in plain form:

#screen(raw(read("../ex/ug-static/path-not-plain.txt")))

The curl option #cmd("--path-as-is") makes curl send the path as you typed it.
Without it, curl removes the parts #cmd(".") and #cmd("..") from a URL before
it sends the request.

The answer for a path that does not name a file is the 404 that the first
chapter shows. Its text contains the decoded path:

#screen(raw(read("../ex/ug-static/not-found.txt")))

== What Is Not Supported <ug-static-methods>

#idx("methods", "static files")
#idx("HEAD")
#idx("501 Not Implemented")
#idx("405 Method Not Allowed")
A static file is read-only for the client and always whole. HTTPD answers a
GET and a HEAD. It does not answer anything else for a file.

*HEAD.* The curl option #cmd("-I") sends a HEAD request, as
@ug-first-client shows. HTTPD answers with the status and the headers that a
GET gets, and sends no body. A file that is not there gets the 404 of a GET,
with no body:

#screen(raw(read("../ex/ug-static/head-not-found.txt")))

The connection stays open, as it does after a GET (@ug-first-keepalive). With
#cmd("curl -v -I") and two URLs, the second HEAD uses the connection of the
first:

#screen(raw(read("../ex/ug-static/head-two-urls.txt")))

A HEAD gets a #cmd("Content-Length") only where a GET gets one. An HTML file
has none, because HTTPD looks for server-side includes in it
(@ug-static-ssi). A HEAD for such a file has neither a length nor chunked
transfer:

#screen(raw(read("../ex/ug-static/head-html.txt")))

The HEAD answer of HTTPD 4.4.0 and earlier is #cmd("501 Not Implemented").

*Other methods.* POST, PUT and DELETE for a static file get
#cmd("501 Not Implemented"). The three methods:

#screen(raw(read("../ex/ug-static/post-to-file.txt")))

#screen(raw(read("../ex/ug-static/put-file.txt")))

#screen(raw(read("../ex/ug-static/delete-file.txt")))

The responses to POST and PUT have #cmd("Connection: close") because the
requests have a body. The response to DELETE, which has none, keeps the
connection. A client cannot change a file in the image over HTTP. Replace the
image to change the content (@ug-static-mount).

A method that HTTPD does not know at all gets #cmd("405 Method Not Allowed")
and the connection is closed. The answer has no #cmd("Allow") header. HTTPD
sends the 405 before it looks at the route, so it is the same for every path:

#screen(raw(read("../ex/ug-static/method-not-allowed.txt")))

*Ranges.* HTTPD does not look at a #cmd("Range") header. It sends the whole
file with status 200 and no #cmd("Content-Range") header:

#screen(raw(read("../ex/ug-static/range-ignored.txt")))

*Conditional requests.* HTTPD does not look at #cmd("If-Modified-Since")
either. It never answers with 304, and it sends no #cmd("Last-Modified") or
#cmd("ETag") header:

#screen(raw(read("../ex/ug-static/conditional-ignored.txt")))

A client that sends these headers gets the whole file each time. A server
module on a route with a program decides about the methods #cmd("GET"),
#cmd("HEAD"), #cmd("POST"), #cmd("PUT") and #cmd("DELETE") and about the
headers for its own paths. @ug-routes tells how routes are matched.

== Static Locations <ug-static-loc>

#idx("LOC")
#idx("static locations")
A request that no route claims is served from the document root, and nobody
needs to log in for it. To ask for a login for a part of the tree, name it in
a #cmd("LOC=") route. A #cmd("LOC=") route has no program. HTTPD serves the
path as a static file, as in this chapter, after the check of the route has
passed. The Parmlib member of the test system has these lines:

#screen(```
LOC=/pub/*                               AUTH=NONE
LOC=/private/*                           AUTH=BASIC
LOC=/admin/*                             AUTH=BASIC RES=FACILITY:HTTPD.ADMIN
LOC=/denied/*                            AUTH=BASIC RES=FACILITY:HTTPD.DENIED
```)

A path under #cmd("/pub/") is public:

#screen(raw(read("../ex/ug-security/pub-open.txt")))

A path under #cmd("/private/") asks for a login, and a request without
credentials gets a 401 with a #cmd("WWW-Authenticate") header:

#screen(raw(read("../ex/ug-security/basic-no-credentials.txt")))

A user who logs in but has no access to the resource of the route gets a 403:

#screen(raw(read("../ex/ug-security/denied-403.txt")))

The syntax of the routes and the order in which HTTPD tries them are in
@ug-routes. The modes of #cmd("AUTH=") and the resource check are in
@ug-security.

== Who Reads the File <ug-static-identity>

#idx("identity", "static files")
#idx("nobody")
#idx("403", "static file")
#idx("permission bits")
#idx("HTTPD046E")
HTTPD reads a file for a user, and UFSD decides whether that user may read it.
From HTTPD 4.7.0 the server sets that user. An older HTTPD sets no user, and it
answers 404, not 403, for a file that it cannot open. The user is the one whose
login the request carries: a valid
#cmd("Authorization: Basic") header, or the cookie or the token of a login
(@ug-security-auth). The route does not matter: a path that no route claims is
read as that user too. A request with no login, and a request whose login the
server does not accept, reads the file as _nobody_. That is the user number
65534, which UFSD gives to a program that has not said who it is. The _UFSD
User's Guide_ explains it in "Who a Program Is". UFSD maps the user ID to the
numbers of the user through its file #cmd("/etc/passwd"). A user ID that has no
line there has the numbers of nobody.

A login is bound to the address of the client that it was made from
(@ug-security-flow). A token that comes from another address is no login, also
on a path that asks for none. Such a request reads the file as nobody, unless it
carries another login that HTTPD accepts.

Each request that reads a file has a session of its own with UFSD. HTTPD sets
the user of the session before it reads the first file of the request, and
gives the session back when the request is done. On a connection that stays open
(@ug-first-keepalive), a request therefore reads as its own user, and a user
who logged in for one request does not pass the login to the next one on the
same connection.

UFSD holds the read against the owner, the group and the mode of the file, as
Unix does. The user must be able to read the file, and to search each directory
on the way to it, from the root of the file system down. The _UFSD User's
Guide_ has the rules in "Permissions of Files and Directories". A file or a
directory that the tool #cmd("ufsd-utils") makes in an image of format 2 has
the mode #cmd("rw-r--r--") or #cmd("rwxr-xr-x"), so every user reads it,
nobody included. An image built as in @ug-static-image needs no change. A file
is refused only after somebody has changed its mode or its owner, with a
program that calls #cmd("ufs_chmod") or #cmd("ufs_chown") of UFSD.

When UFSD refuses to open the file, because the user may not read it or may not
search a directory on the path, HTTPD answers with 403 and not with 404. The
answer is the one of a route that refuses a user (@ug-static-loc): the status
line, the headers #cmd("Cache-Control: no-store") and
#cmd("Content-Type: text/plain"), and the body #cmd("403 Forbidden"). The client
cannot tell the two apart. The rules for the choice between 403 and 404:

- *403* when UFSD refuses the open with a permission error. That holds for the
  path, and for #cmd("index.html") and #cmd("default.html") of a directory
  request. If HTTPD can send neither of the two and one of them is refused, the
  answer is 403, also when the other is not there. A refused
  #cmd("index.html") does not stop a #cmd("default.html") that the user may
  read. A file that HTTPD passes over because of its route is not opened
  (@ug-static-index).
- *404* for everything else: no file, a directory without an index file, a path
  with two dots, and every other failure to open the file.

A 403 is also the answer for a name that is not in a directory, if the user may
not search the directory. The client learns nothing about the names in it.

In a directory that the user may search, the answers differ: a file that the
user may not read gets 403, and a name that is not there gets 404. A client can
therefore tell that a name exists. A 404 does not hide a name from a user who
may search its directory (@ug-security).

HTTPD does not read a file under an identity that UFSD has not confirmed. If
UFSD does not set the identity, HTTPD does not use the session for the file and
writes #cmd("HTTPD046E UFS SESSION IDENTITY NOT SET, RC=rc, FILE ACCESS REFUSED")
once after the start. The request gets no file, and the answer is a 404
(@ug-static-noufsd). The next request tries again.

== When UFSD Is Not There <ug-static-noufsd>

#idx("UFSD", "not running")
#idx("HTTPD043W")
#idx("HTTPD044W")
#idx("UFS=0")
HTTPD reads static files through UFSD. It creates the control block of its
file system when it starts. This step does not contact UFSD, and HTTPD does
not check that UFSD runs. The message
#cmd("HTTPD044W UNABLE TO INITIALIZE FILE SYSTEM") says that HTTPD could not
get the storage for that block. It does not say that UFSD is down.

HTTPD asks UFSD for a session when a request first needs the file system, and
gives the session back when the request is done. Nothing is kept for the next
request, also on a connection that stays open. If UFSD gives no session, HTTPD
has not looked for the file at all. It writes
#cmd("HTTPD043W UFSD NOT REACHABLE OR A DIFFERENT LEVEL, FILES UNAVAILABLE"),
at most once in 60 seconds, and answers with the status
#cmd("503 Service Unavailable") and the body
#cmd("503 file system not available: UFSD not reachable or a different level").
The usual cause is that UFSD does not run, or that it is of the other line:
HTTPD 4.7.0 needs UFSD 2.0 (@ug-install-ufsd). The answer does not say which it
is.

The same holds after UFSD is stopped or restarted while HTTPD runs. As long as
UFSD is away, every request for a file gets the 503, on an open connection and
on a new one. The next request after UFSD runs again is served. The client does
not have to connect again, and HTTPD needs no restart.

With a session, the answer is the 404 of @ug-first-404 in each of these cases:

- UFSD gives the session but does not set its identity
  (@ug-static-identity). HTTPD writes #cmd("HTTPD046E") once. The return code
  in it is 84 when HTTPD is not authorized to set an identity, and -1 when the
  call to UFSD cannot be made.
- Nothing is mounted at the document root, or the mount is at another path.
- The file or the directory is not in the image.

The Parmlib keyword #cmd("UFS=0") switches the file system off. HTTPD then
has no handle for UFSD, asks for no session, and every path that no route
claims gets a 404, not a 503. Leave the keyword at its default if you want to
serve files. A route with a program is dispatched without the file system.

When every static request gets a 503, UFSD does not run or it is not of the 2.0
line. When every static request gets a 404, look for #cmd("HTTPD046E") on the
console first. Then check in this order: that UFSD runs, that
the image is mounted (the operator command #cmd("F UFSD,MOUNT LIST") shows the
mounts), that the mount point is the value of #cmd("DOCROOT"), and that the file
is in the image. See also @ug-trouble.

== What Can Go Wrong <ug-static-wrong>

#idx("troubleshooting", "static files")
- *A binary file arrives damaged.* Its extension is not in the table, so HTTPD
  sent it as text (@ug-static-mime).
- *Text shows wrong characters.* The file in the image is not in IBM-1047, or
  the upload of the image was not binary.
- *A file gives 403, and the same file gives 200 for another user.* UFSD
  refuses the user who sent the request, by the mode and the owner of the file
  or of a directory on the path. A request with no login reads as nobody
  (@ug-static-identity).
- *A link to a directory gives 404.* The link has no closing slash
  (@ug-static-dirs).
- *A file with a double dot in its name is not found.* HTTPD refuses any path
  with two dots in a row (@ug-static-path).
- *A directory gives 404 although it has an index file.* A route other than the
  one of the directory URL claims the file (@ug-static-index).
- *A request gets 400.* The path holds #cmd("//") or a part #cmd(".") or
  #cmd("..") (@ug-static-path). A program that builds a URL from two parts, both
  with a slash, sends #cmd("//").
- *A browser shows an old copy of a file.* Among the files,
  only HTML documents get #cmd("Cache-Control: no-store"), and HTTPD sends no
  #cmd("Last-Modified") or #cmd("ETag") for any file. The browser decides by
  its own rules for the others.
- *The change of #cmd("DOCROOT") has no effect.* HTTPD reads the Parmlib at
  start only. Restart it (@ug-ops).
