#include "formula_engine.h"
#include "tinyexpr.h"
#include <math.h>
#include <string.h>

static double te_x = 0.0;
static const te_variable te_vars[] = {{"x", &te_x, TE_VARIABLE, 0}};

float formula_apply(const char* expr, float raw) {
    if (!expr || strlen(expr) == 0) return raw;
    te_x = (double)raw;
    int err = 0;
    te_expr* e = te_compile(expr, te_vars, 1, &err);
    if (!e) {
        Serial.printf("[FORMULA] Compile error: '%s' at pos %d\n", expr, err);
        return NAN;
    }
    double result = te_eval(e);
    te_free(e);
    return (float)result;
}

float formula_apply_inverse(const char* expr, float value) {
    return formula_apply(expr, value);
}

void* formula_compile(const char* expr) {
    if (!expr || strlen(expr) == 0) return nullptr;
    int err = 0;
    te_expr* e = te_compile(expr, te_vars, 1, &err);
    if (!e) {
        Serial.printf("[FORMULA] Compile failed: '%s' err=%d\n", expr, err);
        return nullptr;
    }
    return (void*)e;
}

float formula_eval(void* handle, float x) {
    if (!handle) return x;
    te_x = (double)x;
    return (float)te_eval((te_expr*)handle);
}

void formula_free(void* handle) {
    if (handle) te_free((te_expr*)handle);
}
