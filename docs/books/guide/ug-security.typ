#import "../bookmaster/bookmaster.typ": *

= Authentication and Security <ug-security>

#idx("authentication")#idx("security")#idx("RACF")#idx("RAKF")
HTTPD checks every request against the routes of the Parmlib member
(@ug-routes). A route can ask the client for a user ID and a password, and it
can ask the security product whether that user may use a resource. This
chapter shows the four ways a route can ask, what the client sees, how long a
login lasts, which identity the server itself uses, and what HTTPD does not
do. The syntax of the route lines is in @ug-routes. The display modules that
show the logins are in @ug-ops. The rules are described in full in 'Routes and
Authentication Policy' in the _HTTPD Reference_.

The examples use the member from @ug-routes-mvsmf, the user ID #cmd("IBMUSER")
and the host name #cmd("localhost"). The passwords in the captures are masked.

== How a Request Is Checked <ug-security-flow>

#idx("authentication", "two stages")#idx("401")#idx("403")
HTTPD checks a request in two stages, before it serves a file or links to a
module. This holds for the methods GET, HEAD, PUT, POST and DELETE, for #cmd("MOD")
routes and for #cmd("LOC") routes alike.

+ *Who are you?* If the route needs a login and the client has none, HTTPD
  answers with a request to log in. The answer depends on the #cmd("AUTH=")
  mode of the route.
+ *May you?* This stage applies only to a route with #cmd("RES="). HTTPD asks
  the security product whether the user may read the resource. If not, the
  answer is 403.

HTTPD finds the user in the request itself. It tries these sources in this
order and takes the first one that gives a user:

+ the cookie #cmd("Sec-Token"),
+ the cookie #cmd("LtpaToken2"),
+ the header #cmd("Authorization: Bearer") with a session token,
+ the header #cmd("Authorization: Basic") with user ID and password.

#idx("login", "bound to the address")
The login is bound to the address of the client. A token that was issued to
one address does not work from another. HTTPD handles the request as if it did
not carry that token, and tries the next source. From HTTPD 4.6.0 this holds on
every route. An older HTTPD refuses the token only where the route asks for a
login: on a public route, a module still sees the user of the token.

Every route accepts every source. The #cmd("AUTH=") mode of a route does not
choose the source. It decides only what a client without a login gets.

HTTPD changes the user ID and the password to upper case and uses the first 8
characters of each.

== AUTH=: What a Route Asks For <ug-security-auth>

#idx("AUTH=")#idx("AUTH=NONE")#idx("AUTH=BASIC")#idx("AUTH=FORM")#idx("AUTH=TOKEN")
Each route has one of four modes.

#tab(caption: [The values of AUTH=])[
  #table(columns: (0.8in, 1.2in, 1fr),
    [Mode], [Client without a login], [Use it for],
    [#cmd("NONE")], [Served.], [Public content.],
    [#cmd("BASIC")], [401 with a Basic challenge.], [Tools such as curl, and
      browsers that show a password dialog.],
    [#cmd("FORM")], [302 to the login page.], [Pages for people at a browser.],
    [#cmd("TOKEN")], [401 without a challenge.], [REST clients and scripts.],
  )
]

A route without #cmd("AUTH=") and without #cmd("RES=") is #cmd("NONE"). A route
with #cmd("RES=") and without #cmd("AUTH=") is #cmd("BASIC"). Write the mode on
every route, so that the member says what you mean. A mode that does not exist
refuses the start (@ug-config).

=== NONE

#idx("public route")
The route is public. HTTPD checks no login. The same holds for a path that no
route claims.

#screen(raw(read("../ex/ug-security/pub-open.txt")))

=== BASIC

#idx("Basic authentication")#idx("WWW-Authenticate")
A client without a login gets the status 401 and a Basic challenge. The
challenge names the realm (@ug-security-realm). A browser shows a password
dialog. The body is the text #cmd("401 Unauthorized"), and the response has
#cmd("Cache-Control: no-store").

#screen(raw(read("../ex/ug-security/basic-no-credentials.txt")))

A wrong password and an unknown user get the same answer, so a client cannot
tell which of the two it was.

#screen(raw(read("../ex/ug-security/basic-bad-password.txt")))
#screen(raw(read("../ex/ug-security/basic-unknown-user.txt")))

A correct password gets the file.

#screen(raw(read("../ex/ug-security/basic-good-password.txt")))

If the request has the header #cmd("X-CSRF-ZOSMF-HEADER"), whatever its value,
HTTPD leaves out the #cmd("WWW-Authenticate") header. The answer is still 401.
A browser then shows no password dialog.

=== FORM

#idx("form login")#idx("Sec-Token")#idx("Sec-Uri")#idx("/login")#idx("/logout")
A client without a login that sends a GET is sent to the login page. HTTPD
answers 302 with #cmd("Location: /login"). It stores the address that the
client asked for in the cookie #cmd("Sec-Uri"), encoded in base64, so that it
can send the user back after the login.

#screen(raw(read("../ex/ug-security/form-1-redirect.txt")))

The login page loads its picture #cmd("/favicon.ico") before the login. From
HTTPD 4.7.0 a file of the login page, #cmd("/login.")#var("ext") or
#cmd("/favicon.")#var("ext") directly under #cmd("/"), does not take the place
of the address that the user asked for. If such a GET needs a login, the answer
is the same 302, but it does not set #cmd("Sec-Uri"). The address remembered
before stays. With none, the login ends at #cmd("/").

The login page asks for a user ID and a password. The fields allow 8
characters.

#screen(raw(read("../ex/ug-security/form-login-fields.txt")))

The form sends a POST to #cmd("/login") with the fields #cmd("userid") and
#cmd("password"). A wrong password gets the page again, with the text
#cmd("Invalid userid or password"). The status is 200. HTTPD closes the
connection after every POST that has a body, so it does so after a failed login
and after a successful one:

#screen(raw(read("../ex/ug-security/form-2-post-bad.txt")))

A correct password gets the status 303 back to the address in #cmd("Sec-Uri").
HTTPD deletes #cmd("Sec-Uri") and sets the cookie #cmd("Sec-Token"). The
console shows #cmd("HTTPD007I") (@ug-security-console).

#screen(raw(read("../ex/ug-security/form-3-post-good.txt")))

The client sends the cookie with every later request, and the page is served:

#screen(raw(read("../ex/ug-security/form-4-use-cookie.txt")))

A GET of #cmd("/logout") ends the login. HTTPD clears both cookies:

#screen(raw(read("../ex/ug-security/form-5-logout.txt")))

After that the page asks for a login again.

#screen(raw(read("../ex/ug-security/form-6-after-logout.txt")))

A request with another method than GET or POST to a #cmd("FORM") route gets the
status 200 and a text that says #cmd("Invalid REQUEST_METHOD"). The form is for
browsers. Use #cmd("BASIC") or #cmd("TOKEN") for a program.

=== TOKEN

#idx("token")#idx("LtpaToken2")#idx("bearer token")
A client without a login gets the status 401, and HTTPD never sends a
challenge, whatever the request holds.

#screen(raw(read("../ex/ug-security/token-no-credentials.txt")))

The mode does not mean that Basic is refused. A request with a Basic header is
checked and served, like any other route.

#screen(raw(read("../ex/ug-security/token-with-basic.txt")))

A client that wants a token asks mvsMF for it. A POST to
#cmd("/zosmf/services/authenticate") with a Basic header returns a session
cookie #cmd("LtpaToken2"):

#screen(raw(read("../ex/ug-security/token-1-authenticate.txt")))

HTTPD accepts that cookie on its own #cmd("TOKEN") routes, too:

#screen(raw(read("../ex/ug-security/token-2-use-cookie.txt")))

The same cookie opens #cmd("/zosmf/info"). The next capture sends the cookie
without a password:

#screen(raw(read("../ex/ug-security/token-3-info-with-cookie.txt")))

The route #cmd("/zosmf/services/authenticate") is #cmd("AUTH=NONE") in the
member. HTTPD does not ask for a login there, because mvsMF does it itself.
A wrong password gets a 401 from mvsMF, with a JSON body:

#screen(raw(read("../ex/ug-security/token-4-bad-password.txt")))

When a request that mvsMF does not own has no login, you see the bare 401:

#screen(raw(read("../ex/ug-security/mvsmf-token-without.txt")))

=== When to Use TOKEN

#idx("TOKEN", "when to use")
Use #cmd("TOKEN") for routes that programs call, such as the REST API of
mvsMF. A program should get a plain 401 and handle it, not a login page or a
Basic challenge that it does not understand. A user at a browser does better with
#cmd("FORM"). A user of curl is fine with #cmd("BASIC"). The three modes
accept the same credentials, so a mix on one server causes no conflict.

== The Realm <ug-security-realm>

#idx("REALM")#idx("realm")#idx("HTTPD424W")
The keyword #cmd("REALM") names the server in the Basic challenge. The captures
above show #cmd("realm=\"MVS.EXAMPLE\""). The default is the SMF ID of the
system, with at most four characters. If the system has none, the default is
#cmd("MVS"). A value has 1 to 64 characters. It must not contain a control
character or one of the characters double quote, backslash, #cmd("<"),
#cmd(">") and #cmd("&"). Another value gives #cmd("HTTPD424W"), and the default
stays. The line #cmd("HTTPD136I") of #cmd("D C") shows the realm in effect
(@ug-config).

== How Long a Login Lasts <ug-security-session>

#idx("SESSION_TIMEOUT")#idx("SESSION_MAXAGE")#idx("session")#idx("credential cache")
HTTPD keeps what a client proved. For a Basic request it keeps an entry that
it finds by the address, the user ID and the password, with the RACF identity
that RACF returned. For a form login and for a token it keeps a session of its
own. Two keywords limit the time:

#tab(caption: [The limits of a login])[
  #table(columns: (1.7in, 0.6in, 1fr),
    [Keyword], [Default], [Meaning],
    [#cmd("SESSION_TIMEOUT")], [30], [Minutes without use. Every request that
      uses the login starts the time again. From HTTPD 4.7.0 a request whose
      token HTTPD refuses does not use it.],
    [#cmd("SESSION_MAXAGE")], [480], [Minutes since the login, whatever the
      client does. Requests do not extend it.],
  )
]

Both values are in minutes. The value 0 switches a limit off. Both values go
from 0 to 65535. HTTPD removes the expired logins about once a minute, so
a login can last up to a minute longer than the limit says.

The limits must be longer than #cmd("CLIENT_TIMEOUT"), which counts in seconds.
A login that expires while a request is still read would be dropped under the
request. HTTPD compares the limits at the end of the start and warns:

#screen(raw(read("../ex/ug-config/warn-session-unsafe.txt")))

#cmd("HTTPD026E") is for #cmd("SESSION_TIMEOUT") and #cmd("HTTPD032E") for
#cmd("SESSION_MAXAGE"). The server starts. Raise the value. @ug-config shows
the member.

HTTPD keeps at most 256 logins. When the store is full, a new login is
rejected. A single client can hold at most 16 sessions. If it asks for a 17th,
HTTPD ends the client's session that has been idle the longest, but only if it
has been idle for at least 60 seconds. Otherwise the new login is refused, and the
form answers #cmd("Login failed, no session available"). Log out when a
script is done, so that it does not use up its places.

== A Changed RACF Password and the Cached Login <ug-security-pwchange>

#idx("password change")#idx("credential cache")#idx("stale credential")
A Basic request does not call RACF every time. HTTPD looks up the address, the
user ID and the password in its cache first. If it finds them, the request is
answered from the cache. This is why a Basic route is cheap. It has a
consequence when a password changes in RACF.

- *The new password works at once.* It is not in the cache, so HTTPD asks RACF.
- *The old password still works until the cached login ends.* A cache hit does
  not ask RACF. The login ends when it has been idle for #cmd("SESSION_TIMEOUT"),
  when it is older than #cmd("SESSION_MAXAGE"), or when a logout ends it.
  A client that uses the old password all the time keeps the login alive until
  #cmd("SESSION_MAXAGE"), counted from the first request. Requests do not
  extend that.

To make a changed password take effect for everyone at once, stop and start
HTTPD. That drops all logins.

*From HTTPD 4.5*, a login that starts a session of its own checks the cached
password with RACF again. This happens with a form login and with the
authenticate request of mvsMF. If RACF refuses it, HTTPD marks the cached login
as stale:

- RACF refuses with the return codes 4 (user not defined), 8 (wrong password),
  12 (password expired) or 28 (access revoked). Any other failure says nothing
  about the password. HTTPD then leaves the cache alone and writes
  #cmd("HTTPD009W").
- HTTPD never serves a stale login, not for the old password and not for a
  token.
- A stale login is removed after 10 minutes. The next login or the clean-up
  does this.
- If RACF accepts the password again within these 10 minutes, the mark is
  cleared.
- The form shows #cmd("Invalid userid or password") when RACF refuses the cached
  password.

A plain Basic request with the old password is not checked against RACF. It
stays in the cache until it ends or until a login of the kinds above marks it.

#note[HTTPD 4.4 and earlier never mark a login as stale. The old password
stays valid for Basic requests until the cache entry expires.]

== The Identity of the Server <ug-security-stc>

#idx("STCUSER")#idx("STCGROUP")#idx("ACEE")#idx("HTTPD004I")#idx("HTTPD004W")
#idx("started task identity")
RAKF 1.2.x (TK5 before Update 6) has no table of started procedures. It gives
every started task the same account, STC/STCGROUP. RAKF 2 (TK5 Update 6,
MVS/CE) gives a started task the user that has the name of its procedure, and
STC/STCGROUP when there is no such user (message #cmd("RAKF0010I")). On a
standard RAKF profile set the group STCGROUP has ALTER access to every data
set. HTTPD does not want that. At the start it logs on as a user ID of its own,
with RACINIT and no password. The server then runs in the group of the entry of
this user, with every level of RAKF. The group of #cmd("STCGRP") does not change
that.

#note[*A defect* (httpd\#612): #cmd("HTTPD004I") shows the group that HTTPD
asked for, not the group that it runs in.]

The user ID and the group come from the PARM string of the procedure, not from
the Parmlib member:

```
//HTTPD    EXEC PGM=HTTPD,REGION=8M,TIME=1440,
//            PARM='STCUSER=&STCUSER STCGROUP=&STCGRP'
```

The procedure has the symbols #cmd("STCUSER") (default #cmd("HTTPD")) and
#cmd("STCGRP") (default #cmd("STARTED")). You can override them in the START
command:

#screen(```
S HTTPD,STCUSER=WEBSRV,STCGRP=WEBGRP
```)

The messages tell what happened. They appear in every start capture of this
guide:

#screen(raw(read("../ex/ug-ops/start-healthy.txt")))

- #cmd("HTTPD004I STC IDENTITY SET TO HTTPD/STARTED VIA RACINIT") says that
  the server runs as the user ID shown. The group shown is the one it asked
  for.
- #cmd("HTTPD004W") says that the logon failed, for example because the user
  ID is not defined. The server keeps the identity that the task had, which
  is the more powerful one. Define the user ID and start again.
- #cmd("HTTPD003W") says that the server could not enter supervisor state for
  the logon. It also keeps the identity that the task had.
- #cmd("RAKF0004 INVALID ATTEMPT TO ACCESS SYSTEM:  USER:HTTPPRB") belongs to
  a good start from HTTPD 4.5.1. It is the refusal of the test logon that the
  server makes after #cmd("HTTPD004I") (@ug-security-open). A start with
  #cmd("HTTPD042W") is not a good start, and neither is a start without this
  line, unless a user #cmd("HTTPPRB") is defined.

The user ID of #cmd("STCUSER") needs READ access to the Parmlib member and to
the document root. A server module that sets no identity of its own uses the
identity of the task.

At the stop the server puts the old identity back before it releases its APF
authorization. The authorization was taken under the old account and is given
back under the same account. With RAKF 2 the old account is the user that has
the name of the procedure, so the group of that user needs READ on the profile
for SVC 244, unless every library of the #cmd("STEPLIB") is on the APF list
(@ug-install-rakfsetup). 'The
Started Task and the Package' in the _HTTPD Reference_ explains the order.

== Lua Scripts Run With the Identity of the Server <ug-security-lua>

#idx("HTTPLUA", "identity of a script")#idx("Lua script", "data sets")
#idx("data set", "access by a Lua script")#idx("script identity")
#note[*Read this before you put a Lua script on the server.* A script uses data
sets with the rights of the server, not with the rights of the user who is
logged on. #cmd("AUTH=") and #cmd("RES=") decide who may call a script. They do
not limit the data sets that the script can use. *Never use a value from a
request as a data set name without checking it.*]

HTTPLUA 1.0.0, the server module for Lua, does not log on as the user of the
request. When a script opens a data set, the security system checks the open
against the identity that the address space of HTTPD has at that moment.
Normally this is the user ID of #cmd("STCUSER") (@ug-security-stc). A script on
a public route and a script behind a login have the same access to data sets.
UFS files are different: HTTPLUA opens them with the rights of the user of the
request, or as _nobody_ when the request has no login.

#note[*A defect* (httpd\#176): the identity belongs to the whole address space
and not to one request. mvsMF switches it to the user of its request. When mvsMF
requests overlap, that identity can also stay after they have ended. A script can
then open data sets with the rights of that user, which can be more than the
server has.]

=== Who May Put a Script on the Server <ug-security-lua-trust>

#idx("Lua script", "who may install one")#idx("sandbox", "none for Lua scripts")
#idx("debug library")#idx("os.wto()")
*Let only people you trust put scripts on the server.* HTTPLUA does not run a
script in a sandbox. A script, and each Lua module that it loads, runs inside
HTTPD with wide rights:

- The script uses data sets with the rights of the server, as described above.
- It has the whole #cmd("debug") library of Lua.
- It can write any text to the console with #cmd("os.wto()"). It can fill the
  console and imitate the messages of other programs, and a console automation
  also acts on an imitated message. It cannot issue a command this way.
- The functions that act on the whole system are disabled unless you enable them
  (@ug-security-lua-sysfunc). Disabling them does not make a sandbox.

So limit who may write to the directories and data sets that hold scripts and Lua
modules. @ug-security-lua-require names the data sets that #cmd("require()")
searches. Limit also who may create these data sets.

=== Where require() Looks for a Module <ug-security-lua-require>

#idx("require()", "where modules come from")#idx("module", "of a Lua script")
#idx("LUA370.LUA")#idx("LUA370.LOCAL.LUA")#idx("LUA370.SHARE.LUA")
Unless #cmd("CGILUA_PATH") or #cmd("LUA_PATH") sets another list, HTTPLUA 1.0.0
looks for a module as a member of these data sets, in this order:

+ #cmd("LUA370.LUA")
+ #cmd("LUA370.LOCAL.LUA")
+ #cmd("LUA370.SHARE.LUA")

#idx("CGILUA_PATH")#idx("SYSENV", "CGILUA_PATH")
*Load modules from other places.* Set #cmd("CGILUA_PATH"):

+ Add a line to the data set of the DD name #cmd("SYSENV") of the HTTPD
  procedure, or of the DD #cmd("ENVIRON") if there is no #cmd("SYSENV"). A
  procedure with neither DD needs one (@ug-security-lua-sysfunc shows the
  statement). For example:

  #screen(```
  CGILUA_PATH=HTTPD.LUA(?);LUA370.LUA(?)
  ```)

  The value is a list of templates, separated by #cmd(";"), in which #cmd("?")
  stands for the name of the module. A template names a data set, such as
  #cmd("HTTPD.LUA(?)"), or a UFS file, such as #cmd("/www/lib/?.lua").
+ Stop HTTPD and start it again.

#idx("LUA_PATH")
- #cmd("CGILUA_PATH") replaces the whole list. Name in it each of the
  #cmd("LUA370") data sets that you still need.
- Keep the value on one line; a line cannot be continued.
- #cmd("LUA_PATH") works too, and there #cmd(";;") stands for the list above:
  #cmd("LUA_PATH=HTTPD.LUA(?);;"). In #cmd("CGILUA_PATH"), #cmd(";;") has no
  such meaning. When both are set, #cmd("CGILUA_PATH") applies.

Let only the administrators of the server write the data set of #cmd("SYSENV"),
since it says where modules come from.

=== Values From a Request

A script finds what the client sent in the table #cmd("http.vars"): the query
parameters (#cmd("QUERY_")...), the form fields (#cmd("POST_")...), the headers
(#cmd("HTTP_")...) and the path (#cmd("REQUEST_PATH")). The client chooses all
of them.

- Do not make a data set name from such a value. Keep the names that the script
  may use in a list in the script. Let the value select one of them, and answer
  with an error when it selects none.
- The same holds for a part of a name, such as a member or a qualifier.
- A name without a #cmd("/") is a data set name and not a UFS path. A value that
  a script uses as a whole file name can therefore leave UFS.
- Checking for a #cmd("/") is not enough. A name that starts with a quote or with
  #cmd("DD:") is not a UFS path either.
- *Never give data from a request to #cmd("load()").* It runs the text as Lua
  code, and that code can do all that the script can do.
- Do not pass such a value to #cmd("dofile()"), #cmd("loadfile()") or
  #cmd("require()") either. They load Lua code. The same holds for the functions
  of @ug-security-lua-sysfunc, where they are enabled.

=== Functions That Act on the Whole System <ug-security-lua-sysfunc>

#idx("CGILUA_SYSFUNCS")#idx("SYSENV", "CGILUA_SYSFUNCS")
#idx("system functions", "in a Lua script")#idx("disabled by the server configuration")
#idx("os.cmd()")#idx("os.herc()")#idx("os.storage()")#idx("os.execute()")
#idx("os.wtor()")
Five functions of the Lua library #cmd("os") act on the system as a whole.
HTTPLUA 1.0.0 disables them, and they stay disabled until the configuration of
the server enables them.

#tab(caption: [The functions that are disabled by default])[
  #table(columns: (2.0in, 1fr),
    [Function], [What it does when it is enabled],
    [#cmd("os.cmd(command)")], [Issues an operator command of MVS.],
    [#cmd("os.herc(command)")], [Issues a command of Hercules.],
    [#cmd("os.storage(address, length)")], [Reads storage. The address is a
      string of hexadecimal digits.],
    [#cmd("os.execute(program)")], [Runs a program.],
    [#cmd("os.wtor(text)")], [Sends a message to the operator and waits for the
      reply.],
  )
]

A disabled function returns #cmd("nil") and the message
#cmd("disabled by the server configuration"), and the script goes on. A script
cannot enable the functions while HTTPD runs.

*See what a script gets.* This script issues the operator command #cmd("D T"),
which shows the time:

#screen(raw(read("../ex/ug-security/lua-sysfunc.lua")))

It is the file #cmd("/www/cmd.lua") on the route
#cmd("MOD=HTTPLUA *.lua AUTH=BASIC"). Without the setting it answers:

#screen(raw(read("../ex/ug-security/lua-sysfunc-disabled.txt")))

*Enable the functions.* The setting is for the whole server: every script on
every route then has all five, also a script on a public route. Check your
scripts before you do this.

+ Add this line to the data set of the DD name #cmd("SYSENV") of the HTTPD
  procedure. The value is #cmd("YES") in capital letters. Any other value, and a
  missing line, leave the functions disabled. Blanks before the name and around
  the #cmd("=") do not matter.

  #screen(```
  CGILUA_SYSFUNCS=YES
  ```)

  A procedure without a #cmd("SYSENV") DD can use a DD #cmd("ENVIRON") instead.
  If it has neither, add one, for example:

  #screen(```
  //SYSENV   DD  DSN=SYS2.PARMLIB(HTTPENV),DISP=SHR
  ```)

  Do not code #cmd("FREE=CLOSE") on this DD: HTTPLUA reads it for every request.
+ Let only the administrators of the server write this data set, and make sure
  that the user ID of #cmd("STCUSER") cannot write it. A script that can write it
  can enable the functions for the next start of HTTPD.
+ Stop HTTPD and start it again.
+ Call the script again:

  #screen(raw(read("../ex/ug-security/lua-sysfunc-enabled.txt")))

  #cmd("os.cmd()") returns a number. The answer of the operator command goes to
  the console and not to the script. The console shows:

  #screen(raw(read("../ex/ug-security/lua-sysfunc-console.txt")))

#idx("HTTPD506I")
#cmd("HTTPD506I") says that the functions are enabled. It comes once, with the
first request for a script after the start of HTTPD. HTTPLUA reads the setting at
that request and keeps it until HTTPD stops. A change while HTTPD runs has no
effect, neither way.

*Disable the functions again.* Remove the line, or put a #cmd("*") in column 1.
Then stop HTTPD and start it again.

#idx("HTTPD507E")#idx("CGI_CONTEXT_POINTERS", "HTTPLUA")
HTTPLUA keeps the setting in a context block that HTTPD gives it. When HTTPD has
no block left, the functions stay disabled, whatever the setting says, and every
request that runs a script writes
#cmd("HTTPD507E HTTPLUA: system functions disabled, no context block"). Raise
#cmd("CGI_CONTEXT_POINTERS") in the Parmlib member and restart HTTPD.

These two messages come from HTTPLUA, so the _HTTPD Reference_ does not list
them.

=== Data Sets With HTTPLUA 1.1.0 <ug-security-lua-next>

#idx("HTTPLUA", "1.1.0")#idx("data set", "login for a Lua script")
From HTTPLUA 1.1.0 on, a script needs a logged-in user to access data sets. A
script on a public route that uses data sets stops working with HTTPLUA 1.1.0.
Look for such scripts now, and plan a route with a login for them.

=== What the User ID of the Server May Do

#idx("STCUSER", "access rights")#idx("RAKF", "access of the server")
Whatever the security system allows the user ID of #cmd("STCUSER"), it allows
every script. So give this user ID only what the server and your scripts need:

- READ on the data sets that the server needs itself (@ug-security-stc).
  Beyond that, only the access that your scripts and server modules need.
- No Operations authority.
- No connection to the group #cmd("ADMIN") or #cmd("STCGROUP"). On TK5 Update 6
  and MVS/CE the profile #cmd("DATASET *") gives both groups ALTER.

On the same two systems the profile #cmd("DATASET *") also gives every user
READ. The user ID of the server can therefore read every data set that no
narrower profile protects, and so can a script. Give the data sets that must
not be read through the web server a profile of their own.

=== When the Logon of the Server Fails

#idx("HTTPD004W", "Lua scripts")
When the server writes #cmd("HTTPD004W") or #cmd("HTTPD003W") at the start, it
keeps the identity that the task was started with, and every script runs with
it. When that is #cmd("STC") in the group #cmd("STCGROUP"), this is a very
powerful account: on the stock profiles it has ALTER on every data set
(@ug-install-rakfsetup). The server does not stop by itself. Stop it, correct
the user ID and start it again.

== A Security System That Accepts Any User ID <ug-security-open>

#idx("HTTPD042W")#idx("HTTPPRB")#idx("RAKF0001")#idx("RAKF0002")
#idx("RAKF0003")#idx("RAKF0004")#idx("RAKF0009")
#idx("security system", "accepts any user ID")
HTTPD has no user database. A login is a question to the security product:
is this user ID valid with this password? The answer is only worth something
if the product says no to a user it does not know.

*RAKF 1.2.x can say yes to everybody.* RAKF 1.2.x, the version on TK5 before
Update 6, keeps
its users in a table that it loads at the IPL from the member
#cmd("SYS1.SECURE.CNTL(USERS)"). When the table is missing or invalid, RAKF
1.2.x has nobody to compare with. It answers every logon with return code 0
and hands back the account #cmd("STC") in the group #cmd("STCGROUP"), the
account that it gives to every started task. With a valid table, RAKF 2 (TK5
Update 6, MVS/CE) refuses a user that it does not know.

An invalid table is easy to make. On RAKF 1.2.x (TK5 before Update 6) a line
with a blank password is enough: the load stops with #cmd("RAKFUIDS2") and #cmd("RAKFUIDSX")
(@ug-install-rakfsetup), and nothing of the table is loaded.

#note[This was measured on TK5 before Update 6. TK4- was not measured. The
statements in this section about RAKF 1.2.x are for TK5 before Update 6.]

*TK5 Update 6 does not get this far.* #idx("TK5 Update 6", "user table")
#idx("IEF174I")
Update 6 has RAKF 2.1.1. When its user table is invalid at the IPL, the system
does not come up. JES2 does not start, so there is no HTTPD that could write
#cmd("HTTPD042W"). This was measured with two invalid lines, one without a
group name and one with an Operations flag that is neither #cmd("Y") nor
#cmd("N"). The console of the first:

#screen(raw(read("../ex/ug-security/u6-ipl-bad-table.txt")))

On a running system the same mistake does no harm yet. #cmd("S RAKFUSER") ends
with #cmd("RAKFUIDS2"), #cmd("RAKFUIDSX") and the abend U0200, and the old
table stays in force. Change the users with the RAKF commands, not by editing
the member (@ug-install-rakfsetup). After every change of
#cmd("SYS1.SECURE.CNTL(USERS)") run #cmd("S RAKFUSER") and look for #cmd("RAKFUIDS4  USER TABLE UPDATED")
before the next IPL.

=== How HTTPD Reacts

HTTPD 4.5.1 and later look for this state themselves. At the start, after the
logon of the started task, the server makes a test logon with the user ID
#cmd("HTTPPRB") and a password that cannot be right. A security product that
checks refuses it. RAKF writes #cmd("RAKF0004") for it, and that is the line
you see in every healthy start (@ug-ops-start-healthy). RAKF 1.2.x (TK5 before
Update 6) without its
user table does not refuse the logon, but hands back the account #cmd("STC").
From HTTPD 4.6.0 the server gets no account that belongs to another user ID.
It sees a refusal with the return code 8 instead, and it asks a second time,
with the user ID #cmd("STC") and the same password. A security product that
accepts a test logon accepts any user ID. The server then writes

#screen(```
HTTPD042W SECURITY SYSTEM ACCEPTS ANY USERID, ALL LOGINS REFUSED
```)

and goes on with the start. From HTTPD 4.6.0 the logon of the started task
fails in this state too. RAKF hands back the account #cmd("STC") and not the
user that was asked for, so the server writes
#cmd("HTTPD004W RACINIT ENVIR=CREATE FAILED FOR HTTPD/STARTED RC=8") in place of
#cmd("HTTPD004I"), and the task keeps the identity that it was started with.

The server runs, and it refuses every login:

- A Basic request with a user ID and a password gets 401, as for a wrong
  password.
- A login with the form (@ug-security-auth) shows the login page again with
  the text #cmd("Invalid userid or password").
- A request for a route with #cmd("AUTH=TOKEN") gets 401.
- A request that needs no login (@ug-security-exempt) is served as before.

The refusal is the same for every user ID, also for the ones that you have
defined. HTTPD writes no message for a refused login, and RAKF writes none
either, because the server does not ask it. Only #cmd("HTTPD042W") tells you,
once, at the start. The next capture shows a start in this state. The system
had neither the user table nor the profile table of RAKF:

#screen(raw(read("../ex/ug-security/open-start.txt")))

A client that tries to log in sees only the 401:

#screen(raw(read("../ex/ug-security/open-refused-token.txt")))

=== How to Recognise It

Look at the console at the start. These lines say that RAKF has no valid table:

#tab(caption: [Signs of a RAKF without tables])[
  #table(columns: (0.95in, 1fr),
    [Message], [Meaning],
    [#cmd("HTTPD042W")], [HTTPD found that the product accepts any user ID.
      This is the sign that counts. The server writes it once, at the start.],
    [#cmd("HTTPD004W")], [From HTTPD 4.6.0, with #cmd("RC=8"), in place of
      #cmd("HTTPD004I"): the started task did not get its own user, and it
      keeps the account #cmd("STC").],
    [#cmd("RAKF0001"), #cmd("RAKF0002")], [RAKF has no valid user table
      (#cmd("USERID TABLE INVALID OR MISSING")) and lets the task in
      (#cmd("STC ACCESS ALLOWED")). In the capture the pair appears three
      times: for the logon of the started task, for #cmd("HTTPPRB") and for
      #cmd("STC").],
    [#cmd("RAKF0003"), #cmd("RAKF0009")], [RAKF has no valid profile table
      (#cmd("RESOURCE TABLE INVALID/MISSING")). The second line names the
      data set or the resource that was checked. You see the pair for each
      check, also before #cmd("HTTPD000I").],
  )
]

The two kinds of line do not always come together. A rejected user table gives
#cmd("RAKF0001"), #cmd("RAKF0002") and #cmd("HTTPD042W") and no
#cmd("RAKF0003"). In a healthy start, with no user #cmd("HTTPPRB") defined,
there is exactly one RAKF line from the server, #cmd("RAKF0004") for
#cmd("HTTPPRB"), and no #cmd("HTTPD042W").

The display module HTTPDSRV shows the state in the row
#cmd("httpd->sec_open") of the server block (@ug-ops-dm-dsrv). The row says
#cmd("NO") in a healthy server and #cmd("YES, LOGIN REFUSED") in this state.
You can read the row in a browser only if a route lets you reach HTTPDSRV
without a login, because the display modules need a login like any other
route. Otherwise read the start messages.

=== What to Do

+ Correct the tables before the IPL. With RAKF 2.0.0 or later use the RAKF
  commands. With RAKF 1.2.x, check #cmd("SYS1.SECURE.CNTL(USERS)") and
  #cmd("SYS1.SECURE.CNTL(PROFILES)") against @ug-install-rakfsetup: the
  passwords, the columns and the order of the lines. Then run #cmd("S RAKFUSER")
  and #cmd("S RAKFPROF") and read the console.
+ After the IPL, read the log for the lines of the table load. The lines
  #cmd("RAKFPROF7  RAKF PROFILES UPDATED") and #cmd("RAKFUIDS4  USER TABLE UPDATED")
  say that the tables are loaded. The lines
  #cmd("RAKFUIDS2  INPUT DATA INVALID OR OUT OF SEQ.") and
  #cmd("RAKFUIDSX  ** PROGRAM TERMINATED **") say that the user table was
  rejected.
+ *Restart HTTPD* (@ug-ops-restart). The server makes its test once, at the
  start, and does not look again. A server that wrote #cmd("HTTPD042W")
  refuses logins until it is stopped and started, also after RAKF is
  repaired.
+ Read the start again. A good start has #cmd("RAKF0004") for #cmd("HTTPPRB")
  and no #cmd("HTTPD042W").

RAKF has to be active before HTTPD asks it anything. On TK5 the member
#cmd("SYS1.PARMLIB(RAKFINIT)") holds the word #cmd("YES"), and RAKF then
becomes active at the IPL without a question at the console. This is an
operating hint and not something that HTTPD checks. If RAKF was not active
when HTTPD started, the logon of the started task fails with
#cmd("HTTPD004W RACINIT ENVIR=CREATE FAILED ... RC=32") (@ug-trouble-stc).

=== Two More Rules

- *The user ID #cmd("HTTPPRB") is reserved.* Do not define a user with this
  name. The server makes one failed logon with it at every start. For a user
  of that name it would be one failed password attempt each time. With such a
  user, HTTPD 4.6.0 also makes the second test logon, with #cmd("STC"), on a
  healthy system. That one is refused too, and the start writes no
  #cmd("HTTPD042W"). On TK5 Update 5 RAKF then writes #cmd("RAKF0004") for
  #cmd("HTTPPRB") and for #cmd("STC"), on MVS/CE only for #cmd("STC").
- *The user ID #cmd("STC") is no login.* HTTPD refuses a login with this user
  ID in every case, because it is the account that RAKF gives to a started
  task without a user of its own, and that RAKF 1.2.x (TK5 before Update 6)
  gives to every logon without a user table. The client sees the 401 or the login page, and no message is written.

The test needs the same supervisor state as the logon of the started task. If
the server could not enter it (#cmd("HTTPD003W")), it makes no test and
writes no #cmd("HTTPD042W"). Cure #cmd("HTTPD003W") first (@ug-trouble-stc).

HTTPD before 4.5.1 does not look for this state and has no
#cmd("HTTPD042W"). Use HTTPD 4.5.1 or later where RAKF 1.2.x runs (TK5 before
Update 6).

== RES=: Checking a Profile <ug-security-res>

#idx("RES=")#idx("FACILITY class")#idx("HTTPD425W")#idx("RAKF")#idx("403")
A route with #cmd("RES=class:resource") adds the second stage. After the user
is known, HTTPD asks the security product whether the user may READ the
resource. HTTPD asks under the identity of the user, not under that of the
server. The profile belongs to you. HTTPD names none.

```
LOC=/admin/*    AUTH=BASIC RES=FACILITY:HTTPD.ADMIN
LOC=/denied/*   AUTH=BASIC RES=FACILITY:HTTPD.DENIED
```

On RAKF you define the profiles in the class #cmd("FACILITY") and permit the
users. RAKF prints this when you do. It reminds you to activate the
change:

#screen(raw(read("../ex/ug-security/rakf-define.txt")))

The lines say that the changes are not active until RAKFPROF has run.

A user who may read the resource gets the file:

#screen(raw(read("../ex/ug-security/admin-allowed.txt")))

A user who may not gets 403:

#screen(raw(read("../ex/ug-security/denied-403.txt")))

In this lab, #cmd("IBMUSER") may read #cmd("HTTPD.ADMIN"). The capture above
shows no permit for #cmd("HTTPD.DENIED"), and the user gets the 403. The 403 has the body
#cmd("403 Forbidden"). A user without a login never reaches this stage. The
user gets the 401 of the first stage.

#note[*A profile that does not exist can permit everybody.* When the security
product answers that no profile covers the resource (return code 4), HTTPD
counts the request as permitted. Whether the product gives that answer for an
unprotected resource depends on its settings. If it refuses instead (return
code 8 or above), the user gets the 403. A typing error in the resource name
looks the same as a missing profile. A class that RAKF does not define depends on
the level of RAKF. RAKF 2.0.0 (measured on MVS/CE 3.0.0) and 2.1.1 (TK5 Update 6) give the
return code 8, so every user gets the 403 and HTTPD writes no
#cmd("HTTPD425W"). RAKF 1.2.x (measured on TK5 before Update 6) gives the return code 4, so the class looks like a missing profile.
HTTPD therefore asks once for each route with #cmd("RES=") at the start. For a
route without a profile it writes #cmd("HTTPD425W NO PROFILE FOR class:resource -- path NOT GATED"). The route still works, and every user who
is logged in passes. Look for #cmd("HTTPD425W") after each change. The probe
is not made for #cmd("AUTH=NONE") routes. To make such a route refuse instead,
set #cmd("RES_NOPROFILE=DENY") (@ug-security-noprofile).]

HTTPD asks for the access READ for all methods. It has no separate permission
for PUT, POST or DELETE.

=== Refusing a Route Whose Profile Is Missing <ug-security-noprofile>

#idx("RES_NOPROFILE")#idx("HTTPD426W")#idx("HTTPD427E")#idx("HTTPD138I")
#idx("RES=", "profile missing")#idx("403", "no profile")
The default is the permissive reading of the note above. A route that was
written to close a resource is open to every user who can log in as long as its
profile is forgotten, misspelled or not loaded yet. #cmd("RES=") on an mvsMF
route needs mvsMF 1.4.0 or later. From that level on, mvsMF checks
#cmd("FACILITY:MVSMF.CONSOLE") for its console service itself and refuses every
user while the profile is missing.

The keyword #cmd("RES_NOPROFILE=DENY") turns the missing profile into a closed
route. It is one setting for the whole server, not an option of a route. A
switch on each route would have to be remembered on exactly the routes where a
profile is forgotten. The setting applies to every route with #cmd("RES=") that
is not #cmd("AUTH=NONE"). Put it in the member:

#screen(raw(read("../ex/ug-security/noprofile-deny-prm.txt")))

The route is the same as before. At the start, #cmd("HTTPD426W") replaces
#cmd("HTTPD425W") for each route without a profile. The next capture shows the
lines that matter. The other lines of the start are left out.

#screen(raw(read("../ex/ug-security/noprofile-deny-start.txt")))

The server starts. A route that refuses is the safe state, and you can define
the profile while the server runs. Until the profile exists, a request is
answered like this:

#tab(caption: [The answers of a route whose profile is missing])[
  #table(columns: (1.9in, 1fr),
    [Request], [Answer],
    [Without a login], [Status 401. The first stage answers, as before.],
    [A user who is logged in, whether or not the user would be permitted],
      [Status 403 with the body
      #cmd("403 Forbidden: no RACF profile protects this resource"). The class
      and the resource name are not in the answer. They are in
      #cmd("HTTPD426W").],
  )
]

Define the profile and permit the users, as in @ug-install-rakfsetup, and run
#cmd("RAKFPROF"). Do not restart HTTPD. The check is made for each request
against the profile as RAKF holds it then. After #cmd("RAKFPROF") has run, a
user whom the profile permits gets the real answer. A user whom it does not
permit gets the plain #cmd("403 Forbidden"), the same answer as for a profile
that refuses. Before #cmd("RAKFPROF") has run, #cmd("RDEFINE") and
#cmd("PERMIT") change nothing the server can see, and the route still answers
with the body about the missing profile. #cmd("HTTPD426W") belongs to the start
and stays in the log. A start after the profile exists does not write it.

The two bodies tell you which case you have: _no RACF profile protects this
resource_ means that RAKF has no profile for the resource. Check the class and
the name in the route against the profile, and check that #cmd("RAKFPROF") ran.
The plain #cmd("403 Forbidden") means that a profile exists and does not permit
the user.

*When to turn it on.* Turn it on when every route with #cmd("RES=") has its
profile and the start writes no #cmd("HTTPD425W"). On a new system, set it
before the first start if the profile definitions are part of the installation.
Do not turn it on while a route still depends on the permissive reading, for
example a #cmd("RES=") that is kept for documentation and has no profile behind
it. Drop that #cmd("RES=") first. Nothing changes without the keyword. A member
that does not have it behaves as before, and #cmd("D C") shows
#cmd("HTTPD138I RES_NOPROFILE ALLOW").

*What the setting does not do.* HTTPD sees only the answer of the security
product that says "no profile" (return code 4). It cannot tell why the product
had none to apply, and with #cmd("DENY") every such answer refuses. This guide
does not state in which conditions, other than a missing profile, a product
gives that answer. The setting does not touch a route with #cmd("AUTH=NONE"),
and it does not change the answer of a profile that exists.

*A wrong value stops the start.* A value that is neither #cmd("ALLOW") nor
#cmd("DENY") is not read as #cmd("ALLOW"). It gives #cmd("HTTPD427E") and
#cmd("HTTPD420E"), and the server does not start (@ug-trouble-policy).

=== What a RES= Route Protects <ug-security-res-scope>

#idx("RES=", "module route")#idx("data set", "protecting")#idx("UFS file", "protecting")
#idx("DATASET class")
On a #cmd("MOD") route, #cmd("RES=") protects a service as a whole. HTTPD
compares the path of the request with the pattern of the route and asks about
the resource. It does not know which data set or which file the module opens for
the request.

Use it to say who may use a service: for example the console services of mvsMF
below #cmd("/zosmf/restconsoles/"), or all of mvsMF below #cmd("/zosmf/"). Do
not use it to protect one data set or one file. A route whose pattern names a
data set or a file does not protect that data set or that file.

Protect the object itself:

- *Data sets.* Define a profile in the class #cmd("DATASET"). The data set
  services of mvsMF 1.4.0 and later ask the security product about the data set
  themselves before they read or change it or a member of it, on whatever route
  the request came in. A data set that no profile covers is permitted. The list
  of data set names is not checked. mvsMF does not check the creation of a data
  set itself either: the system creates it under the user of the request, and
  RAKF can refuse it there. "Controlling Access to Data Sets" in the _mvsMF
  User's Guide_ has the access that each request needs.
- *UFS files with HTTPD 4.7.0 and later.* These levels need UFSD 2.0, which
  checks the owner, the group and the mode of a file for the user of the
  request. Set them on the file: a new file has the mode #cmd("rw-r--r--"),
  which every user may read. This covers the static files and a module that
  opens files through the session of the server. The file services of mvsMF
  need a level of mvsMF that is built for UFSD 2.0. "Permissions of Files and
  Directories" in the _UFSD User's Guide_ has the rules.
- *UFS files with HTTPD 4.6.* It runs with UFSD 1.5.x, which does not check who
  reads a file. Nothing replaces that check: do not keep a file there that a
  user of a file service must not read.

On a #cmd("LOC") route there is no module, and #cmd("RES=") guards what HTTPD
itself serves below the pattern. It says nothing about another service that opens
the same file, such as the file services of mvsMF or an FTP server.

== What Needs No Login <ug-security-exempt>

#idx("exempt paths")#idx("public paths")
These requests pass without a login.

- A path that no route claims. HTTPD serves it as a file.
- A route with #cmd("AUTH=NONE"). That includes the two #cmd("MVSMF") routes
  for #cmd("/zosmf/info") and #cmd("/zosmf/services/authenticate") in the member of
  @ug-routes-mvsmf. mvsMF does its own authentication there.
- The own files of the login page on a #cmd("LOC") route: a path
  #cmd("/login.")#var("ext") or #cmd("/favicon.")#var("ext") directly under
  #cmd("/"), such as #cmd("/login.css") or #cmd("/favicon.ico"), for the methods
  GET and HEAD. The case counts. This lets the login page load. A file of such a
  name in a directory, such as #cmd("/docs/login.css"), needs the login of its
  route.
- The paths #cmd("/login") and #cmd("/logout"). HTTPD handles them itself,
  whatever the routes or the method.

Everything else needs the login that its route asks for. The display modules
are no exception. They have routes with #cmd("AUTH=") like any module.

From HTTPD 4.7.0 on a #cmd("MOD") route that matches a login page file asks for
its login for that file, too. A route such as #cmd("MOD=")#var("module")
#cmd("/* AUTH=FORM") therefore covers #cmd("/favicon.ico"), the picture on the
login page. To let the page load it, write a line
#cmd("LOC=/favicon.ico AUTH=NONE") above that route. The file then comes from
the document root.

A route that stands above another one decides for the paths of both
(@ug-routes-order). Check a protected path after each change of the routes
without a login. The answer must be 401, 302 or 403.

== Console Messages for Logins <ug-security-console>

#idx("HTTPD007I")#idx("HTTPD008I")#idx("HTTPD008W")#idx("HTTPD009W")
#idx("HTTPD042W")
#idx("console", "login messages")
HTTPD writes the logins that matter to the operator and nothing about a failed
password. That is the client's concern, and it appears in the response. One
message is about the security product and not about a login:
#cmd("HTTPD042W") at the start (@ug-security-open).

#tab(caption: [The messages for logins])[
  #table(columns: (0.95in, 1fr),
    [Message], [Meaning],
    [#cmd("HTTPD007I")], [A form login worked. The message gives the user ID,
      the IP address of the client and the address of the ACEE.],
    [#cmd("HTTPD008I")], [A GET of #cmd("/logout") ended a login. The text is
      #cmd("LOGOUT SUCCESSFUL").],
    [#cmd("HTTPD008W")], [The logout failed for a login that HTTPD knows. The
      browser sees the text #cmd("Logout failed.").],
    [#cmd("HTTPD009W")], [From HTTPD 4.5. A login could not create a session
      because RACF failed for another reason than the password.],
    [#cmd("HTTPD042W")], [From HTTPD 4.5.1. At the start. The security
      product accepted a logon with a user ID and a password that cannot be
      right. HTTPD refuses all logins until it is started again
      (@ug-security-open).],
  )
]

A logout without a login answers #cmd("You are not logged in. No logout performed."), and the console stays quiet. From HTTPD 4.6.0 a #cmd("/logout")
with a token from another address gets the same answer, and the login does not
end.

The next capture shows a session on the console. The line from RAKF in the
middle is not an HTTPD message. RAKF reports a login of an unknown user ID,
here from a request with the user #cmd("NOSUCH"), in its own message
#cmd("RAKF0004"). HTTPD writes the other two:

#screen(raw(read("../ex/ug-security/console-session.txt")))

The command #cmd("D L") lists the logins that exist (@ug-ops).

== What HTTPD Does Not Do <ug-security-limits>

#idx("limits", "security")#idx("TLS")
HTTPD is a small server. Know the limits before you open it to a network.

- *HTTPD has no TLS code.* It speaks plain HTTP. User IDs, passwords, Basic
  headers and session cookies cross the network in clear text. Treat the
  network between the client and the server as one that others can read, or
  keep the clients on a network that you control.
- *The check asks for READ only.* One route has one #cmd("RES="), and the
  access is always READ. HTTPD has no separate permission for a method, and
  no check below the level of a route (@ug-security-res-scope).
- *Routes match once.* The first route that matches decides. HTTPD does not
  warn when a general route hides a specific one.
- *A path without a route is public.* There is no default that denies.
- *A 404 does not hide a name.* UFSD holds a file to its mode for the user of
  the request (@ug-static-identity). In a directory that the user may search,
  a file that the user may not read gets a 403 and a name that is not there
  gets a 404, so the client can tell that the name exists.
- *A wrong resource name opens the route.* HTTPD warns once at the
  start (#cmd("HTTPD425W")) and not again. With #cmd("RES_NOPROFILE=DENY") the
  route is closed instead (@ug-security-noprofile). A class that RAKF does not
  define closes the route for every user with RAKF 2 (MVS/CE, TK5 Update 6),
  with or without the keyword, and opens it with RAKF 1.2.x (measured on TK5
  before Update 6), like a wrong resource name.
- *A password is at most 8 characters.* HTTPD changes the user ID and the
  password to upper case and cuts both at 8 characters.
- *The cache can outlive a password change.* See @ug-security-pwchange.
- *HTTPD does not write failed logins to the console.* The client sees the
  401 or the form text. What the console shows comes from RAKF. With RAKF 2
  (MVS/CE, and TK5 Update 6), a user ID that RAKF does not know gives
  #cmd("RAKF0004") for each attempt, as the capture above shows. A wrong
  password for a user ID that exists gives no line at all. So the console does
  not show that somebody is guessing the password of a known user. This is so
  for Basic authentication and for the login form. RAKF 1.2.x (TK5 before
  Update 6) was not measured for this.
- *HTTPD relies on the security product to refuse.* HTTPD 4.5.1 and later test
  this once at the start. If the product accepts any user ID, HTTPD refuses all
  logins (@ug-security-open). The test does not run again while the server
  runs.
