/* TSTUIDLV.C
** The identity of a UFS session against a real UFSD 2.0 (src/httpuid.c),
** issue #507.  TSTUID checks the logic over a stand-in; this is the server's
** answer: what UFSD holds for the session after httpuid_begin() and
** httpuid_nobody(), and what that lets the session read.
**
** The program is authorized (clib_apf_setup(), the way HTTPD is), so its
** session is nobody until it sets a user.  It makes /tmp/h507 with three
** files:
**
**   pub.txt    root's, rw-r--r--       anyone reads it
**   priv.txt   IBMUSER's, rw-------    only IBMUSER reads it
**   root.txt   root's, rw-------       neither reads it
**
** and opens them as nobody and as IBMUSER.  PARM=KEEP leaves them in place
** (the HTTPD run serves them); without it the program removes them.  A system
** without a UFSD 2.0 (ufsnew() fails: none running, or one of another
** release) skips the test.
**
** IBMUSER has to be uid 1000 in the /etc/passwd of the UFSD root, which is
** what UFSFMT writes for OWNER IBMUSER, UID 1000.
*/
#include <stdio.h>
#include <string.h>
#include <mvs/apf.h>
#include "httpuid.h"
#include <mbtcheck.h>

#define DIR     "/tmp/h507"
#define IBMUID  1000U

static int
put(UFS *ufs, const char *path, char *text)
{
    UFSFILE *fp = ufs_fopen(ufs, path, "w");

    if (!fp) return 0;
    ufs_fwrite(text, 1, strlen(text), fp);
    ufs_fclose(&fp);
    return 1;
}

/* the uid UFSD holds for the session, 0xFFFFFFFF when it does not say */
static unsigned
uid_of(UFS *ufs, unsigned *source)
{
    UFS_USER u;

    if (ufs_getuser(ufs, &u) != 0) return 0xFFFFFFFFU;
    if (source) *source = u.source;
    return u.uid;
}

/* 1 when the session can open path for reading */
static int
can_read(UFS *ufs, const char *path)
{
    UFSFILE *fp = ufs_fopen(ufs, path, "r");

    if (!fp) return 0;
    ufs_fclose(&fp);
    return 1;
}

static void
remove_all(UFS *ufs)
{
    ufs_remove(ufs, DIR "/pub.txt");
    ufs_remove(ufs, DIR "/priv.txt");
    ufs_remove(ufs, DIR "/root.txt");
    ufs_rmdir(ufs, DIR);
}

int main(int argc, char **argv)
{
    UFS         *ufs;
    int         keep = (argc > 1 && strcmp(argv[1], "KEEP") == 0);
    int         bad  = 0;
    unsigned    src  = 99;
    char        acee_a;                 /* only its address matters */

    printf("=== HTTPD UFS session identity against UFSD 2.0 ===\n");

    if (clib_apf_setup(argv[0]) != 0) {
        printf("TSTUIDLV: not authorized, test skipped\n");
        return 0;
    }
    ufs = ufsnew();
    if (!ufs) {
        printf("TSTUIDLV: no UFSD 2.0 to talk to, test skipped\n");
        return 0;
    }

    /* what a new session of an authorized caller is */
    CHECK_EQ(httpuid_nobody(ufs), 0, "the session is made nobody");
    CHECK_EQ(uid_of(ufs, &src), 65534U, "UFSD holds uid 65534");
    CHECK_EQ(src, 2U, "set by SETUSER");

    /* the files, as root */
    CHECK_EQ(ufs_setids(ufs, "ROOT", "ROOT", 0U, 0U, NULL, 0U), 0,
             "the session is made root to seed the files");
    remove_all(ufs);
    (void)ufs_mkdir(ufs, DIR);
    bad |= !put(ufs, DIR "/pub.txt", "PUBLIC\n")
        || ufs_chmod(ufs, DIR "/pub.txt", 0644) != 0;
    bad |= !put(ufs, DIR "/priv.txt", "PRIVATE\n")
        || ufs_chown(ufs, DIR "/priv.txt", IBMUID, 100U) != 0
        || ufs_chmod(ufs, DIR "/priv.txt", 0600) != 0;
    bad |= !put(ufs, DIR "/root.txt", "ROOT\n")
        || ufs_chmod(ufs, DIR "/root.txt", 0600) != 0;
    CHECK_EQ(bad, 0, "the three files are made");

    /* a request that is not authenticated, after the reset of the one
       before (the session was root for the seeding above) */
    CHECK_EQ(httpuid_nobody(ufs), 0, "the reset after the seeding");
    CHECK_EQ(httpuid_begin(ufs, NULL, NULL, NULL), 0, "begin without a user");
    CHECK_EQ(uid_of(ufs, NULL), 65534U, "nobody: uid 65534");
    CHECK_EQ(can_read(ufs, DIR "/pub.txt"), 1, "nobody reads pub.txt");
    CHECK_EQ(can_read(ufs, DIR "/priv.txt"), 0, "nobody does not read priv.txt");
    CHECK_EQ(ufs_last_rc(ufs), UFSD_RC_EACCES, "... it is refused with 72");
    CHECK_EQ(can_read(ufs, DIR "/root.txt"), 0, "nobody does not read root.txt");

    /* a request authenticated as IBMUSER */
    CHECK_EQ(httpuid_begin(ufs, &acee_a, "IBMUSER", NULL), 0,
             "begin as IBMUSER");
    CHECK_EQ(uid_of(ufs, &src), IBMUID, "IBMUSER: uid 1000");
    CHECK_EQ(src, 2U, "... as SETUSER set it");
    CHECK_EQ(can_read(ufs, DIR "/pub.txt"), 1, "IBMUSER reads pub.txt");
    CHECK_EQ(can_read(ufs, DIR "/priv.txt"), 1, "IBMUSER reads its own priv.txt");
    CHECK_EQ(can_read(ufs, DIR "/root.txt"), 0, "IBMUSER does not read root.txt");
    CHECK_EQ(ufs_last_rc(ufs), UFSD_RC_EACCES, "... it is refused with 72");

    /* the reset between two requests of a connection, and the next request
       without authentication: no longer IBMUSER */
    CHECK_EQ(httpuid_nobody(ufs), 0, "the reset between requests");
    CHECK_EQ(uid_of(ufs, NULL), 65534U, "after it UFSD holds uid 65534");
    CHECK_EQ(can_read(ufs, DIR "/priv.txt"), 0,
             "the next request does not read IBMUSER's file");
    CHECK_EQ(ufs_last_rc(ufs), UFSD_RC_EACCES, "... it is refused with 72");

    /* the same without the reset: IBMUSER, then a request without a user */
    CHECK_EQ(httpuid_begin(ufs, &acee_a, "IBMUSER", NULL), 0, "IBMUSER again");
    CHECK_EQ(httpuid_begin(ufs, NULL, NULL, NULL), 0, "then no user");
    CHECK_EQ(can_read(ufs, DIR "/priv.txt"), 0,
             "begin without a user takes IBMUSER's rights away");

    if (!keep) {
        (void)ufs_setids(ufs, "ROOT", "ROOT", 0U, 0U, NULL, 0U);
        remove_all(ufs);
    }
    ufsfree(&ufs);
    return mbt_test_summary("TSTUIDLV");
}
