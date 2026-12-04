/* test-date.js — Date behaviour checks. These specifically exercise the
 * QNX date profile selected by duk_config.h (gettimeofday() for now,
 * strptime() for parsing, gmtime_r() for timezone offset). UTC getters
 * only, so results do not depend on the target's local timezone. */
var pass = 0, fail = 0;
function eq(actual, expected, label) {
    if (actual === expected) {
        pass++;
        print('ok - ' + label);
    } else {
        fail++;
        print('not ok - ' + label + ' (got ' + actual + ', want ' + expected + ')');
    }
}

/* Fixed instant: 2013-01-01T00:00:00.000Z == 1356998400000 ms */
var d = new Date(1356998400000);
eq(d.getTime(), 1356998400000, 'Date getTime roundtrip');
eq(d.getUTCFullYear(), 2013, 'getUTCFullYear');
eq(d.getUTCMonth(), 0, 'getUTCMonth');
eq(d.getUTCDate(), 1, 'getUTCDate');
eq(d.getUTCHours(), 0, 'getUTCHours');
eq(d.toISOString(), '2013-01-01T00:00:00.000Z', 'toISOString');

/* Parsing (strptime path on QNX) */
eq(Date.parse('2013-01-01T00:00:00.000Z'), 1356998400000, 'Date.parse ISO');
eq(Date.UTC(2013, 0, 1), 1356998400000, 'Date.UTC');

/* Arithmetic on dates */
var d2 = new Date(1356998400000 + 86400000);
eq(d2.getUTCDate(), 2, 'date + 1 day');

/* Clock is alive and monotonic enough for a smoke check */
var now = Date.now();
eq(typeof now, 'number', 'Date.now is number');
eq(now > 0, true, 'Date.now positive');

print('SUMMARY pass=' + pass + ' fail=' + fail);
if (fail > 0) {
    throw new Error(fail + ' date checks failed');
}
