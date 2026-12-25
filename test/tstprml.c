/* TSTPRML.C
** Tests for httpprml() -- how one record of the Parmlib member is read
** (src/httpprml.c).
**
** fgets() hands over an all-blank record as "\n", with or without blanks in
** front of it.  That is a blank line, not an unrecognized one: the shipped
** HTTPPRM0 carries such a record, and every start wrote HTTPD026W with an
** empty text (issue #481).
**
** Free of httpd.h, so this is a DUAL test: host and MVS.
*/
#include <stdio.h>
#include <string.h>
#include "httpprml.h"
#include <mbtcheck.h>

#define BLANKS80 \
    "                                        " \
    "                                        "

/* The line has to be writable: httpprml() splits it in place. */
static char  buf[256];
static char *key;
static char *value;

static int
split(const char *line)
{
    strcpy(buf, line);
    return httpprml(buf, &key, &value);
}

static int
is_kv(const char *line, const char *k, const char *v)
{
    return split(line) == HTTP_PRML_KV
        && strcmp(key, k) == 0
        && strcmp(value, v) == 0;
}

static int
is_bad(const char *line, const char *text)
{
    return split(line) == HTTP_PRML_BAD && strcmp(key, text) == 0;
}

int main(void)
{
    printf("=== HTTPD httpprml (Parmlib line) tests ===\n");

    /* blank records, in every form fgets() can deliver them (#481) */
    CHECK(split(BLANKS80 "\n") == HTTP_PRML_SKIP,
          "all-blank 80-byte record -> skipped");
    CHECK(split(BLANKS80) == HTTP_PRML_SKIP,
          "all-blank record without newline -> skipped");
    CHECK(split("   \n") == HTTP_PRML_SKIP, "a few blanks -> skipped");
    CHECK(split("\n") == HTTP_PRML_SKIP, "empty line -> skipped");
    CHECK(split("") == HTTP_PRML_SKIP, "empty string -> skipped");
    CHECK(split("\t \n") == HTTP_PRML_SKIP, "tab and blank -> skipped");
    CHECK(split("\r\n") == HTTP_PRML_SKIP, "CR LF -> skipped");

    /* comments */
    CHECK(split("# PORT=1\n") == HTTP_PRML_SKIP, "'#' comment -> skipped");
    CHECK(split("  * note\n") == HTTP_PRML_SKIP, "'*' comment -> skipped");

    /* a valid line, also the one that follows a blank record */
    CHECK(split(BLANKS80 "\n") == HTTP_PRML_SKIP, "blank record first");
    CHECK(is_kv("PORT=8080\n", "PORT", "8080"),
          "the line after it is read as KEY=VALUE");
    CHECK(is_kv("  port = 8080  \n", "port", "8080"),
          "blanks around keyword and value are removed, case is kept");
    CHECK(is_kv("MOD=MVSMF /zosmf/*   AUTH=TOKEN" BLANKS80 "\n",
                "MOD", "MVSMF /zosmf/*   AUTH=TOKEN"),
          "blanks inside a value stay");

    /* a keyword without a value: the value is empty */
    CHECK(is_kv("LOGIN=\n", "LOGIN", ""), "KEY= -> empty value");
    CHECK(is_kv("LOGIN=" BLANKS80 "\n", "LOGIN", ""),
          "KEY= padded with blanks -> empty value");
    CHECK(is_kv("=8080\n", "", "8080"), "=VALUE -> empty keyword");

    /* a line that really is not KEY=VALUE is still reported, with its text */
    CHECK(is_bad("GARBAGE LINE" BLANKS80 "\n", "GARBAGE LINE"),
          "unknown line -> reported with its text");
    CHECK(is_bad("X\n", "X"), "one-character line -> reported");

    return mbt_test_summary("TSTPRML");
}
