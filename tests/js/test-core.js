/* test-core.js — ECMAScript core behaviour checks for Duktape on QNX.
 * Self-checking: prints one line per check and a SUMMARY line; throws at
 * the end if anything failed so the process exit code is non-zero. */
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

/* Numbers and arithmetic */
eq(1 + 2 * 3, 7, 'operator precedence');
eq(Math.floor(7.9), 7, 'Math.floor');
eq(Math.pow(2, 10), 1024, 'Math.pow');
eq(parseInt('42px', 10), 42, 'parseInt');
eq((255).toString(16), 'ff', 'Number toString radix');
eq(0.5 + 0.25, 0.75, 'float add (exact binary fractions)');

/* Strings */
eq('hello'.length, 5, 'string length');
eq('a,b,c'.split(',').join('-'), 'a-b-c', 'split/join');
eq('  pad  '.trim(), 'pad', 'trim');
eq('QNX'.toLowerCase(), 'qnx', 'toLowerCase');
eq('duk'.charAt(1), 'u', 'charAt');
eq('sensor'.indexOf('sor'), 3, 'indexOf');

/* Arrays */
var a = [3, 1, 2];
a.sort();
eq(a.join(','), '1,2,3', 'array sort');
eq([1, 2, 3, 4].filter(function (x) { return x % 2 === 0; }).length, 2, 'filter');
eq([1, 2, 3].map(function (x) { return x * x; }).join(','), '1,4,9', 'map');
eq([1, 2, 3, 4].reduce(function (s, x) { return s + x; }, 0), 10, 'reduce');

/* Objects and JSON */
var obj = JSON.parse('{"name":"duk","ver":2.7,"tags":["js","embed"]}');
eq(obj.name, 'duk', 'JSON.parse string');
eq(obj.tags.length, 2, 'JSON.parse nested array');
eq(JSON.stringify({ x: 1 }), '{"x":1}', 'JSON.stringify');

/* Closures and recursion */
function makeCounter() {
    var n = 0;
    return function () { return ++n; };
}
var c = makeCounter();
c(); c();
eq(c(), 3, 'closure counter');
function fib(n) { return n < 2 ? n : fib(n - 1) + fib(n - 2); }
eq(fib(15), 610, 'recursion fib(15)');

/* Prototypes */
function Sensor(name) { this.name = name; }
Sensor.prototype.describe = function () { return 'sensor:' + this.name; };
eq(new Sensor('temp').describe(), 'sensor:temp', 'prototype method');

/* Error handling */
var caught = '';
try {
    throw new Error('boom');
} catch (e) {
    caught = e.message;
}
eq(caught, 'boom', 'try/catch Error');
try {
    null.x;
} catch (e) {
    caught = e.name;
}
eq(caught, 'TypeError', 'TypeError on null property access');

/* RegExp */
eq('temp=72.5'.replace(/temp=([0-9.]+)/, '$1'), '72.5', 'regexp replace capture');
eq(/^[A-Z]+$/.test('ALARM'), true, 'regexp test true');
eq(/^[A-Z]+$/.test('ok'), false, 'regexp test false');

print('SUMMARY pass=' + pass + ' fail=' + fail);
if (fail > 0) {
    throw new Error(fail + ' core checks failed');
}
