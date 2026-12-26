/* CREDFBTK.C
** Find a credential by its session token.
**
** Two lookups.  cred_find_by_token() only looks.  cred_accept_token() is what
** a request's token goes through: it decides whether the token counts and only
** then stamps cred->last, which is what keeps a session from going idle.  A
** refused token leaves the entry unchanged (#521), or a client that gets no
** access could still keep the owner's session alive.
*/
#include "cred.h"

#undef array_count

/* the entry holding this token; the caller holds the array lock */
static CRED *
find_token(CRED ***array, const CREDTOK *token)
{
	unsigned	count = array_count(array);
	unsigned	n;

	for (n=1; n <= count; n++) {
		CRED *c = array_get(array, n);

		if (!c) continue;

		if (memcmp(c->token.c, token->c, sizeof(c->token.c))==0) return c;
	}

	return NULL;
}

CRED *cred_find_by_token(CREDTOK *token)
{
	CRED		***array = cred_array();
	CRED		*found	= NULL;
	int			lockrc;

	if (!array) goto quit;
	if (!token) goto quit;

	lockrc = lock(array, LOCK_SHR);

	found = find_token(array, token);

	if (lockrc==0) unlock(array, LOCK_SHR);

quit:
	return found;
}

CRED *cred_accept_token(CREDTOK *token, unsigned addr, unsigned maxage_secs)
{
	CRED		***array = cred_array();
	CRED		*found	= NULL;
	CRED		*c;
	int			lockrc;
	time64_t	now;

	if (!array) goto quit;
	if (!token) goto quit;

	lockrc = lock(array, LOCK_SHR);

	now = time64(NULL);
	c   = find_token(array, token);

	/* the max-age is counted from cred->created, which -- unlike cred->last --
	   is never refreshed; credexp() treats a 0 limit as "never" */
	if (c && !(c->flags & CRED_FLAG_STALE) &&
	    !credexp((long) difftime64(now, c->created), maxage_secs) &&
	    c->id.addr == addr) {
		/* refresh the last-used stamp so activity keeps the session alive past
		   the reaper's TTL (M2).  Written under LOCK_SHR -- a torn 8-byte write
		   between near-simultaneous readers is benign (all write ~now).  It
		   must stay inside the lock: every path that frees an entry unlinks it
		   under LOCK_EXC first. */
		c->last = now;
		found = c;
	}

	if (lockrc==0) unlock(array, LOCK_SHR);

quit:
	return found;
}
