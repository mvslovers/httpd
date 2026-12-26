/* TSTFADR.C
** Test for a token presented from another address (issue #517) --
** http_resolve_credential() (HTTPRSCR, src/httprscr.c) and httptkcr()
** (HTTPTKCR).
**
** auth_gate() accepted a credential only when it was issued to the address of
** the request, but the credential was attached to httpc->cred by its token
** alone.  On a route that asks for no login a module therefore got the ACEE,
** the userid and the password of the token's owner.  Such a token must count
** as no token:
**   - it resolves only from the address it was issued to, and the refusal
**     leaves the owner's session alive;
**   - it does not hide a credential the same request carries further down the
**     order: a valid LtpaToken2 behind a foreign Sec-Token, a valid Basic
**     header behind a foreign cookie;
**   - a module sees no user: http_get_acee(), http_get_userid() and
**     http_get_password() give nothing, http_new_session() and http_logout()
**     have nothing to act on.
**
** A refusal, for whatever reason, also leaves the entry's idle time alone
** (issue #521).
**
** MVS-only (blowfish + RACF SVCs).  The part that logs on needs APF like
** TSTGUID; without it that part is skipped, not failed.
*/
#define HTTP_PRIVATE
#include "httpd.h"
#include <mvs/apf.h>    /* __autask() -- APF-authorise for racf_login() */
#include <mbtcheck.h>
#include "tstacct.h"

#undef array_count

#define SEC_TOKEN   "HTTP_Cookie-Sec-Token"
#define LTPA_TOKEN  "HTTP_Cookie-LtpaToken2"
#define AUTHZ       "HTTP_Authorization"

#define OWNER       0xC0A8017B      /* 192.168.1.123: the token's client */
#define OTHER       0xC0A8017C      /* another client */

/* drop the variables of the previous request */
static void
new_request(HTTPC *httpc, unsigned addr)
{
    unsigned n, count;

    if (httpc->env) {
        count = array_count(&httpc->env);
        for (n = 0; n < count; n++) free(httpc->env[n]);
        array_free(&httpc->env);
    }
    httpc->addr = addr;
    httpc->cred = NULL;
}

static void
header(HTTPC *httpc, const char *name, const char *value)
{
    http_set_env(httpc, (const UCHAR *) name, (const UCHAR *) value);
}

/* the cookie (or Bearer) string of a token; the caller frees it */
static char *
encode(CREDTOK *tok)
{
    size_t len = 0;

    return base64_encode((void *) tok, sizeof(CREDTOK), &len);
}

/* A rejected token leaves the entry unchanged (issue #521): only an accepted
   one may move `last`, or a client that gets no access could still keep the
   owner's session from going idle.  `old` is the value the stamp is set back
   to before every lookup. */
static void
stamp(CRED *cred, const char *b64)
{
    time64_t    old;
    time64_t    created = cred->created;

    memset(&old, 0, sizeof(old));

    cred->last = old;
    CHECK(httptkcr(b64, 0, OTHER) == NULL &&
          difftime64(cred->last, old) == 0,
          "another address: refused, `last` unchanged");

    cred->created = old;                    /* logged in long ago */
    CHECK(httptkcr(b64, 60, OWNER) == NULL &&
          difftime64(cred->last, old) == 0,
          "over the maximum age: refused, `last` unchanged");
    cred->created = created;

    cred->flags |= CRED_FLAG_STALE;
    CHECK(httptkcr(b64, 0, OWNER) == NULL &&
          difftime64(cred->last, old) == 0,
          "marked stale: refused, `last` unchanged");
    cred->flags &= ~CRED_FLAG_STALE;

    CHECK(httptkcr(b64, 60, OWNER) == cred &&
          difftime64(cred->last, old) > 0,
          "accepted: `last` is refreshed");
}

/* a stored credential for one address, without RACF: no ACEE */
static CRED *
stored(HTTPD *httpd, unsigned addr, const char *user)
{
    CREDID  id;
    CREDTOK tok;
    CRED    *cred;

    id = credid_init(NULL);
    credid_update(&id, &addr, (unsigned char *) user,
                  (unsigned char *) "NOPASS");
    credid_enc(&id, &id);
    tok  = credtok_rand(httpd->credkey, &id);
    cred = cred_new(&id, &tok, NULL, 0);
    if (cred && cred_add(cred) != 0) return NULL;
    return cred;
}

int main(void)
{
    HTTPD    *httpd;
    HTTPC    *x;
    CRED     *mine;
    CRED     *theirs;
    CRED     *sess;
    CRED     *basic;
    CREDTOK   tok;
    char     *b64;
    char     *b64other;
    char      bearer[128];
    char      authz[128];
    char      userpass[20];
    UCHAR     buf[16];
    char      runas[9];
    const struct tstacct *acct;
    size_t    len;
    char     *enc;
    int       n, rc;

    printf("=== HTTPD token from another address (issue #517) tests ===\n");

    rc = cred_init(NULL, 0);
    CHECK(rc == 0, "cred_init() succeeds");
    if (rc) return mbt_test_summary("TSTFADR");

    httpd = (HTTPD *) calloc(1, sizeof(HTTPD));
    x     = (HTTPC *) calloc(1, sizeof(HTTPC));
    CHECK(httpd && x, "HTTPD + HTTPC allocated");
    if (!httpd || !x) return mbt_test_summary("TSTFADR");
    httpd->credkey = credkey();
    httpd->credarr = cred_array();
    x->httpd = httpd;

    mine   = stored(httpd, OWNER, "OWNER");
    theirs = stored(httpd, OTHER, "OTHER");
    CHECK(mine && theirs, "one stored credential per address");
    if (!mine || !theirs) return mbt_test_summary("TSTFADR");
    b64      = encode(&mine->token);
    b64other = encode(&theirs->token);
    CHECK(b64 && b64other, "tokens encoded");
    if (!b64 || !b64other) return mbt_test_summary("TSTFADR");
    snprintf(bearer, sizeof(bearer), "Bearer %s", b64);

    /* --- the decision ---------------------------------------------------- */
    CHECK(httptkcr(b64, 0, OWNER) == mine,
          "the token resolves from the address it was issued to");
    CHECK(httptkcr(b64, 0, OTHER) == NULL,
          "it does not resolve from another address");
    CHECK(httptkcr(b64, 0, OWNER) == mine,
          "and still resolves from its own address afterwards");

    /* --- which lookup counts as use (issue #521) -------------------------- */
    stamp(mine, b64);

    /* --- a refused token does not hide the next source -------------------- */
    new_request(x, OTHER);
    header(x, SEC_TOKEN, b64);
    header(x, LTPA_TOKEN, b64other);
    http_resolve_credential(x);
    CHECK(x->cred == theirs,
          "foreign Sec-Token, own LtpaToken2: the LtpaToken2 user");

    /* --- every place a request can carry it ------------------------------ */
    new_request(x, OTHER);
    header(x, SEC_TOKEN, b64);
    http_resolve_credential(x);
    CHECK(x->cred == NULL, "foreign Sec-Token cookie: no credential");

    new_request(x, OTHER);
    header(x, LTPA_TOKEN, b64);
    http_resolve_credential(x);
    CHECK(x->cred == NULL, "foreign LtpaToken2 cookie: no credential");

    new_request(x, OTHER);
    header(x, AUTHZ, bearer);
    http_resolve_credential(x);
    CHECK(x->cred == NULL, "foreign Bearer token: no credential");
    CHECK(http_logout(x) == -1, "so there is nothing to log out");
    CHECK(cred_find_by_token(&mine->token) == mine,
          "the owner's session is still there");

    new_request(x, OWNER);
    header(x, AUTHZ, bearer);
    http_resolve_credential(x);
    CHECK(x->cred == mine, "from its own address the Bearer token counts");

    /* --- with a real logon: what a module gets ---------------------------- */
    rc = __autask();        /* APF-authorise this task for racf_login() */
    wtof("TSTFADR: __autask() rc=%d", rc);
    acct = rc == 0 ? tstacct_find(runas) : NULL;
    if (!acct) {
        printf("  SKIP: no APF or no test account -> logon paths skipped\n");
        goto done;
    }

    new_request(x, OWNER);
    x->cred = cred_login(OWNER, (UCHAR *) acct->user, (UCHAR *) acct->pass, 0);
    CHECK(x->cred != NULL, "cred_login succeeds");
    if (!x->cred) goto done;
    basic = x->cred;
    CHECK(http_new_session(x) == 0, "the login gets a session");
    sess = x->cred;
    free(b64);
    b64 = encode(&sess->token);
    CHECK(b64 != NULL, "session token encoded");
    if (!b64) goto done;

    new_request(x, OWNER);
    header(x, LTPA_TOKEN, b64);
    http_resolve_credential(x);
    CHECK(http_get_acee(x) != NULL, "own address: a module gets the ACEE");
    CHECK(http_get_userid(x, buf, sizeof(buf)) &&
          strcmp((char *) buf, acct->user) == 0, "and the userid");
    CHECK(http_get_password(x, buf, sizeof(buf)) &&
          strcmp((char *) buf, acct->pass) == 0, "and the password");
    memset(buf, 0, sizeof(buf));

    new_request(x, OTHER);
    header(x, LTPA_TOKEN, b64);
    http_resolve_credential(x);
    CHECK(http_get_acee(x) == NULL, "other address: no ACEE");
    CHECK(http_get_userid(x, buf, sizeof(buf)) == NULL, "no userid");
    CHECK(http_get_password(x, buf, sizeof(buf)) == NULL, "no password");
    CHECK(http_new_session(x) == HTTP_SESSION_NONE, "no session from it");
    CHECK(http_logout(x) == -1, "no logout with it");
    CHECK(cred_find_by_token(&sess->token) == sess,
          "the owner's session is still there");

    /* a foreign cookie in front of a valid Basic header */
    n = snprintf(userpass, sizeof(userpass), "%s:%s", acct->user, acct->pass);
    http_etoa((UCHAR *) userpass, n);
    enc = base64_encode(userpass, n, &len);
    memset(userpass, 0, sizeof(userpass));
    CHECK(enc != NULL, "Basic header encoded");
    if (!enc) goto done;
    snprintf(authz, sizeof(authz), "Basic %s", enc);
    free(enc);

    new_request(x, OTHER);
    header(x, SEC_TOKEN, b64);
    header(x, LTPA_TOKEN, b64);
    header(x, AUTHZ, authz);
    http_resolve_credential(x);
    CHECK(x->cred != NULL && x->cred != sess && x->cred != basic &&
          x->cred->id.addr == OTHER,
          "foreign cookies, valid Basic: the Basic user of this address");
    CHECK(http_get_acee(x) != NULL, "and a module gets its ACEE");
    if (x->cred && x->cred != sess)
        credtok_logout_arr(httpd->credarr, &x->cred->token);

    tok = sess->token;
    credtok_logout_arr(httpd->credarr, &tok);
    tok = basic->token;
    credtok_logout_arr(httpd->credarr, &tok);

done:
    new_request(x, OWNER);
    tok = mine->token;
    credtok_logout_arr(httpd->credarr, &tok);
    tok = theirs->token;
    credtok_logout_arr(httpd->credarr, &tok);
    free(b64);
    free(b64other);

    return mbt_test_summary("TSTFADR");
}
