/* HTTPTKCR.C
** Resolve a session-token string to a credential (httppc.c's token_to_cred()).
** A file of its own so the decision unit-tests without the request pipeline
** (test/mvs/tstsess.c).
*/
#include "httpd.h"

/*
** httptkcr() - decode a base64 session-token string into a CREDTOK and resolve
** the session (NULL on a miss).  Shared by the Sec-Token / LtpaToken2 cookies
** and the Bearer header.
**
** Whether the token counts is cred_accept_token()'s decision, made under the
** array lock: only an accepted token refreshes cred->last (M2), a rejected one
** leaves the entry unchanged (#521).  Nothing here looks at the entry after
** that lock is gone.
** maxage is the hard credential max-age in seconds, 0 for none.  addr is the
** client address of the request.
**
** A token presented from another address than the one it was issued to is
** rejected (#517): for this request it is no token at all, so neither the gate
** nor a module sees a user, and the next credential source is still tried.
** The entry is not freed -- the session belongs to the client it was issued
** to.
**
** An over-age credential is rejected at this lookup and not only by the
** reaper: the sweep runs every ~60 s (httpd.c), so a reaper-only max-age would
** keep answering with an expired session for up to a minute.  Enforcement is
** immediate; reclamation is left to the sweep on purpose.  Freeing it on this path would
** open a borrow window the idle design does not have -- a second worker holding
** the same CRED for an in-flight request would be left with freed storage (the
** M2 note in internals/refactoring-backlog.md: testlock catches a concurrent free,
** not a borrow).  Leaving it linked costs one dead CRED for up to a minute and
** resolves nothing in the meantime, because every lookup re-checks the age.
**
** An entry marked CRED_FLAG_STALE (#367, #373: RACF refused its password) is
** rejected the same way, and for the same reason it is not freed: the request
** that met the refusal still points at it.  Without this a token that
** resolves such an entry would keep working until the grace period ends.  A
** private session (CRED_FLAG_SESSION) is never marked, so it is not affected.
*/
CRED *
httptkcr(const char *b64, unsigned maxage, unsigned addr)
{
	CREDTOK	tok;
	size_t	len;
	char	*buf;

	if (!b64 || !*b64) return NULL;

	buf = base64_decode(b64, strlen(b64), &len);
	if (!buf) return NULL;

	memset(&tok, 0, sizeof(tok));
	if (len > sizeof(tok)) len = sizeof(tok);
	memcpy(&tok, buf, len);
	free(buf);

	return cred_accept_token(&tok, addr, maxage);
}
