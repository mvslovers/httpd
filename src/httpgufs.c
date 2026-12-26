/* HTTPGUFS.C
** Get or create the UFS session of the current request (lazy init)
**
** The session is opened by the first call of a request and given back by
** http_reset() (issue #514).  The identity it runs under is set here (issue
** #507): the user the request was authenticated as, nobody for a request that
** was not.  A session whose identity cannot be set is not handed out.
*/
#define HTTP_PRIVATE
#include "httpd.h"
#include "httpdmsg.h"
#include "httpuid.h"
#include "httpgive.h"

__asm__("\n&FUNC SETC 'HTTPGUFS'");

/* HTTPD046E, once per start: a request that fails here fails the same way
   on every request that follows */
static void
ident_failed(HTTPC *httpc, int rc)
{
    HTTPD *httpd = httpc->httpd;

    if (httpd->ufsid_msg) return;
    httpd->ufsid_msg = 1;
    wtof(MSG_UFS_IDENT_FAILED, rc);
}

/* user id and group name of the ACEE of the request (length-prefixed in the
   ACEE), NUL-terminated; empty when the request is not authenticated */
static void
request_user(ACEE *acee, char *user, char *group)
{
    unsigned  ulen = 0;
    unsigned  glen = 0;

    if (acee) {
        ulen = (unsigned char) acee->aceeuser[0];
        glen = (unsigned char) acee->aceegrp[0];
        if (ulen > 8) ulen = 8;
        if (glen > 8) glen = 8;
        memcpy(user,  acee->aceeuser + 1, ulen);
        memcpy(group, acee->aceegrp + 1, glen);
    }
    user[ulen]  = '\0';
    group[glen] = '\0';
}

/* The session is not handed out while its identity is unknown, but it is not
   freed here either: a module may hold the pointer of an earlier call of this
   request.  It is freed by http_reset() or http_close(), and the per-task
   alias that would let the C library reach it is cleared meanwhile. */
static void
withhold(HTTPC *httpc)
{
    CLIBCRT *crt = __crtget();

    if (crt && crt->crtufs == httpc->ufs) crt->crtufs = NULL;
}

/* ufsnew() answered NULL.  UFSD not running and UFSD of the other line look
   the same from here, so the message names neither.  One line per
   UFSGONE_INTERVAL: every file request of every client ends here while UFSD
   is away.  The timestamp sits in the HTTPD block, guarded like the read
   error counters (httpfile.c). */
static void
ufs_gone(HTTPD *httpd)
{
    unsigned held = 0;          /* not reported: the line carries no count */
    unsigned dummy;
    int      lockrc;
    int      report;

    lockrc = lock(&httpd->ufsgone_last, LOCK_EXC);
    report = httpgive(&httpd->ufsgone_last, &held, (unsigned)time(NULL),
                      UFSGONE_INTERVAL, &dummy);
    if (lockrc == 0) unlock(&httpd->ufsgone_last, LOCK_EXC);

    if (report) wtof(MSG_UFS_GONE);
}

/* Open a session if there is none.  Returns 1 when ufsnew()
   failed; 0 otherwise, also when a new session had to be discarded because it
   could not be made nobody (HTTPD046E): UFSD is there in that case. */
static int
open_session(HTTPC *httpc)
{
    int     gone = 0;
    int     rc;

    if (!httpc->ufs && httpc->httpd->ufssys) {
        /* Pin the session to subpool 0 (issue #154).  A CGI reaches this
           through the httpx vector, so during a module window ufsnew() would
           allocate under the module's ambient subpool -- but the session hangs
           off httpc->ufs and is released by http_close(), after the module has
           returned or abended.  libufs allocates it, so the bracket has to sit
           here rather than at the allocation. */
        UCHAR sp = __setsp(0);

        httpc->ufs = ufsnew();
        if (httpc->ufs) {
            CLIBCRT *crt = __crtget();
            if (crt) crt->crtufs = httpc->ufs;

            /* A new session is the identity of its caller: nobody for an
               authorized caller, the ACEE of the address space for any
               other.  Say which, rather than find out from the files.  Nobody
               else holds it yet, so it can go at once. */
            rc = httpuid_nobody(httpc->ufs);
            if (rc) {
                ident_failed(httpc, rc);
                http_drop_ufs(httpc);
            }
        }
        else {
            gone = 1;
            ufs_gone(httpc->httpd);
        }

        __setsp(sp);
    }

    return gone;
}

/* Not a pure query: without a session this opens one (and may write
   HTTPD043W or HTTPD046E), and only a failed ufsnew() counts as gone. */
int
http_ufs_gone(HTTPC *httpc)
{
    return open_session(httpc);
}

#undef http_get_ufs
UFS *
http_get_ufs(HTTPC *httpc)
{
    char    user[9];
    char    group[9];
    ACEE    *acee;
    int     rc;

    open_session(httpc);

    if (httpc->ufs) {
        /* The user of this request, or nobody; not again while the session
           is already set for it.  Only a credential issued to the address
           of the request counts, the same test auth_gate() makes: a token
           from another address is no login (route without AUTH=, #507). */
        acee = httpuid_acee(httpc->cred ? httpc->cred->acee : NULL,
                            httpc->cred ? httpc->cred->id.addr : 0,
                            httpc->addr);
        request_user(acee, user, group);
        rc = httpuid_begin(httpc->ufs, acee, user, group);
        if (rc) {
            ident_failed(httpc, rc);
            withhold(httpc);
            return NULL;
        }

        /* back after an earlier refusal of this request */
        {
            CLIBCRT *crt = __crtget();
            if (crt && !crt->crtufs) crt->crtufs = httpc->ufs;
        }
    }
    return httpc->ufs;
}
