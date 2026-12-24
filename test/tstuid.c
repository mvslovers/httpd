/* TSTUID.C
** Tests for httpuid_begin() / httpuid_nobody() -- the identity of the UFS
** session of a request (src/httpuid.c), issue #507.
**
** The session of a connection serves every request of it, and UFSD keeps the
** identity it was last given.  Two requests on one kept-alive connection, the
** first authenticated as A and the second not, must not both run as A.
**
** The server is a stand-in: the four libufs calls the code under test makes
** are defined here, over a record that holds what UFSD would hold.  httpuid.c
** is free of httpd.h, so this is a DUAL test.
*/
#include <stdio.h>
#include <string.h>
#include "httpuid.h"
#include <mbtcheck.h>

typedef struct fake FAKE;
struct fake {
    void        *acee;          /* ufs_set_acee(): the client-side note   */
    unsigned    uid;            /* what UFSD holds for the session        */
    char        owner[9];
    char        group[9];
    int         setuser_rc;     /* answer of the next SETUSER, 0 = ok     */
    int         setuser_calls;
};

int
ufs_setids(UFS *ufs, const char *userid, const char *group,
           unsigned uid, unsigned gid, const unsigned *groups,
           unsigned ngroups)
{
    FAKE *f = (FAKE *)ufs;

    (void)gid; (void)groups; (void)ngroups;
    f->setuser_calls++;
    if (f->setuser_rc) return f->setuser_rc;
    f->uid = uid;
    strcpy(f->owner, userid);
    strcpy(f->group, group ? group : "");
    return 0;
}

int
ufs_setuser(UFS *ufs, const char *userid, const char *group)
{
    FAKE *f = (FAKE *)ufs;

    f->setuser_calls++;
    if (f->setuser_rc) return f->setuser_rc;
    f->uid = 1000;
    strcpy(f->owner, userid);
    strcpy(f->group, group ? group : "");
    return 0;
}

void *
ufs_get_acee(UFS *ufs)
{
    return ((FAKE *)ufs)->acee;
}

void *
ufs_set_acee(UFS *ufs, void *acee)
{
    FAKE *f   = (FAKE *)ufs;
    void *old = f->acee;

    f->acee = acee;
    return old;
}

int main(void)
{
    FAKE    f;
    UFS     *ufs = (UFS *)&f;
    char    acee_a, acee_b;             /* only their addresses matter */

    printf("=== HTTPD UFS session identity tests ===\n");

    /* a new session of an authorized caller is nobody; say so */
    memset(&f, 0, sizeof f);
    CHECK_EQ(httpuid_nobody(ufs), 0, "nobody is set");
    CHECK_EQ((int)f.uid, 65534, "nobody has uid 65534");
    CHECK(strcmp(f.owner, "") == 0, "nobody has no owner name");

    /* request 1: authenticated as A */
    CHECK_EQ(httpuid_begin(ufs, &acee_a, "USERA", "GRPA"), 0,
             "begin for user A");
    CHECK(strcmp(f.owner, "USERA") == 0, "the session acts for A");
    CHECK(strcmp(f.group, "GRPA") == 0, "with the group of A");
    CHECK_EQ(f.acee == &acee_a, 1, "the session notes A's ACEE");

    /* the same request asks again (a module, a second open): no new call */
    f.setuser_calls = 0;
    CHECK_EQ(httpuid_begin(ufs, &acee_a, "USERA", "GRPA"), 0,
             "begin for A again");
    CHECK_EQ(f.setuser_calls, 0, "A is not set twice");

    /* end of request 1: the reset between requests */
    CHECK_EQ(httpuid_nobody(ufs), 0, "reset after request 1");
    CHECK(strcmp(f.owner, "") == 0, "after the reset nobody is the owner");
    CHECK_EQ((int)f.uid, 65534, "after the reset the uid is nobody's");
    CHECK_EQ(f.acee == NULL, 1, "after the reset no ACEE is noted");

    /* request 2 of the connection: no authentication */
    f.setuser_calls = 0;
    CHECK_EQ(httpuid_begin(ufs, NULL, "", ""), 0,
             "begin for a request without authentication");
    CHECK(strcmp(f.owner, "") == 0, "request 2 does not run as A");
    CHECK_EQ(f.setuser_calls, 0, "nobody is not set again");

    /* the same without the reset: a session still noted for A, a request
       without authentication asks for nobody */
    CHECK_EQ(httpuid_begin(ufs, &acee_a, "USERA", NULL), 0, "A again");
    CHECK_EQ(httpuid_begin(ufs, NULL, NULL, NULL), 0,
             "then a request without authentication");
    CHECK(strcmp(f.owner, "") == 0, "begin(NULL) takes A's identity away");
    CHECK_EQ((int)f.uid, 65534, "begin(NULL) is nobody");

    /* an ACEE without a user id is nobody, not a user "" */
    CHECK_EQ(httpuid_begin(ufs, &acee_b, "", NULL), 0, "empty user id");
    CHECK(strcmp(f.owner, "") == 0, "an empty user id is nobody");

    /* A and then B on one session: B, not A */
    CHECK_EQ(httpuid_begin(ufs, &acee_a, "USERA", NULL), 0, "A");
    CHECK_EQ(httpuid_begin(ufs, &acee_b, "USERB", NULL), 0, "B");
    CHECK(strcmp(f.owner, "USERB") == 0, "the session acts for B");

    /* UFSD refuses (a caller that is not authorized: UFSD_RC_PERM) or is
       not there (-1): the code is handed back, nothing is claimed */
    f.setuser_rc = UFSD_RC_PERM;
    CHECK_EQ(httpuid_begin(ufs, &acee_a, "USERA", NULL), UFSD_RC_PERM,
             "a refused SETUSER is reported");
    CHECK_EQ(f.acee != NULL && f.acee != &acee_a && f.acee != &acee_b, 1,
             "a refused SETUSER leaves a note that is no identity");
    CHECK_EQ(httpuid_nobody(ufs), UFSD_RC_PERM, "a refused reset is reported");
    f.setuser_rc = -1;
    CHECK_EQ(httpuid_begin(ufs, &acee_a, "USERA", NULL), -1,
             "UFSD not reachable is reported");

    /* after a failure the identity is not known, and nobody is asked for
       again: a session that failed to become A is not nobody by default */
    f.setuser_rc = 0;
    f.setuser_calls = 0;
    CHECK_EQ(httpuid_begin(ufs, NULL, NULL, NULL), 0,
             "nobody after a failure");
    CHECK_EQ(f.setuser_calls, 1, "UFSD is told nobody again");
    CHECK_EQ(f.acee == NULL, 1, "and the note is nobody's");
    f.setuser_rc = UFSD_RC_PERM;
    CHECK_EQ(httpuid_begin(ufs, &acee_a, "USERA", NULL), UFSD_RC_PERM,
             "refused again");
    f.setuser_rc = 0;
    f.setuser_calls = 0;
    CHECK_EQ(httpuid_begin(ufs, &acee_a, "USERA", NULL), 0,
             "A after a failure");
    CHECK_EQ(f.setuser_calls, 1, "UFSD is told A again, not skipped");

    CHECK_EQ(httpuid_begin(NULL, &acee_a, "USERA", NULL), UFSD_RC_INVALID,
             "no session");
    CHECK_EQ(httpuid_nobody(NULL), UFSD_RC_INVALID, "no session, nobody");

    /* a credential counts for the request only at the address it was issued
       to (the binding auth_gate() holds): a token shown from another address
       is nobody's request here */
    CHECK_EQ(httpuid_acee(&acee_a, 0x7F000001U, 0x7F000001U) == &acee_a, 1,
             "a credential of the address of the request counts");
    CHECK_EQ(httpuid_acee(&acee_a, 0x7F000001U, 0x0A000005U) == NULL, 1,
             "a credential of another address is nobody");
    CHECK_EQ(httpuid_acee(NULL, 0x7F000001U, 0x7F000001U) == NULL, 1,
             "no credential is nobody");
    CHECK_EQ(httpuid_acee(NULL, 0, 0) == NULL, 1,
             "no credential and no address is nobody");

    /* what http_get_ufs() does with it: the session of a request whose
       token comes from another address runs as nobody, not as the owner */
    memset(&f, 0, sizeof f);
    CHECK_EQ(httpuid_nobody(ufs), 0, "new session");
    {
        void *acee = httpuid_acee(&acee_a, 0x7F000001U, 0x0A000005U);
        CHECK_EQ(httpuid_begin(ufs, acee, "USERA", "GRPA"), 0, "begin");
    }
    CHECK(strcmp(f.owner, "") == 0, "from another address: nobody");
    CHECK_EQ((int)f.uid, 65534, "from another address: uid 65534");

    return mbt_test_summary("TSTUID");
}
