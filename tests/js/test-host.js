/* test-host.js — checks for the duk command-line host features this port
 * enables (same extras as upstream Makefile.cmdline: print/alert, console,
 * logging, module support) plus typed arrays from the default profile. */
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

eq(typeof print, 'function', 'print() from print-alert extra');
eq(typeof alert, 'function', 'alert() from print-alert extra');
eq(typeof console, 'object', 'console object from console extra');
eq(typeof console.log, 'function', 'console.log exists');
eq(typeof Duktape, 'object', 'Duktape global exists');
eq(typeof Duktape.env, 'string', 'Duktape.env is a string');
print('info - Duktape.env = ' + Duktape.env);
eq(Duktape.env.indexOf('qnx') >= 0, true, 'Duktape.env reports qnx');

/* Typed arrays (buffer support in the default profile) */
var u8 = new Uint8Array(4);
u8[0] = 10; u8[1] = 20; u8[2] = 30; u8[3] = 40;
eq(u8.length, 4, 'Uint8Array length');
eq(u8[2], 30, 'Uint8Array element');
var f64 = new Float64Array([1.5, 2.5]);
eq(f64[0] + f64[1], 4, 'Float64Array sum');

/* Logging extra registers the Duktape.Logger constructor */
eq(typeof Duktape.Logger, 'function', 'Duktape.Logger from logging extra');

print('SUMMARY pass=' + pass + ' fail=' + fail);
if (fail > 0) {
    throw new Error(fail + ' host checks failed');
}
