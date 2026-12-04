/*
 * dukqnx_demo.c — Duktape on QNX 8.0: scripted device-logic demo.
 *
 * A worker thread wakes on a fixed 100 ms period (absolute-time sleep on
 * CLOCK_MONOTONIC, the standard QNX pattern for periodic real-time work),
 * generates a simulated sensor reading, and asks a JavaScript rules script
 * (rules.js, loaded at runtime) what to do. Each tick prints the decision
 * and the measured scheduling jitter (actual wake time minus scheduled
 * wake time), demonstrating that a scripted rules engine can run inside a
 * deterministic RTOS loop.
 *
 * Build: see qnx/build-qnx.sh.  Run on target:
 *   ./dukqnx-demo [rules-file] [ticks]
 * Defaults: rules file "rules.js", 30 ticks (3 seconds).
 */

/* QNX libc gates the POSIX clock APIs (clock_gettime, clock_nanosleep,
 * CLOCK_MONOTONIC, TIMER_ABSTIME) behind a feature-test macro when
 * compiling with strict -std=c99; request POSIX.1-2008 up front.
 * (Porting note #1 in PORTING-NOTES.md.) */
#define _POSIX_C_SOURCE 200809L

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <time.h>
#include <errno.h>
#include <pthread.h>

#include "duktape.h"

#define TICK_NS  (100L * 1000L * 1000L)   /* 100 ms period */
#define MAX_TICKS 1000

static duk_context *ctx;
static int g_ticks = 30;

/* Add ns to a timespec, normalised. */
static struct timespec ts_add_ns(struct timespec t, long ns) {
    t.tv_nsec += ns;
    while (t.tv_nsec >= 1000000000L) {
        t.tv_nsec -= 1000000000L;
        t.tv_sec += 1;
    }
    return t;
}

/* Difference a - b in microseconds (can be negative). */
static long ts_diff_us(struct timespec a, struct timespec b) {
    return (long) (a.tv_sec - b.tv_sec) * 1000000L +
           (long) (a.tv_nsec - b.tv_nsec) / 1000L;
}

/* Deterministic simulated sensor: a slow temperature wave plus a heat
 * spike at tick 20, and a pressure sawtooth, so every rule fires. */
static void simulate_reading(int tick, double *temp_c, double *pressure_kpa) {
    *temp_c = 58.0 + 16.0 * sin((double) tick * 0.30);
    if (tick == 20) {
        *temp_c += 35.0;  /* spike: ~53.5 + 35 = ~88.5 C -> ALARM */
    }
    *pressure_kpa = 101.0 - (double) (tick % 9);
    if (tick == 13) {
        *pressure_kpa = 88.0;  /* dip -> WARN (pressure low) */
    }
}

/* Call evaluate(reading) in the rules script; returns 0 on success and
 * fills action/reason buffers. */
static int run_rules(int tick, double temp_c, double pressure_kpa,
                     char *action, size_t action_len,
                     char *reason, size_t reason_len) {
    duk_push_global_object(ctx);
    duk_get_prop_string(ctx, -1, "evaluate");
    duk_push_object(ctx);
    duk_push_number(ctx, temp_c);
    duk_put_prop_string(ctx, -2, "tempC");
    duk_push_number(ctx, pressure_kpa);
    duk_put_prop_string(ctx, -2, "pressureKpa");
    duk_push_int(ctx, tick);
    duk_put_prop_string(ctx, -2, "tick");
    if (duk_pcall(ctx, 1) != 0) {
        snprintf(action, action_len, "ERROR");
        snprintf(reason, reason_len, "%s", duk_safe_to_string(ctx, -1));
        duk_pop_2(ctx);  /* result + global */
        return -1;
    }
    duk_get_prop_string(ctx, -1, "action");
    snprintf(action, action_len, "%s", duk_safe_to_string(ctx, -1));
    duk_pop(ctx);
    duk_get_prop_string(ctx, -1, "reason");
    snprintf(reason, reason_len, "%s", duk_safe_to_string(ctx, -1));
    duk_pop(ctx);
    duk_pop_2(ctx);  /* result + global */
    return 0;
}

static void *worker_main(void *unused) {
    struct timespec start, wake, actual;
    long jitter_sum = 0, jitter_max = 0;
    int i;

    (void) unused;
    clock_gettime(CLOCK_MONOTONIC, &start);
    wake = start;

    printf("%-5s %-8s %-8s %-10s %-6s %s\n",
           "tick", "tempC", "press", "jitter_us", "action", "reason");
    for (i = 0; i < g_ticks; i++) {
        double temp_c, pressure_kpa;
        char action[32], reason[128];
        long jitter_us;

        wake = ts_add_ns(wake, TICK_NS);
        clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME, &wake, NULL);
        clock_gettime(CLOCK_MONOTONIC, &actual);
        jitter_us = ts_diff_us(actual, wake);
        if (jitter_us < 0) {
            jitter_us = 0;
        }
        jitter_sum += jitter_us;
        if (jitter_us > jitter_max) {
            jitter_max = jitter_us;
        }

        simulate_reading(i, &temp_c, &pressure_kpa);
        if (run_rules(i, temp_c, pressure_kpa, action, sizeof(action),
                      reason, sizeof(reason)) != 0) {
            printf("%-5d script error: %s\n", i, reason);
            break;
        }
        printf("%-5d %-8.1f %-8.1f %-10ld %-6s %s\n",
               i, temp_c, pressure_kpa, jitter_us, action, reason);
        fflush(stdout);
    }
    printf("SUMMARY ticks=%d period_ms=100 jitter_avg_us=%ld jitter_max_us=%ld\n",
           g_ticks, g_ticks > 0 ? jitter_sum / g_ticks : 0, jitter_max);
    return NULL;
}

static char *read_file(const char *path) {
    FILE *f = fopen(path, "rb");
    long len;
    char *buf;
    if (f == NULL) {
        return NULL;
    }
    fseek(f, 0, SEEK_END);
    len = ftell(f);
    fseek(f, 0, SEEK_SET);
    buf = (char *) malloc((size_t) len + 1);
    if (buf == NULL) {
        fclose(f);
        return NULL;
    }
    if (len > 0 && fread(buf, 1, (size_t) len, f) != (size_t) len) {
        free(buf);
        fclose(f);
        return NULL;
    }
    buf[len] = '\0';
    fclose(f);
    return buf;
}

int main(int argc, char *argv[]) {
    const char *rules_path = (argc > 1) ? argv[1] : "rules.js";
    char *rules_src;
    pthread_t worker;

    if (argc > 2) {
        g_ticks = atoi(argv[2]);
        if (g_ticks < 1) {
            g_ticks = 1;
        }
        if (g_ticks > MAX_TICKS) {
            g_ticks = MAX_TICKS;
        }
    }

    printf("dukqnx-demo: Duktape 2.7.0 (DUK_VERSION %ld) on QNX "
           "(rules: %s, ticks: %d)\n",
           (long) DUK_VERSION, rules_path, g_ticks);

    rules_src = read_file(rules_path);
    if (rules_src == NULL) {
        fprintf(stderr, "ERROR: cannot read rules file '%s': %s\n",
                rules_path, strerror(errno));
        return 1;
    }

    ctx = duk_create_heap_default();
    if (ctx == NULL) {
        fprintf(stderr, "ERROR: duk_create_heap_default failed\n");
        free(rules_src);
        return 1;
    }
    if (duk_peval_string(ctx, rules_src) != 0) {
        fprintf(stderr, "ERROR: rules script failed: %s\n",
                duk_safe_to_string(ctx, -1));
        duk_destroy_heap(ctx);
        free(rules_src);
        return 1;
    }
    duk_pop(ctx);
    free(rules_src);

    if (pthread_create(&worker, NULL, worker_main, NULL) != 0) {
        fprintf(stderr, "ERROR: pthread_create failed\n");
        duk_destroy_heap(ctx);
        return 1;
    }
    pthread_join(worker, NULL);

    duk_destroy_heap(ctx);
    printf("dukqnx-demo: done\n");
    return 0;
}
