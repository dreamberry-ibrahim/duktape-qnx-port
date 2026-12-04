/*
 * rules.js — field-replaceable device logic for dukqnx-demo.
 *
 * This script is the whole point of embedding a script engine on an RTOS:
 * the control rules live in a data file that can be updated in the field
 * without rebuilding or reflashing the firmware image. dukqnx-demo loads
 * this file at startup and calls evaluate() once per sensor tick.
 *
 * Input:  reading = { tempC: number, pressureKpa: number, tick: number }
 * Output: { action: 'OK' | 'WARN' | 'ALARM', reason: string }
 */

function evaluate(reading) {
    if (reading.tempC >= 85.0) {
        return { action: 'ALARM', reason: 'overtemperature shutdown' };
    }
    if (reading.tempC >= 70.0) {
        return { action: 'WARN', reason: 'temperature high, start cooling' };
    }
    if (reading.pressureKpa < 90.0) {
        return { action: 'WARN', reason: 'pressure low, inspect seals' };
    }
    if (reading.pressureKpa > 115.0) {
        return { action: 'WARN', reason: 'pressure high, vent line' };
    }
    return { action: 'OK', reason: 'all readings nominal' };
}
