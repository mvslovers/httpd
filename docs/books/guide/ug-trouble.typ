#import "../bookmaster/bookmaster.typ": *

= Troubleshooting <ug-trouble>

#idx("troubleshooting")
#idx("symptoms")
This chapter lists what goes wrong in the order in which you meet it. First the
server does not start. Then it starts, but not as the Parmlib member says. Then
a client gets no answer, or an answer with the wrong status. Last, a module
fails, or a response is slow. Each entry has the symptom, the cause and the
cure.

The causes come from the messages and from the behaviour of the server. The
_HTTPD Reference_ has them in full: "Messages" lists every message, "Routes and
Authentication Policy" lists what each login mode answers, and "HTTP Behaviour
and Limits" lists the status codes. This chapter points to them by title.

The console screens and client sessions in this chapter were captured on a
test system. The user id is IBMUSER, the host is #cmd("localhost"), and the
addresses in the console lines are test addresses.

== Where to Look First <ug-trouble-first>

#idx("messages", "reading")
Two places tell you what is wrong.

*The console.* HTTPD writes a message for what an operator can act on. Every
message has an id of the form #cmd("HTTPDnnnX"). The last letter is I, W or E
for information, warning or error. The letter does not tell you whether the
server stops. #cmd("HTTPD023E") and #cmd("HTTPD026E") are errors that let the
server start. The Reference lists, for every message, what the server does
afterwards. Every message that goes to the console also goes into the Master
Trace Table of the system. @ug-trouble-mtt shows how to read it without a TSO
session.

*The response.* A request that a client got wrong is answered with a status
and a text of one line. It does not go to the console. A wrong password, for
example, is not written to the console by HTTPD. So read the status line that
the client got, and use #cmd("curl -i") to see it.

The next table sends you to the right section.

#tab(caption: [From the symptom to the section])[
  #table(columns: (2.6in, 1fr),
    [Symptom], [Section],
    [The job ends and #cmd("HTTPD001I") never appears], [@ug-trouble-start],
    [The server starts, but the port, the routes or the limits are not the
      ones in the member], [@ug-trouble-warn],
    [The client cannot connect, or the connection closes without an answer],
      [@ug-trouble-conn],
    [The client gets 302, 400, 401, 403, 404, 405, 413, 414, 501 or 505],
      [@ug-trouble-status],
    [A user cannot log in, or a changed password has no effect],
      [@ug-trouble-login],
    [The client gets 503, or a module works on one system and abends on
      another], [@ug-trouble-module],
    [A response of a module takes about five seconds], [@ug-trouble-wait],
    [Requests wait, or a worker abends], [@ug-trouble-workers],
    [One request takes long, and you want to know where the time goes],
      [@ug-trouble-slow],
  )
]

== A Start That Ends <ug-trouble-start>

#idx("start", "refused")
#idx("return code", "start refused")
#idx("HTTPD098I")
#idx("HTTPD099I")
A healthy start ends with #cmd("HTTPD001I ... READY") (see @ug-ops). Some
messages end the start before that. For most of them the server then writes
#cmd("HTTPD098I HTTPD SHUTTING DOWN"), #cmd("HTTPD416I") with the statistics
and #cmd("HTTPD099I HTTPD SHUTDOWN COMPLETE"), and the step ends with return
code 8. The message that names the cause comes before these three. In "A Start
That Ends" in "Messages", the Reference lists all of them.

#tab(caption: [The messages that end the start])[
  #table(columns: (0.95in, 0.45in, 1fr),
    [Message], [RC], [Cause and cure],
    [#cmd("HTTPD037E")], [8], [Another HTTPD holds the port (@ug-trouble-port).
      Stop it, or use another port.],
    [#cmd("HTTPD030E")], [8], [The bind to the port failed
      (@ug-trouble-port).],
    [#cmd("HTTPD028E"), #cmd("HTTPD031E")], [8], [The call to create the socket
      or to listen failed. The message shows the return code and the error
      number of the call.],
    [#cmd("HTTPD038E")], [8], [The server opened the member of the Parmlib and
      could not read it to the end. Check the data set of the DD #cmd("HTTPPRM")
      and start again.],
    [#cmd("HTTPD411E"), #cmd("HTTPD419E"), #cmd("HTTPD420E"),
      #cmd("HTTPD048E"), #cmd("HTTPD427E")], [8], [A route has no valid policy,
      or the value of #cmd("RES_NOPROFILE") is not valid
      (@ug-trouble-policy).],
    [#cmd("HTTPD033E"), #cmd("HTTPD064E")], [8], [The socket thread could not
      be created, or it is not running.],
    [#cmd("HTTPD090E")], [8], [The server could not set up the console
      interface. It stops at once, and no stop message follows.],
    [#cmd("HTTPD014E") to #cmd("HTTPD019W")], [12], [A DD name that the
      procedure must not have is there, or a DD of the server is missing
      (@ug-trouble-dd). The program ends before the banner.],
    [#cmd("HTTPD012E")], [], [The server could not obtain its authorization
      (@ug-trouble-apf). The step ends with the return code of the failed
      call.],
  )
]

=== The Port Is Busy <ug-trouble-port>

#idx("HTTPD037E")
#idx("HTTPD030E")
#idx("HTTPD030I")
#idx("port in use")
#idx("BIND_TRIES")
*Symptom.* The operator starts a second server, or restarts the first one, and
the start ends.

The server takes a lock on the port before it binds. The lock is named
#cmd("HTTPD.PORT.nnnnn"), where #cmd("nnnnn") is the port with five digits.
When another HTTPD address space holds it, the server writes #cmd("HTTPD037E")
and ends at once. It does not try again. A second server on a different port
starts. This is the Parmlib member of the second server:

#screen(raw(read("../ex/ug-ops/refuse-port-in-use-prm.txt")))

The first server serves the port 8081 already. This is the start of the
second:

#screen(raw(read("../ex/ug-ops/refuse-port-in-use.txt")))

Read the capture from the top. The server logged on and registered its route
(#cmd("HTTPD036I")) before it came to the port. Then #cmd("HTTPD037E") named the
port, and the three stop messages followed. The cure is in the message: stop
the other server, or give this one another #cmd("PORT").

When the lock is free and the bind still fails, the server writes
#cmd("HTTPD030E") with the return code and the error number of the call. If
the error is EADDRINUSE, for example after a quick restart, the server waits
and tries again. Each try gives #cmd("HTTPD030I EADDRINUSE, WAITING FOR TCPIP TO RELEASE HTTP PORT n"). The keywords #cmd("BIND_TRIES") and
#cmd("BIND_SLEEP") set the number of tries and the seconds between them. When
no try works, the server writes #cmd("HTTPD030E") a second time and the start
ends. Any other error of the bind ends the start with the second
#cmd("HTTPD030E") and no try. @ug-config shows how to change the port.
"The HTTPPRM Keywords" in the _HTTPD Reference_ has the two keywords and their
ranges.

=== A Route Without a Valid Policy <ug-trouble-policy>

#idx("HTTPD411E")
#idx("HTTPD419E")
#idx("HTTPD420E")
#idx("HTTPD048E")
#idx("HTTPD427E")
#idx("AUTH=", "wrong value")
#idx("RES_NOPROFILE", "wrong value")
*Symptom.* The server writes #cmd("HTTPD420E ... HTTPD WILL NOT START") and
ends.

A route that has no #cmd("AUTH=") is public. A route that loses its policy by
a mistake would become public, so the server refuses to start instead. Three
mistakes cause it. The first is a mode that is not one of the
four. This member has a typing error in the mode:

#screen(raw(read("../ex/ug-config/refuse-bad-auth-prm.txt")))

The start ends with three messages:

#screen(raw(read("../ex/ug-config/refuse-bad-auth.txt")))

#cmd("HTTPD411E") names the wrong value and the four right ones.
#cmd("HTTPD419E") names the route that could not be registered.
#cmd("HTTPD420E") is written at the end of the member and ends the start. Write
#cmd("NONE"), #cmd("FORM"), #cmd("BASIC") or #cmd("TOKEN") and start again.

The second mistake is the old keyword #cmd("LOGIN") with an operand that asked
for a login. The keyword is retired. A member with #cmd("LOGIN=BASIC") would
make every route without #cmd("AUTH=") public, so the server stops:

#screen(raw(read("../ex/ug-config/refuse-login-basic-prm.txt")))

#screen(raw(read("../ex/ug-config/refuse-login-basic.txt")))

Remove the #cmd("LOGIN") line and write #cmd("AUTH=") on each route. @ug-routes
shows the four modes. A #cmd("LOGIN") line with no operand, or with
#cmd("NONE"), gives only the warning #cmd("HTTPD048W") (@ug-trouble-warn).

The third mistake is a value of #cmd("RES_NOPROFILE") that is neither
#cmd("ALLOW") nor #cmd("DENY"). The keyword exists to close a gate. If the
server read a misspelled value as #cmd("ALLOW"), the gate would stay open
without a word, so it stops. The lines of the member that matter:

#screen(raw(read("../ex/ug-config/refuse-bad-noprofile-prm.txt")))

The start ends with this console, the JES lines left out:

#screen(raw(read("../ex/ug-config/refuse-bad-noprofile.txt")))

#cmd("HTTPD427E") shows the value, cut after 16 characters. The text of
#cmd("HTTPD420E") is the same for every cause, so the cause is in the message
before it. Write #cmd("ALLOW") or #cmd("DENY") and start again.

=== The Procedure Has the Wrong DD Names <ug-trouble-dd>

#idx("SYSPRINT", "not allowed")
#idx("HTTPD014E")
*Symptom.* A message from #cmd("HTTPD014E") to #cmd("HTTPD019W") appears, there
is no banner, and the step ends with return code 12.

The server uses the DD names #cmd("HTTPDOUT"), #cmd("HTTPDERR") and
#cmd("HTTPDIN") for its standard streams. The procedure must not have the DD
names #cmd("SYSPRINT"), #cmd("SYSTERM") or #cmd("SYSIN"). The routine in front
of the server tests for them first, and it ends the program when it finds one
(#cmd("HTTPD014E"), #cmd("HTTPD015E"), #cmd("HTTPD016E")). Then it opens the
three DDs of the server. A DD that cannot be opened gives #cmd("HTTPD017W"),
#cmd("HTTPD018W") or #cmd("HTTPD019W"), and the letter W does not save the
start: all six conditions end the program. Compare your procedure with the
sample member. The Reference has it in "The Started Task and the Package".

=== Authorization Fails <ug-trouble-apf>

#idx("HTTPD012E")
#idx("HTTPD002I")
#idx("APF", "troubleshooting")
#idx("SVC 244")
*Symptom.* The console shows
#cmd("HTTPD012E name UNABLE TO DYNAMICALLY OBTAIN APF AUTHORIZATION") first.
The banner and the C library line follow, each with a leading plus sign
because the step is not authorized, and there is no #cmd("HTTPD002I"). The
step ends.

The server needs to be authorized. At the entry it tests whether the step is
authorized. If it is not, the server asks for the authorization with SVC 244,
and tests again. The message says that the step is still not authorized. The
profile #cmd("SVC244") in the class #cmd("FACILITY") gates the SVC. The
account that counts is the one the task has when it starts, before the server
logs on as #cmd("STCUSER"). With RAKF 2 that is the user that has the name of
the procedure\; its group needs READ on the profile
(@ug-install-rakfsetup). Check the permissions of that account.
"Authorization" in "The Started Task and the Package" in the _HTTPD Reference_
describes the call.

When the start works, #cmd("HTTPD002I") tells how the step was authorized.

#tab(caption: [The two forms of HTTPD002I])[
  #table(columns: (2.3in, 1fr),
    [Message], [Meaning],
    [#cmd("HTTPD002I AUTHORIZED BY LIBRARY (MODULE KEY 0)")], [The step was
      authorized at the entry, by the APF authorization of its library. The system
      fetches the modules with the protection key 0.],
    [#cmd("HTTPD002I AUTHORIZED BY SVC (MODULE KEY 8)")], [The step was not
      authorized at the entry. The server authorized the task itself. The
      system fetched the modules with the key 8.],
  )
]

Both forms are a good start. They differ for the modules that the server runs
(@ug-trouble-s0c4). If you expected the first form and got the second, check
the APF list: every library of the #cmd("STEPLIB") has to be in it.

== The Start Goes On, but Not as Intended <ug-trouble-warn>

#idx("warnings", "start")
A warning does not stop the start. The server skips the bad line or keeps the
default, and goes on. Read the console from the banner down to
#cmd("HTTPD001I") after every change of the member. The next table lists the
common ones.

#tab(caption: [Messages that let the start go on])[
  #table(columns: (0.95in, 1fr),
    [Message], [Meaning and cure],
    [#cmd("HTTPD020W")], [The DD #cmd("HTTPPRM") cannot be opened. The server
      starts on its defaults: port 8080, 3 to 9 workers, the document root
      #cmd("/www") and no routes. Add the DD, or correct the member name
      (@ug-trouble-nomember).],
    [#cmd("HTTPD023E")], [The value of #cmd("PORT") is not a number from 1 to
      65535\. The server keeps the earlier value or the default.],
    [#cmd("HTTPD026W")], [A line is not blank, is not a comment and has no equals
      sign. The server skips it.],
    [#cmd("HTTPD029W")], [The keyword is not known. The server skips the line.
      A typing error in a keyword gives this message.],
    [#cmd("HTTPD026E"), #cmd("HTTPD032E")], [The idle time or the maximum age
      of a login is not longer than #cmd("CLIENT_TIMEOUT"). The letter is E,
      but it is a warning. Raise #cmd("SESSION_TIMEOUT") or
      #cmd("SESSION_MAXAGE").],
    [#cmd("HTTPD048W")], [The retired keyword #cmd("LOGIN") has no effect.
      Remove it and write #cmd("AUTH=") on each route.],
    [#cmd("HTTPD412W"), #cmd("HTTPD413W"), #cmd("HTTPD414W")], [A route option
      is malformed (#cmd("HTTPD412W")), unknown (#cmd("HTTPD413W")), or given on a
      public route (#cmd("HTTPD414W")). The server ignores the option.],
    [#cmd("HTTPD425W")], [The resource of #cmd("RES=") has no profile. The route
      is served with no gate (@ug-trouble-login).],
    [#cmd("HTTPD426W")], [The same, with #cmd("RES_NOPROFILE=DENY") in the
      member. The route answers every request with 403 until the profile
      exists (@ug-trouble-403).],
    [#cmd("HTTPD440W"), #cmd("HTTPD441W"), #cmd("HTTPD442W")], [The module of a
      route could not be held at the start. The route works. The module is
      fetched for each request (@ug-trouble-module).],
    [#cmd("HTTPD003W"), #cmd("HTTPD004W")], [The server could not log on as
      #cmd("STCUSER"). It runs with the identity the task inherited
      (@ug-trouble-login).],
    [#cmd("HTTPD042W")], [The security product accepts any user ID. The
      server refuses all logins until it is started again
      (@ug-trouble-open).],
    [#cmd("HTTPD444W")], [The value of #cmd("TRACE") is not 0 and not a number
      from 16 to 1024. The request trace stays off (@ug-config-trace).],
    [#cmd("HTTPD067W")], [The server could not get the storage for the request
      trace. It runs without it (@ug-config-trace).],
    [#cmd("HTTPD044W")], [The server could not create its handle to the file
      system. It serves no static files (@ug-trouble-static).],
    [#cmd("HTTPD043W")], [From HTTPD 4.7.0. The server got no session from
      UFSD. A static file request gets a 503 (@ug-trouble-static).],
    [#cmd("HTTPD046E")], [From HTTPD 4.7.0. UFSD did not set the
      identity of the file session. The server serves no static file, and
      answers 404 (@ug-trouble-static).],
    [#cmd("HTTPD047E")], [The server could not set up its credential key.
      Logins do not work.],
    [#cmd("HTTPD034W")], [The server could not create the worker threads. The
      routes that run programs are disabled.],
  )
]

=== The Member Is Not There <ug-trouble-nomember>

#idx("HTTPD020W")
#idx("HTTPPRM", "member missing")
*Symptom.* The server answers on port 8080 although the member says another
port, and it has none of your routes.

The start below used the member name #cmd("NOSUCH") on the #cmd("S") command.
The server could not open the DD, wrote #cmd("HTTPD020W"), and started on its
defaults:

#screen(raw(read("../ex/ug-ops/refuse-member-missing.txt")))

The server listened on 8080 and had no routes. Static files from the document
root are all that it served. The cure is to start with the right member, or to
add the missing DD to the procedure. The file name of the capture says
"refuse", but the server did not refuse: a missing member is not an error for
HTTPD.

=== Lines the Server Skips <ug-trouble-skip>

#idx("HTTPD029W")
#idx("HTTPD026W")
A keyword that HTTPD does not know is skipped with #cmd("HTTPD029W"), and the
keyword is shown in upper case:

#screen(raw(read("../ex/ug-config/warn-unknown-keyword.txt")))

A line that is not blank, is not a comment and has no equals sign gives
#cmd("HTTPD026W") with the first 40 characters of the line:

#screen(raw(read("../ex/ug-config/warn-unrecognized-line.txt")))

In both cases the server went on. The setting that you meant to make is not
made, so a keyword with a typing error leaves the default in force. The line
#cmd("PORT=0") is the same kind of case:

#screen(raw(read("../ex/ug-config/refuse-bad-port.txt")))

The server wrote #cmd("HTTPD023E") and went on, and the capture shows that it
listened on the default 8080. The message has the letter E, and the server
still started. @ug-config describes what a bad line or value does.

The same happens with the options of a route. This member has one of each
mistake, and the next capture shows what the server said:

#screen(raw(read("../ex/ug-routes/warn-route-options-prm.txt")))

#screen(raw(read("../ex/ug-routes/warn-route-options.txt")))

The first route (#cmd("MOD=NOSUCH")) is the one of @ug-trouble-module. Then
follow #cmd("HTTPD414W") (a resource on a public route is ignored),
#cmd("HTTPD412W") (the resource has no colon), #cmd("HTTPD413W") (an option that
does not exist) and #cmd("HTTPD425W") (the profile does not exist, so the route
is not gated; with #cmd("RES_NOPROFILE=DENY") it is #cmd("HTTPD426W") and the
route refuses every request). The server registered all four routes in the
end, and it did not stop.

=== Sessions That Are Too Short <ug-trouble-sess>

#idx("HTTPD026E")
#idx("HTTPD032E")
The server compares the idle time and the maximum age of a login with
#cmd("CLIENT_TIMEOUT") at the end of the start. A login that a request is
still using must not be dropped. This member sets both values below the client
time-out:

#screen(raw(read("../ex/ug-config/warn-session-unsafe-prm.txt")))

#screen(raw(read("../ex/ug-config/warn-session-unsafe.txt")))

Both messages are warnings, and the server started. The messages show the
idle time and the maximum age in minutes and the client time-out in seconds.
Raise #cmd("SESSION_TIMEOUT") and
#cmd("SESSION_MAXAGE"), or lower #cmd("CLIENT_TIMEOUT").

== The Client Cannot Connect <ug-trouble-conn>

#idx("connection refused")
#idx("time-out", "client")
#idx("HTTPD065W")
*The connection is refused or does not open.* The server is not running, it did
not reach #cmd("HTTPD001I"), or the client uses another port. Look on the
console for #cmd("HTTPD054I LISTENING ON ANY PORT n"). The command
#cmd("F HTTPD,D P") shows the port that the server serves:

#screen(raw(read("../ex/ug-ops/d-ports.txt")))

The server binds to all interfaces of the host. If the port is right and the
connection still fails, the cause is outside HTTPD.

*The connection closes and the client gets no answer.* The server closes a
connection without a response when a time-out ends. The limit is
#cmd("CLIENT_TIMEOUT") seconds (default 10) for the first request of a
connection and #cmd("KEEPALIVE_TIMEOUT") seconds (default 5) for each later
one. A client that sends part of a request line and then waits is closed. If
#cmd("CLIENT_TIMEOUT_MSG") is on, which is the default, and the server has
received at least one character, it writes a line to the console. The line has
no message id. The next screens use a time-out of 3 seconds. The client sends
13 characters of a request line and waits:

#screen(raw(read("../ex/ug-config/client-timeout-client.txt")))

#screen(raw(read("../ex/ug-config/client-timeout-console.txt")))

The line names the client block and the socket, and the dump shows what the
server had received. A client that reuses a connection after more than the
keep-alive time finds it closed. That is not a fault of the server. Send the
next request on a new connection.

#idx("408 Request Timeout")
*The client gets 408 Request Timeout.* The body of a POST did not arrive in time:
no new byte for #cmd("CLIENT_TIMEOUT") seconds, or not all of it after three
times that. The module of the route did not run. Either the
#cmd("Content-Length") of the client is larger than the body that it sends, or
the client is slow. For a slow client, raise #cmd("CLIENT_TIMEOUT")
(@ug-config). HTTPD writes no console message. This applies from HTTPD 4.7.1.

*The client waits for the data and the connection ends.* When the client does
not take data, the server tries again every 0.1 second. After 100 tries
without progress, that is 10 seconds, it gives up on the client and writes
#cmd("HTTPD065W"). This holds for a chunked response and for the body of a
static file. The server does not use the connection again, and the worker is
free. It writes this message at most once in 60 seconds. If
the server cannot read a file from the file system in the middle of a response,
it writes #cmd("HTTPD045E"), cuts the response and closes the connection. It
writes this message at most once in 60 seconds, and a count at its end says how
many errors it held back. A client that sees a response that stops in the middle
should look for these two messages.

== The Status Is Not 200 <ug-trouble-status>

#idx("status codes", "troubleshooting")
The error responses of the server have a text body of one line. The next table
lists the status codes and where to read on. "Status Codes" in "HTTP Behaviour
and Limits" in the _HTTPD Reference_ has the full list.

#tab(caption: [The status codes that point to a problem])[
  #table(columns: (0.45in, 1fr),
    [Code], [Cause],
    [302], [A route with form login and no session. This is the login form
      working (@ug-trouble-form).],
    [400], [The request is malformed: a bad request line, header or parameter.
      Or the path is not in plain form, for example with #cmd("//")
      (@ug-static-path).],
    [401], [The route needs a login, and the request has none or a wrong one
      (@ug-trouble-401).],
    [403], [The resource check of the route denies the access, or UFSD refuses
      the user a static file (@ug-trouble-403).],
    [404], [There is no file for the path (@ug-trouble-404).],
    [405], [The method is not one that the server knows
      (@ug-trouble-method).],
    [408], [The body of a POST did not arrive in time
      (@ug-trouble-conn).],
    [413], [The body of a POST is larger than 3999 bytes, and the route has no
      program. A module route gets such a body unread.],
    [414], [The request line is longer than 3998 characters.],
    [500], [The server cannot build the response, or a module asked for a
      status code that the server does not know. The server then writes
      #cmd("HTTPD909E") to the console. A Lua request can get a 500, too: the
      script failed (@ug-trouble-lua), it was not started
      (@ug-trouble-lua-start), or its output is incomplete
      (@ug-trouble-lua-output).],
    [501], [POST, PUT or DELETE for a static file (@ug-trouble-method).],
    [503], [A module does not run (@ug-trouble-module), or the file system is
      not available (@ug-trouble-static).],
    [505], [The version of the request is not HTTP/1.0 and not HTTP/1.1.],
  )
]

=== 401, the Route Needs a Login <ug-trouble-401>

#idx("401")
#idx("WWW-Authenticate")
#idx("realm")
A route with #cmd("AUTH=BASIC") answers a request without credentials with
401 and a challenge. The header #cmd("WWW-Authenticate") carries the realm,
which is the value of #cmd("REALM"):

#screen(raw(read("../ex/ug-security/basic-no-credentials.txt")))

A route with #cmd("AUTH=TOKEN") answers with 401 and no challenge:

#screen(raw(read("../ex/ug-security/token-no-credentials.txt")))

The server never sends the header for a token route, whatever the request
holds. A browser then shows no password dialog. The same is true for a request
that has the header #cmd("X-CSRF-ZOSMF-HEADER"), also on a Basic route: the
browser would open its own dialog, so the server leaves the header out. This
is the answer of the mvsMF route, which is a token route, to a request with no
login:

#screen(raw(read("../ex/ug-security/mvsmf-token-without.txt")))

A 401 does not say why. A user that does not exist and a user with a wrong
password get the same answer as a request with no credentials:

#screen(raw(read("../ex/ug-security/basic-unknown-user.txt")))

#screen(raw(read("../ex/ug-security/basic-bad-password.txt")))

So the status line cannot tell the three apart. These are the causes to check.

- *No credential.* The server looks for the login in this order: the cookie
  #cmd("Sec-Token"), the cookie #cmd("LtpaToken2"), a Bearer token, and Basic
  credentials. A client that sends none of them gets the 401.
- *The user is not known, or the password is wrong.* An unknown user leaves a
  line from the security product on the console. HTTPD writes none. The next
  screen shows the lines that one session left on the test system: the
  security product refused the user #cmd("NOSUCH"), then a login and a logout
  of IBMUSER were recorded.

  #screen(raw(read("../ex/ug-security/console-session.txt")))

  With RAKF 2 (MVS/CE, and TK5 Update 6), a wrong password for a known user
  does not appear on the console (@ug-security-limits). The password of the
  client is not logged.
- *The client has another address.* The login is bound to the address of the
  client. A user that logged in from another address does not count. A client
  behind a proxy or a gateway that changes the address between two requests
  loses its login. From HTTPD 4.6.0 this also holds on a public route: a module
  there sees no user for such a token.
- *The login has ended.* HTTPD drops a login that is idle for
  #cmd("SESSION_TIMEOUT") minutes (default 30), and one that is older than
  #cmd("SESSION_MAXAGE") minutes (default 480). A client that sends user and
  password with every request does not notice this. A client with a cookie or
  a token must log in again. #cmd("F HTTPD,D L") shows who is logged in:

  #screen(raw(read("../ex/ug-ops/d-login.txt")))

@ug-security describes the four modes and the sources of a login.

=== 302, the Login Form <ug-trouble-form>

#idx("302")
#idx("Sec-Uri")
A route with #cmd("AUTH=FORM") answers a GET without a login with 302 and
#cmd("Location: /login"). It also sets the cookie #cmd("Sec-Uri"), which holds
the address of the request, so that the form can send the user back:

#screen(raw(read("../ex/ug-security/form-redirect.txt")))

This is not a fault. The client is meant to follow the redirect and show the
form. A request
to a form route with a method other than GET and POST gets status 200 and the
text #cmd("Invalid REQUEST_METHOD"), because the server cannot send such a
request to a form.

From HTTPD 4.7.0 the 302 for a file of the login page, such as
#cmd("/favicon.ico"), does not set the cookie #cmd("Sec-Uri") (@ug-security).

=== 403, the Resource Is Denied <ug-trouble-403>

#idx("403")
#idx("RES=", "403")
The route has #cmd("RES=class:resource"). The user is logged in, but the
security product does not give the user READ access to the resource. The answer
is 403 with the body #cmd("403 Forbidden"):

#screen(raw(read("../ex/ug-security/denied-403.txt")))

The resource of this route is a profile that nobody may read. To cure a 403,
permit the user to read the profile. Then activate the change. A profile that
you define or permit is not in force until RAKF has read it. The tool that
defines the profiles says so, in its own words, "Run RAKFPROF to activate the
changes". The started task #cmd("RAKFPROF") does it:

#screen(raw(read("../ex/ug-install/rakf-reload.txt")))

The opposite fault is silent. Under RAKF a resource that has no profile is not
protected, and the product answers that the access is allowed. The route then
lets everybody pass. At the start the server tests every route that
has #cmd("RES=") and a mode other than #cmd("NONE"), and it writes
#cmd("HTTPD425W NO PROFILE FOR class:resource -- path NOT GATED") for each one
that has no profile (see the capture in @ug-trouble-skip). A typing error in
the resource name looks the same. A class that RAKF does not define gives the
same with RAKF 1.2.x (measured on TK5 before Update 6). RAKF 2 (MVS/CE, TK5
Update 6) gives the return
code 8 instead, with no #cmd("HTTPD425W"), and no user passes. Treat #cmd("HTTPD425W") as an
error of your configuration. "What the Server Asks of the Security Product"
in the _HTTPD Reference_ describes the check.

With #cmd("RES_NOPROFILE=DENY") in the member, the route is not silent. The
start writes #cmd("HTTPD426W NO PROFILE FOR class:resource -- path REFUSES ALL REQUESTS"), and every logged-in user gets 403 with the body
#cmd("403 Forbidden: no RACF profile protects this resource"). That body is the
difference from the 403 above: it says that no profile exists, not that the
profile does not permit the user. Define the profile and run #cmd("RAKFPROF").
The server needs no restart (@ug-security-noprofile).

For the console route of mvsMF there is a second answer. mvsMF 1.4.0 and later
check READ on the same profile themselves. HTTPD answers 403 first to a user
without READ. A user who passes the route when the profile is not defined gets
status 500 from mvsMF, with the error category 4, because mvsMF refuses every
user until the profile exists. That is the answer with the default
#cmd("RES_NOPROFILE=ALLOW"). With #cmd("RES_NOPROFILE=DENY") HTTPD answers 403
with the body above before mvsMF is called. Define the profile.

*A static file.* From HTTPD 4.7.0 a file can give a 403 with the same body when
no route refuses the user. Then UFSD refuses the user of the request the file, or a directory on
its path (@ug-static-identity). A request without a login reads the file as
nobody. To cure it, change the mode or the owner of the file, or ask for the file
as a user who may read it. HTTPD writes no message for it.

=== 404, There Is No File <ug-trouble-404>

#idx("404")
A request for a path that no route claims is served from the document root. A
file that is not there, and a file that HTTPD cannot open for another reason than
a refusal of the user (the 403 above), get the same answer:

#screen(raw(read("../ex/ug-static/not-found.txt")))

The body names the decoded path. If only one file is missing, check the name
and the directory in the image. If every request for a file gets a 404, the
cause is more likely the file system. @ug-trouble-static has the checks.

A directory URL, with the slash at the end, also gets a 404 when its index file
belongs to a route from which HTTPD does not send it (@ug-static-index).

=== 500, a Lua Script Failed <ug-trouble-lua>

#idx("500")#idx("HTTPLUA", "script failed")
#idx("HTTPD417E")#idx("HTTPD418E")
HTTPLUA 1.0.0 answers with the status 500 and the body
#cmd("500 script failed") when a Lua script does not compile, ends with a Lua
error, or ends itself with a failure status by #cmd("os.exit()"), which is
described below. The answer says nothing about the error. The console has the reason:
#cmd("HTTPD417E Error in CGI Lua script \"path\""), then
#cmd("HTTPD418E Stack Dump (1)") and a line with the error value. For an error
that Lua itself finds, that value is a text with the file and the line number.

#idx("C stack overflow")#idx("HTTPLUA", "C stack")
*Calls that are nested too deep.* #cmd("pcall()"), metamethods,
#cmd("string.gsub()") callbacks, #cmd("require()"), the compiler for nested
source and the like nest on the C stack of the request. HTTPLUA 1.0.0 has
128 KB of it. Before the stack is used up, Lua ends such a call with the error
#cmd("C stack overflow"). A script can catch it with #cmd("pcall()").
Recursion from one Lua function into another does not use the C stack. The
section "C stack and region size" in the README of HTTPLUA
(github.com/mvslovers/httplua) lists the levels that a script reaches.

#idx("precompiled chunk")#idx("LUAC")
*A precompiled script.* HTTPLUA loads Lua source only. When the file of the
script is a precompiled chunk, the value on the console ends with
#cmd("precompiled chunk refused, only Lua source is loaded"). For such a chunk
#cmd("load()") and #cmd("loadfile()") return #cmd("nil") and this message, and
#cmd("dofile()") and #cmd("require()") raise it as an error. With the mode
#cmd("t"), #cmd("load()") and #cmd("loadfile()") give the message of Lua itself.
Install the source of the script.

What the script wrote with #cmd("print()") or #cmd("io.write()") is not sent. A
script that sent output with #cmd("http.print()") before it failed keeps the
status that was sent, and what it wrote with #cmd("print()") follows that
output. The client then gets no sign of the error, and only the console shows
it.

#idx("os.exit()")#idx("HTTPLUA", "os.exit()")
*A script that calls #cmd("os.exit()").* The call ends the script. It does not
end HTTPD, and the request is still answered. This also holds for a call inside
#cmd("pcall()") or a coroutine. The argument decides the answer:

- #cmd("os.exit()"), #cmd("os.exit(true)") and #cmd("os.exit(0)"): the request
  is answered as if the script had reached its end at this point. What the
  script has written so far is sent, including a status line that it wrote
  itself.
- #cmd("os.exit(false)") and any other number: the request is handled like a
  script that fails. The answer is #cmd("500 script failed"), and a status that
  #cmd("http.print()") has sent already stays. The console has
  #cmd("HTTPD417E"), and in place of the stack dump a line such as
  #cmd("HTTPD418E os.exit() with status 1").

The second argument of #cmd("os.exit()") has no effect, because HTTPLUA always
closes the Lua state. Pending to-be-closed variables (#cmd("<close>")) outside a
coroutine are closed, and what they #cmd("print()") is part of the output. The
#cmd("__close") of a pending one inside a coroutine never runs, and no message
says so.

Do not call #cmd("os.exit()") inside a function that feeds #cmd("load()"), or in
a #cmd("__gc") function that can run while Lua compiles (#cmd("load()"),
#cmd("loadfile()"), #cmd("require()")). The request is answered, but HTTPD does
not get all of the storage back, and #cmd("loadfile()") and #cmd("require()") do
not close the file they were reading.

These messages come from HTTPLUA, so the _HTTPD Reference_ does not list them.
The _HTTPD Reference_ has an #cmd("HTTPD417I") and an #cmd("HTTPD418E") of its
own. Those are messages of HTTPD with the same numbers and another meaning.

=== 500, a Lua Script Was Not Started <ug-trouble-lua-start>

#idx("500")#idx("HTTPLUA", "script not started")
#idx("HTTPD504E")#idx("HTTPD502E")
HTTPLUA 1.0.0 answers with the status 500 and the body
#cmd("500 script not started") when it cannot get what it needs to run a script.
The script does not run. HTTPD keeps running. The console says what was
missing.

*There is not enough memory for Lua.* The message is
#cmd("HTTPD504E HTTPLUA: Lua not set up (not enough memory), script \"path\" not started").
HTTPLUA runs in the address space of the server, so the region of HTTPD was
short of storage at that moment. When the storage is there again, requests are
served as before. If it happens again, lower #cmd("MAXTASK"). "The region" in
"The Started Task and the Package" in the _HTTPD Reference_ has the sizes. When
the storage runs out later, while the script is compiled or runs, the answer is
#cmd("500 script failed") (@ug-trouble-lua), and the error value on the console
is #cmd("not enough memory").

#idx("work volumes", "space for Lua requests")
*The temporary data sets cannot be allocated.* Each request writes the standard
output and the standard error of its script to two temporary data sets. Each of
them has 15 cylinders of primary and 15 cylinders of secondary space on a PUBLIC
or STORAGE volume. The work volumes therefore need room for 30 cylinders for
every script request that runs at the same time. When a data set cannot be
allocated, the console has a message like this one, here for a lack of space:

- #cmd("HTTPD502E HTTPLUA: STDOUT not allocated, SVC 99 error=0218 info=0000")

The message names #cmd("STDIN"), #cmd("STDOUT") or #cmd("STDERR").
#cmd("error") and #cmd("info") are the codes that dynamic allocation (SVC 99)
returned, in hex. #cmd("error=0000 info=0000") means that the request never
reached SVC 99. HTTPLUA does not ask the operator for a volume, so the request
fails at once. Make room on the work volumes. HTTPD needs no restart.

A data set that is allocated but cannot be opened gives the message
#cmd("Unable to open STDOUT DD:ddname"), or the same with #cmd("STDERR") or
#cmd("STDIN"), and the same answer.

These messages come from HTTPLUA, so the _HTTPD Reference_ does not list them.

=== 500, the Output of a Lua Script Is Incomplete <ug-trouble-lua-output>

#idx("500")#idx("HTTPLUA", "script output incomplete")
#idx("HTTPD505E")
What a script writes with #cmd("print()") and #cmd("io.write()") is held in a
temporary data set until the script ends. When not all of it gets there, or when
the data set cannot be read back, HTTPLUA 1.0.0 sends none of it. It answers
with the status 500 and the body #cmd("500 script output incomplete").
#cmd("print()") gives the script no sign of the fault, so the script runs to its
end.

The console has two lines. The first names the data set, the second the script:

- #cmd("HTTPD505E HTTPLUA: STDOUT incomplete, close failed, errno=28, DSN=dsn")
- #cmd("HTTPD505E HTTPLUA: script \"path\"")

The words before #cmd("failed") say when the fault happened:

- #cmd("write failed"): the data could not be written while the script ran.
- #cmd("close failed"): the last block could not be written when the script had
  ended.
- #cmd("open failed"): the data set could not be opened for reading.

#cmd("errno=28") means that there is no space. That includes a data set that is
full in its 16th extent. #cmd("errno=5") is an I/O error. After
#cmd("open failed") the value can be 0. For a lack of space, make room on the
work volumes, or let the script write less.

A script that has used #cmd("http.print()") has sent its status already. The
client keeps that status and gets nothing of what the script wrote with
#cmd("print()") or #cmd("io.write()"). It gets no sign of the fault, and only
the console shows it.

The same message with #cmd("STDERR") means that not everything that the script
wrote to #cmd("io.stderr") was kept. It does not change the answer. The lines
that are there follow on the console as #cmd("HTTPD501I").

#cmd("HTTPD505E") comes from HTTPLUA, so the _HTTPD Reference_ does not list it.

=== 405 and 501, the Method <ug-trouble-method>

#idx("501")
#idx("405")
#idx("HEAD")
A static file answers GET and HEAD. A POST, PUT or DELETE for a static file
gets 501:

#screen(raw(read("../ex/ug-static/post-to-file.txt")))

The answer to the POST says #cmd("Connection: close"). Use GET to read a file.

If #cmd("curl -I") gets 501, the server is HTTPD 4.4.0 or earlier. These
releases do not answer a HEAD for a static file with the headers of a GET. The
console message #cmd("HTTPD000I") at the start names the version
(@ug-first-console). HTTPD 4.5.0 answers the HEAD (@ug-static-methods).

A method that the server does not know gets 405:

#screen(raw(read("../ex/ug-static/method-not-allowed.txt")))

@ug-static has more on files.

== Logins <ug-trouble-login>

#idx("login", "troubleshooting")
@ug-trouble-401 and @ug-trouble-403 cover what a client sees. Three more
faults concern the server and its security product.

=== The Server Has Not Its Own Identity <ug-trouble-stc>

#idx("HTTPD004W")
#idx("HTTPD003W")
#idx("STCUSER")
*Symptom.* The console shows #cmd("HTTPD004W RACINIT ENVIR=CREATE FAILED FOR user/group RC=n") at the start.

At the start the server logs on as the user id of #cmd("STCUSER") and the group
of #cmd("STCGROUP"), which the procedure passes in the PARM string. When the
logon fails, the server writes #cmd("HTTPD004W") and keeps the identity that the
task inherited. A cause is that the user id is not defined. With #cmd("RC=8")
on RAKF 1.2.x (TK5 before Update 6), from HTTPD 4.6.0, the cause can also be a
user table that is
missing or invalid (@ug-trouble-open). The server goes on under the inherited
identity, and that can be dangerous. With RAKF 1.2.x (TK5 before Update 6), and
with RAKF 2 (MVS/CE, TK5 Update 6) when the user table has no user with the name
of the procedure, this is the account STC/STCGROUP. On a standard RAKF profile
set it holds ALTER authority on every data set of the system. When RAKF 2 has a
user with the name of the procedure, the task keeps that user. On TK5 Update 6
this is the user #cmd("HTTPD"). Define the user id and
the group, then restart. #cmd("HTTPD003W") says that the server
could not enter supervisor state and so skipped the logon. "The Identity of the
Task" in "The Started Task and the Package" in the _HTTPD Reference_ has the
steps. On the healthy start the line is #cmd("HTTPD004I STC IDENTITY SET TO user/group VIA RACINIT"), as the captures in this chapter show.

=== Every Login Is Refused, HTTPD042W <ug-trouble-open>

#idx("HTTPD042W")#idx("HTTPPRB")#idx("RAKF0001")#idx("RAKF0004")
*Symptom.* The console shows #cmd("HTTPD042W SECURITY SYSTEM ACCEPTS ANY USERID, ALL LOGINS REFUSED") at the start. Every login gets 401, also for
users that are defined and use the right password. The server serves the paths
that need no login. Before the message the console shows #cmd("RAKF0001") and
#cmd("RAKF0002") for the logon of the task and for the user IDs
#cmd("HTTPPRB") and #cmd("STC"), and #cmd("RAKF0003") and #cmd("RAKF0009") if
the profile table is missing as well.

*Cause.* RAKF 1.2.x (TK5 before Update 6) has no valid user table, for example because the load of
#cmd("SYS1.SECURE.CNTL(USERS)") was rejected at the IPL (#cmd("RAKFUIDS2"),
#cmd("RAKFUIDSX")). RAKF then accepts every user ID. HTTPD 4.5.1 and later
find this at the start and refuse all logins. On TK5 Update 6 (RAKF 2.1.1) an
invalid user table stops the system at the IPL instead (@ug-security-open).

*Cure.* Correct the tables before the next IPL and read the lines of the load
in the log. Then restart HTTPD. A running server does not test again, and a
server that has written #cmd("HTTPD042W") keeps refusing until it is started
again. A good start has #cmd("RAKF0004") for the user ID #cmd("HTTPPRB") and
no #cmd("HTTPD042W"). @ug-security-open has the details.

=== A Changed Password Does Not Take Effect <ug-trouble-stale>

#idx("session", "stale")
#idx("password change")
#idx("SESSION_MAXAGE")
#idx("credential cache")
*Symptom.* An administrator changes a password in the security product, or
revokes a user. A client that logged in earlier is still accepted with the old
password, and the new password works as well.

HTTPD keeps a login in a table in its storage. A request with the same user,
password and address finds the entry and is answered from it. The server does
not ask the security product again, so the product's answer at the time of the
login is what counts. An entry ends in one of these ways:

- It is idle for #cmd("SESSION_TIMEOUT") minutes (default 30).
- It is older than #cmd("SESSION_MAXAGE") minutes (default 480), counted from
  the login. Activity does not renew it. The next request then asks the
  security product again, and a revoked user or a changed password take effect
  at that moment.
- The client logs out.
- The server stops.

The new password is a different key for the table, so a request with it asks the
security product and works. Only the old password is served from the table.

To end a login at once, restart the server, or have the user log out. If a
shorter life is what the site needs, lower #cmd("SESSION_TIMEOUT") and
#cmd("SESSION_MAXAGE"). Keep both above #cmd("CLIENT_TIMEOUT") in seconds, or
the server warns (@ug-trouble-sess). @ug-config shows both keywords.

From HTTPD 4.5 a module that asks for a new session can find that the security
product refuses the logon. Then the server marks the entry as stale. It does
not answer by password or token from that entry any more, and it frees the
entry 600 seconds later. The module answers 401. "Sessions" in "The Server
Module Interface" in the _HTTPD Reference_ has the result codes.

== A Module Does Not Run <ug-trouble-module>

#idx("module", "troubleshooting")
#idx("503")
#idx("HTTPD908E")
#idx("S806")
*Symptom.* The client gets 503 and a line that starts with
#cmd("External program"), and the console shows #cmd("HTTPD908E").

The route names a module, and the server could not run it, or the module ended
badly. This is a route to a module that is not in any library:

#screen(raw(read("../ex/ug-routes/route-nosuch-module-prm.txt")))

#screen(raw(read("../ex/ug-routes/nosuch-module-request.txt")))

The body says #cmd("External program NOSUCH was not found"). The server also
wrote #cmd("HTTPD908E EXTERNAL PROGRAM NOSUCH was not found") to the console.
The start had already warned about this module with #cmd("HTTPD440W MODULE NOSUCH NOT FOUND AT STARTUP, NOT HELD") (see the capture in
@ug-trouble-skip). The text after the module name is the reason, and it is the
same for the client and for the operator.

#tab(caption: [The reasons for a failed module])[
  #table(columns: (1.9in, 1fr),
    [Text], [Cause and cure],
    [was not found], [The module is in neither the STEPLIB nor the link list.
      The completion code is S806. Check the name in the route, and check that
      the member is in a library of the STEPLIB of the procedure.],
    [could not be loaded], [The LINK failed, and the cause is not S806. The
      module did not run.],
    [was dispatched without a program name], [The route has no program name.],
    [could not be started, ESTAE create failed], [The server could not set up
      the error exit for the LINK, so the module did not run.],
    [returned rc n], [The module ran and returned a negative code n of its
      own.],
    [failed with Sxxx ABEND], [The module ended with the system abend xxx. Look
      for the dump (@ug-trouble-s0c4). HTTPLUA reports an abend of a Lua
      request itself (@ug-trouble-lua-abend).],
    [failed with Unnnn ABEND], [The module ended with the user abend nnnn,
      in decimal. #cmd("U0801"), with the console line
      #cmd("@@CRT0 - No storage for C stack"), is a region that is too small,
      see below.],
  )
]

Only the abends leave a dump to look for. The other reasons mean that the
module did not run or ended by itself. After the module ended, the server frees
its storage. If that fails, it writes #cmd("HTTPD906W") with the module name and
the return code, and the storage stays until the server restarts. The worker
lives on in every case and serves the next request.

*The abend is U0801, and it comes under load.* Every request that runs a module
takes one block of storage for its stack: about 256 KB for a module that sets
nothing, about 128 KB for HTTPLUA 1.0.0, and about 64 KB for mvsMF. An earlier
build of HTTPLUA sets nothing. Up to #cmd("MAXTASK") requests run at once. When
the region has no free block of that size, the console shows
#cmd("@@CRT0 - No storage for C stack") and
#cmd("HTTPD908E EXTERNAL PROGRAM name failed with U0801 ABEND"), and the client
gets 503. The other requests go on. Lower #cmd("MAXTASK"), so that fewer
requests run at the same time, and keep #cmd("REGION=8M"). "The Started Task and
the Package" in the _HTTPD Reference_ has the sizes and the measurement.

*The module is in a library, and the route still fails.* The LINK searches the
STEPLIB of the started task first, and then the link list. Check that the
library is in the STEPLIB of the procedure that started the server, and that
the member has the name in the route. If the member comes from a development
library, that library has to be in the concatenation, and it has to come before
the production library so that its module wins.

*A new build of the module has no effect.* By default the server loads each
module once at the start and holds it until it stops. The requests use that
copy. Stop the task before you replace the load library, and start it again.
For development you can switch the holding off with #cmd("RESIDENT=NO"). A
module that was not found at the start (#cmd("HTTPD440W")) is not held. It
works as soon as it is in the library.

=== A Module Abends with S0C4 <ug-trouble-s0c4>

#idx("S0C4")
#idx("module", "static data")
#idx("storage key")
*Symptom.* The client gets 503 and
#cmd("External program name failed with S0C4 ABEND"). The same module worked
on the test system.

A module that the system fetches from an APF-authorized library or from the
link list lands in storage with the protection key 0. Its code runs with the
key 8. The first write to the storage of the module abends with S0C4. The
library decides, not the attribute AC(1) and not RENT. The module works when its
library is not in the APF list: the system fetches it with the key 8, and the
write is allowed. The same load module abends on a system where the library
is authorized.

This is why #cmd("HTTPD002I") matters (see @ug-trouble-apf). The form BY LIBRARY
(MODULE KEY 0) says that the modules are fetched with the key 0, and every
write to the static data of a module abends. The form BY SVC (MODULE KEY 8)
hides the fault. The key in the message is inferred from the way the step was
authorized and not measured.

The cure is in the module, not in the authorization. A module must not write to
a variable at file scope or to a static variable of a function, and it must not
change a string constant in place. Put the state into a local variable, onto
the heap, or into the storage that #cmd("__wsaget()") returns. Read-only data
such as tables is fine. The declaration decides for strings that a function
translates in place: #cmd("UCHAR text[] = \"...\"") is a copy on the stack, and
#cmd("UCHAR *text = \"...\"") points to the constant itself. A call of
#cmd("__super()") does not help, because a module can be in key 0 without the
right to switch. "Storage Rules" in "The Server Module Interface" in the
_HTTPD Reference_ has the rules. @ug-module shows a module that follows them.
Test a module with its library in the APF list before you call it done.

=== Two Abend Reports for a Lua Request <ug-trouble-lua-abend>

#idx("HTTPLUA", "abend")
#idx("abend", "HTTPLUA")
#idx("S913", "in a Lua script")
When a request abends inside HTTPLUA 1.0.0, the console shows two abend reports,
one after the other, and then #cmd("HTTPD908E"). Both reports have the same
abend code and the same #cmd("TCB") address.

- *The first report counts.* It shows the place where the request failed.
- The second report shows the place in HTTPLUA that passes the abend on to
  HTTPD. It names the module HTTPLUA, but it says nothing about the cause.

HTTPLUA catches the first abend, closes the data sets that are still open,
releases its own allocations, and abends again with the same code. HTTPD then
answers with the status 503, writes #cmd("HTTPD908E") and frees the storage of
the request.

Read the console from the #cmd("HTTPD908E") message upward, over the second
report, to the first #cmd("ABEND") line of the request. Here a script opens a
data set for writing that it is not allowed to write. The lines that are left
out are shown as three dots:

#screen(raw(read("../ex/ug-trouble/lua-abend.txt")))

In this example the first report names no module (#cmd("00000000")), because the
abend happens in the #cmd("OPEN") of the system. The names in its traceback lead
from #cmd("MAIN") of HTTPLUA to #cmd("FOPEN"), the open of the data set. The
security system writes its own messages before the first report.
#cmd("RAKF000A") names the user and the data set.

#idx("data sets", "left allocated by a Lua script")
#idx("IEF099I")
#note[*A defect* (libc370\#945): when the open of a data set itself abends, as in
this example, HTTPLUA cannot release what the open allocated. Each such request
leaves one DD allocation and about 1 KB of storage in the server. The data set
stays allocated to the server until HTTPD stops. A sequential data set that the
script opened for writing is held exclusively: no other job or user can write it
or read it, and a batch job that asks for it waits with
#cmd("IEF099I JOB name WAITING FOR DATA SETS"). A partitioned data set, when the
script opened a member, is held shared: its members can still be read and
written, but a job that needs the data set for itself (#cmd("DISP=OLD")) waits.
Stop HTTPD and start it again to free the data set. Correct the script or the
access rules first, because each new request holds it again.]

== A Response Takes Five Seconds <ug-trouble-wait>

#idx("keep-alive", "wait")
#idx("header terminator")
#idx("Transfer-Encoding")
*Symptom.* A module answers 200 with the right body, but the client needs
about five seconds before it is done.

Look at the headers of such a response. This is a module that has the pitfall:

#screen(raw(read("../ex/ug-module/pitfall-blank-line-headers.txt")))

There is no #cmd("Content-Length") and no #cmd("Transfer-Encoding"), and the
header #cmd("Connection") says #cmd("keep-alive"). The client cannot tell where
the body ends. It waits until the server closes the connection, and the server
does this only when its keep-alive wait ends. The time of the whole request
shows it:

#screen(raw(read("../ex/ug-module/pitfall-blank-line.txt")))

The same module, written correctly, takes this:

#screen(raw(read("../ex/ug-module/timing.txt")))

The cause is how the server finds the end of the headers. #cmd("http_printf")
watches for a call whose text is exactly #cmd("\"\\r\\n\""). When it sees that
call, it adds #cmd("Transfer-Encoding: chunked") for an HTTP/1.1 request that
has no #cmd("Content-Length"), and it turns chunking on. A blank line that is
joined to the last header in one call is not found. The module with the pitfall
ends its headers like this:

#screen(```c
http_resp(httpc, 200);
http_printf(httpc, "Content-Type: text/plain\r\n\r\n");
http_printf(httpc, "Hello, %s!\n", name);
```)

The right module sends the blank line as a call of its own:

#screen(```c
http_resp(httpc, 200);
http_printf(httpc, "Content-Type: text/plain\r\n");
http_printf(httpc, "\r\n");
http_printf(httpc, "Hello, %s!\n", name);
```)

A module can also send a #cmd("Content-Length") header and then it is not
chunked. The wait in the capture is close to the default of
#cmd("KEEPALIVE_TIMEOUT"), which is 5 seconds. "Chunked Transfer" in "HTTP
Behaviour and Limits" in the _HTTPD Reference_ has the rules, and @ug-module
shows the complete module.

== A Request Is Slow <ug-trouble-slow>

#idx("request trace", "slow request")
#idx("TRACE")
*Symptom.* A client says that one request takes long. You want to know whether
the time went to the client, to the server, to a module or to the send. The
request trace records the time of each phase of every request, so it answers
this. It has to be on before the request is made, because the server reads
#cmd("TRACE=") only at its start. If it is off, switch it on with the steps in
@ug-config-trace and wait for the problem to come again.

The target #cmd("TRACE") of HTTPDSRV shows the table. The parameter #cmd("min")
is a number of milliseconds. It leaves out the finished requests that took less.
A request that is still running is always in the answer. The first line of the
answer holds the totals, and the filter #cmd("tail -n +2") cuts it. The filter
#cmd("cut") keeps the words of interest: the number of the request, its worker,
its number on the connection, whether it still runs, the last phase it reached,
its age in milliseconds, the times of the request line and of the end of the
headers, the number of waits for the client, and the path.

The first capture was made while a client held a request back. The client had
sent the request line and no header line, and the readout is from the third
second:

#screen(raw(read("../ex/ug-trouble/trace-slow-live.txt")))

The first line is the request of the slow client. It still runs (#cmd("live=1")).
Its last phase is #cmd("line1"): the server read the request line after 4 ms,
and since then it has waited for the header lines. The word #cmd("req") is
#cmd("-"), because the end of the headers was not reached. The server has
gone back to waiting for the client seven times (#cmd("polls=7")), and each
wait lasts up to half a second. The time is not the time of the server. The second line is the request
that read the trace.

The second capture was made after the client had sent the rest:

#screen(raw(read("../ex/ug-trouble/trace-slow-done.txt")))

The request ended with #cmd("last=end") after 5,537 ms. The end of the headers
came at 5,517 ms, so the server needed 20 ms for everything that follows. The
cause of the long request is the client.

When the time is not in the wait for the client, find the largest gap between
two phases. The next table says what each gap is. The Reference lists the
phases in "The Display Modules" (target #cmd("TRACE")).

#tab(caption: [Where the time of a request goes])[
  #table(columns: (1.5in, 1fr),
    [Gap], [Meaning],
    [accept to #cmd("run")], [The request waited for a worker. All workers
      were busy (@ug-trouble-workers).],
    [#cmd("run") to #cmd("req")], [The server waited for the client to send the
      request line and the headers. #cmd("polls") counts these waits, half a
      second each.],
    [#cmd("req") to #cmd("parse")], [The server parsed the request. For a POST
      it also read the body, so a client that sends its body slowly shows up
      here. From HTTPD 4.7.1 #cmd("polls") counts the waits for the body too,
      0.05 second each.],
    [#cmd("parse") to #cmd("cred")], [The server resolved the credential of the
      request.],
    [#cmd("cred") to #cmd("route")], [The server checked the policy of the
      route, with the RACF check of #cmd("RES=") if the route has one.],
    [#cmd("lnk0") to #cmd("lnk1")], [The module ran. The time includes the load
      of the module if the server does not hold it in storage
      (@ug-trouble-module).],
    [#cmd("snd1") to #cmd("sndl")], [The server sent the data.
      #cmd("txst") counts the pauses of a tenth of a second in which TCP/IP
      took no data, for a chunked response and for a static file: the client
      or the network is slow to receive.],
  )
]

The trace shows what the server did and nothing of the network. A request that
is fast in the trace and slow for the client was slow in the client or in the
network. On a connection that stays open, the record of the second
request starts at the end of the first one, so its #cmd("line1") includes the
time that the client needed to send it. A finished request that took a second or
more stays in the table longer than a fast one, so a slow request is still there
when you look.

== Static Files Are Not Served <ug-trouble-static>

#idx("UFSD", "troubleshooting")
#idx("HTTPD044W")
#idx("HTTPD043W")
*Symptom.* Every request for a file gets 503, or 404, also for files that are
in the image.

HTTPD reads files through UFSD. A 503 with the body
#cmd("503 file system not available: UFSD not reachable or a different level")
and the message
#cmd("HTTPD043W UFSD NOT REACHABLE OR A DIFFERENT LEVEL, FILES UNAVAILABLE")
on the console say that UFSD gave HTTPD no session. HTTPD writes the message at
most once in 60 seconds. The usual cause is a UFSD that does not run, or one of
the other line: HTTPD 4.7.0 works with UFSD 2.0 only (the _HTTPD Reference_ has
the message). Once UFSD runs, the next request is served, also on a connection
that stayed open (@ug-static-noufsd).

#idx("HTTPD503E")#idx("HTTPLUA", "file system not available")
HTTPLUA 1.0.0 answers a request for a Lua script with the same status and body,
whether the script exists or not. The console shows
#cmd("HTTPD503E HTTPLUA: script \"path\" not read, file system not available")
for each such request. This message comes from HTTPLUA, so the _HTTPD
Reference_ does not list it. HTTPLUA also answers 503 when HTTPD has no handle
for the file system, or after #cmd("HTTPD046E"), where a request for a file
gets 404.

A 404 says that HTTPD found no file that it could open, or that it has no handle
for the file system at all (#cmd("HTTPD044W UNABLE TO INITIALIZE FILE SYSTEM")
at the start, or #cmd("UFS=0")). A refusal of the user is a 403
(@ug-trouble-403). For a 404, check in this order:

+ The console has no #cmd("HTTPD046E"). The message says that UFSD did not set
  the identity of the file session. Its return code 84 means that the server is
  not authorized (@ug-install-auth).
+ UFSD runs, and it is a UFSD 2.0.
+ The image is mounted, and it is a disk of format 2. The operator command
  #cmd("F UFSD,MOUNT LIST") shows the mounts.
+ The mount point is the value of #cmd("DOCROOT"). The default is #cmd("/www").
+ The file is in the image, with the path of the request.
+ The Parmlib member does not set #cmd("UFS=0"). The value 0 switches the file
  system off, and then no file is served.

@ug-static shows the document root and the mount.

== Requests Wait or Workers Abend <ug-trouble-workers>

#idx("workers", "busy")
#idx("HTTPD062E")
#idx("HTTPD063E")
*Requests wait.* A worker serves one connection until it is closed. A
connection with keep-alive holds its worker, also while the connection is idle,
for at most #cmd("KEEPALIVE_TIMEOUT") seconds between two requests. When all
workers up to #cmd("MAXTASK") are busy, a further client has to wait for a free
worker. Raise #cmd("MAXTASK") with #cmd("F HTTPD,SET MAXTASK n"), but read about
the region in @ug-trouble-module first, or lower
#cmd("KEEPALIVE_TIMEOUT") (@ug-config). The command #cmd("F HTTPD,D T") shows
the threads of the server. If one request is stuck in a module, the module is
the cause, and more workers do not cure it.
At the stop the server waits up to 10 seconds for the socket thread to end. It
writes #cmd("HTTPD040I") while it waits and #cmd("HTTPD041I") when it detaches
the task.

*A worker abends.* An abend in a module does not stop the worker
(@ug-trouble-module). An abend in the code of the server gives
#cmd("HTTPD062E ABEND code IN WORKER(..) CLIENT(..) SOCKET(n)"). The code is the
abend word in eight hex digits. The server closes the client, and the worker
goes on with the next request. #cmd("HTTPD063E") says that the worker could not
set up its recovery, and that it dropped the client. A repeated
#cmd("HTTPD062E") with the same code points to the server and not to a
module. @ug-ops describes the recovery.

== Reading the Master Trace Table <ug-trouble-mtt>

#idx("master trace table")
#idx("/.dmtt")
#idx("HTTPDMTT")
Every console message goes into the Master Trace Table, and HTTPD writes to the
console only what an operator can act on. So the table is where you look after
a failure, also when nobody watched the console. The display module HTTPDMTT
shows the table over HTTP when a route for it exists (@ug-ops shows the route).
This request returns the whole table as plain text, and #cmd("grep") picks out
the messages of HTTPD:

#screen(```
curl -s -u IBMUSER:password "http://localhost:8080/.dmtt?d=1" | grep HTTPD
```)

With the parameter #cmd("d=1") the answer is plain text. Without it, the answer
is an HTML page. The module does not search or select. The table holds only
the recent messages, so a server that has run for a long time may have lost the
messages of its start. Read the table soon after a failure. This is the end of
the table after the start of the test server. The capture shows the last
lines:

#screen(raw(read("../ex/ug-ops/dmtt-tail.txt")))

The table is the whole console log of the system. Protect the route with a
login mode, and with a resource check if you can (@ug-security).

== What to Collect <ug-trouble-report>

#idx("problem report")
When a problem stays, collect these items before you ask for help:

- the messages of the start, from the banner to #cmd("HTTPD001I"), or the lines
  of the failure, from the console or from the Master Trace Table
- the Parmlib member that the server read
- the output of #cmd("F HTTPD,D V") and #cmd("F HTTPD,D C"), which show the
  version and the configuration that the server runs
- the status line and the body of the response, from #cmd("curl -i")
- for a module that abended, the name and the abend code from #cmd("HTTPD908E")
  and the dump, if you have it

Remove passwords and the names of your own systems from what you send.
